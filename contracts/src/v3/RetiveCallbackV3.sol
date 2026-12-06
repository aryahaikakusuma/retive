// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {AbstractCallback} from "@reactive/src/base/AbstractCallback.sol";
import {IPayable} from "@reactive/src/interfaces/IPayable.sol";
import {V3Market, IAavePoolV3, IAaveOracleV3, IAaveDataV3, IERC20V3, V3Math} from "./AaveV3.sol";
import {RetivePolicyV3} from "./RetivePolicyV3.sol";
import {RetiveReserveV3} from "./RetiveReserveV3.sol";

contract RetiveCallbackV3 is AbstractCallback {
    enum SkipReason {
        Duplicate,
        Disabled,
        PoolNotAllowed,
        StaleConfiguration,
        NoPosition,
        Healthy,
        UnsupportedPosition,
        CapExhausted,
        EmptyReserve,
        NothingNeeded
    }

    struct Account {
        uint256 collateral;
        uint256 debt;
        uint256 lt;
        uint256 health;
    }

    RetivePolicyV3 public immutable policy;
    RetiveReserveV3 public immutable reserveWeth;
    RetiveReserveV3 public immutable reserveUsdc;
    mapping(bytes32 => mapping(bytes32 => bool)) public processed;
    bool private entered;

    event ProtectionSkipped(
        bytes32 indexed eventId,
        bytes32 indexed key,
        SkipReason reason,
        uint256 healthFactor,
        uint256 updatedAt
    );
    event ProtectionExecuted(
        bytes32 indexed eventId,
        bytes32 indexed key,
        address indexed position,
        uint8 action,
        uint256 amount,
        uint256 healthBefore,
        uint256 healthAfter,
        uint256 updatedAt
    );

    constructor(RetivePolicyV3 policy_, address reactive_)
        payable
        AbstractCallback(IPayable(payable(V3Market.PROXY)), reactive_)
    {
        require(block.chainid == V3Market.BASE && reactive_ != address(0), "Invalid deployment");
        require(address(policy_).code.length > 0 && V3Market.PROXY.code.length > 0, "Invalid contracts");
        policy = policy_;
        reserveWeth = new RetiveReserveV3(V3Market.WETH);
        reserveUsdc = new RetiveReserveV3(V3Market.USDC);
    }

    modifier nonReentrant() {
        require(!entered, "Reentrant call");
        entered = true;
        _;
        entered = false;
    }

    /// @notice Transport carries identity/timing only. Base reads health; no claimed HF is trusted.
    function protect(address reactive_, bytes32 eventId, bytes32 key, uint256 originBlock, uint256 updatedAt)
        external
        onlyServiceProvider
        onlyCallbackSender(reactive_)
        nonReentrant
    {
        if (processed[eventId][key]) {
            _skip(eventId, key, SkipReason.Duplicate, 0, updatedAt);
            return;
        }
        processed[eventId][key] = true;
        RetivePolicyV3.Policy memory p = policy.getPolicy(key);
        // Never call a supplied/unallowlisted pool, even for the read.
        if (p.pool != V3Market.POOL || !policy.allowedPools(p.pool)) {
            _skip(eventId, key, SkipReason.PoolNotAllowed, 0, updatedAt);
            return;
        }
        Account memory account;
        (account.collateral, account.debt,, account.lt,, account.health) =
            IAavePoolV3(p.pool).getUserAccountData(p.owner);
        // Deliberately re-read AFTER the health read: queued callbacks cannot resurrect a cleared policy.
        p = policy.getPolicy(key);
        if (!p.active) {
            _skip(eventId, key, SkipReason.Disabled, account.health, updatedAt);
            return;
        }
        if (originBlock <= policy.configurationBlock(key) || originBlock > block.number) {
            _skip(eventId, key, SkipReason.StaleConfiguration, account.health, updatedAt);
            return;
        }
        if (account.debt == 0) {
            _skip(eventId, key, SkipReason.NoPosition, account.health, updatedAt);
            return;
        }
        // There is no V2 recovery latch: EVERY spend requires a currently below-threshold position.
        if (account.health >= p.threshold) {
            _skip(eventId, key, SkipReason.Healthy, account.health, updatedAt);
            return;
        }
        if (!policy.supportedPosition(p.owner)) {
            _skip(eventId, key, SkipReason.UnsupportedPosition, account.health, updatedAt);
            return;
        }
        if (p.spent == p.cap) {
            _skip(eventId, key, SkipReason.CapExhausted, account.health, updatedAt);
            return;
        }
        uint256 actual;
        {
            RetiveReserveV3 reserve = p.action == policy.REPAY() ? reserveUsdc : reserveWeth;
            uint256 available = reserve.reserveBalance(p.owner);
            if (available == 0) {
                _skip(eventId, key, SkipReason.EmptyReserve, account.health, updatedAt);
                return;
            }
            uint256 limit = V3Math.min(p.cap - p.spent, available);
            uint256 amount = _needed(p, account.collateral, account.debt, account.lt, limit);
            if (amount == 0) {
                _skip(eventId, key, SkipReason.NothingNeeded, account.health, updatedAt);
                return;
            }
            actual = reserve.execute(p.owner, amount);
        }
        policy.recordSpend(key, actual);
        (,,,,, uint256 afterHealth) = IAavePoolV3(p.pool).getUserAccountData(p.owner);
        emit ProtectionExecuted(
            eventId, key, p.owner, p.action, actual, account.health, afterHealth, updatedAt
        );
    }

    function _needed(
        RetivePolicyV3.Policy memory p,
        uint256 collateral,
        uint256 debt,
        uint256 lt,
        uint256 limit
    ) internal view returns (uint256) {
        if (limit == 0) return 0;
        // Account values and oracle prices use 8-decimal USD; budgets NEVER do.
        uint256 adjusted = V3Math.mulDiv(collateral, lt, 10_000);
        if (p.action == policy.REPAY()) {
            uint256 targetDebt = V3Math.mulDiv(adjusted, 1e18, p.target);
            if (targetDebt >= debt) return 0;
            uint256 usdcPrice = IAaveOracleV3(V3Market.ORACLE).getAssetPrice(V3Market.USDC);
            require(usdcPrice > 0, "Invalid USDC price");
            (,, address debtToken) = IAaveDataV3(V3Market.DATA).getReserveTokensAddresses(V3Market.USDC);
            limit = V3Math.min(limit, IERC20V3(debtToken).balanceOf(p.owner));
            return V3Math.upTo(debt - targetDebt, 1e6, usdcPrice, 0, limit);
        }
        (,, uint256 wethLT,,,,,,,) = IAaveDataV3(V3Market.DATA).getReserveConfigurationData(V3Market.WETH);
        uint256 price = IAaveOracleV3(V3Market.ORACLE).getAssetPrice(V3Market.WETH);
        require(wethLT > 0 && price > 0, "Invalid WETH parameters");
        // Translate the spending bound backwards through each rounding stage. Saturating comparisons
        // precede every potentially unrepresentable quotient, including target*debt - adjusted collateral.
        uint256 valueLimit = V3Math.upTo(limit, price, 1e18, 0, type(uint256).max);
        uint256 adjustedLimit = V3Math.upTo(valueLimit, wethLT, 10_000, 0, type(uint256).max);
        uint256 extra = V3Math.upTo(p.target, debt, 1e18, adjusted, adjustedLimit);
        if (extra == 0) return 0;
        if (extra == adjustedLimit) return limit;
        uint256 value = V3Math.upTo(extra, 10_000, wethLT, 0, valueLimit);
        return V3Math.upTo(value, 1e18, price, 0, limit);
    }

    function _skip(bytes32 eventId, bytes32 key, SkipReason reason, uint256 health, uint256 updatedAt)
        internal
    {
        emit ProtectionSkipped(eventId, key, reason, health, updatedAt);
    }

    function coverDebt() external nonReentrant {
        _coverDebt();
    }
}
