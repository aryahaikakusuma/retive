// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {AbstractCallback} from "@reactive/src/base/AbstractCallback.sol";
import {IPayable} from "@reactive/src/interfaces/IPayable.sol";
import {MockLendingV2} from "./MockLendingV2.sol";
import {MockUSD} from "./MockUSD.sol";
import {CollateralReserve} from "./CollateralReserve.sol";

/// @notice Single-user, exclusive protection actions. Native balance is GAS ONLY.
contract RetiveCallbackV2 is AbstractCallback {
    enum Action {
        Off,
        Repay,
        TopUp
    }
    enum SkipReason {
        Duplicate,
        Disabled,
        StaleConfiguration,
        Healthy,
        EmptyReserve
    }

    MockLendingV2 public immutable lending;
    MockUSD public immutable token;
    address public immutable protectedUser;
    CollateralReserve public immutable collateralReserve;
    uint256 public constant threshold = 1.3e18;
    uint256 public constant targetHealth = 2e18;
    bool private recovering;
    uint256 private vaultDepletionNonce;
    uint256 public constant repayAmount = 0.25e18;
    uint256 public constant topUpAmount = 0.00025 ether;
    Action public action;
    uint256 public configurationBlock;
    uint256 public reserve;
    mapping(bytes32 => bool) public processed;
    bool private entered;

    event ActionChanged(Action action, uint256 originBlocksAfter);
    event ReserveFunded(uint256 amount);
    event ReserveWithdrawn(uint256 amount);
    event ProtectionSkipped(bytes32 indexed eventId, SkipReason reason);
    /// @dev amount is rUSD units for Repay, wei for TopUp. Both have 18 decimals.
    event ProtectionExecuted(
        bytes32 indexed eventId,
        address indexed user,
        Action action,
        uint256 amount,
        uint256 healthBefore,
        uint256 healthAfter,
        uint256 timestamp
    );

    constructor(IPayable proxy_, address reactive_, MockLendingV2 lending_, address user_)
        payable
        AbstractCallback(proxy_, reactive_)
    {
        require(address(proxy_).code.length > 0 && reactive_ != address(0), "Invalid transport");
        require(address(lending_).code.length > 0 && user_ != address(0), "Invalid position");
        lending = lending_;
        token = lending_.token();
        protectedUser = user_;
        configurationBlock = block.number;
        collateralReserve = new CollateralReserve(lending_, user_);
        require(token.approve(address(lending_), type(uint256).max), "Approval failed");
    }

    modifier nonReentrant() {
        require(!entered, "Reentrant call");
        entered = true;
        _;
        entered = false;
    }

    modifier onlyUser() {
        require(msg.sender == protectedUser, "Only protected user");
        _;
    }

    /// @notice Off stops asset spending, not subscriptions or callback fees.
    function setAction(Action action_) external onlyUser nonReentrant {
        require(action_ != action, "Unchanged action");
        action = action_;
        recovering = false;
        configurationBlock = block.number;
        emit ActionChanged(action_, block.number);
    }

    function fundReserve(uint256 amount) external onlyUser nonReentrant {
        require(amount > 0, "Zero reserve");
        require(token.transferFrom(msg.sender, address(this), amount), "Transfer failed");
        reserve += amount;
        emit ReserveFunded(amount);
    }

    function withdrawReserve(uint256 amount) external onlyUser nonReentrant {
        require(amount > 0 && amount <= reserve, "Invalid withdrawal");
        reserve -= amount;
        if (reserve == 0 && action == Action.Repay) recovering = false;
        require(token.transfer(msg.sender, amount), "Transfer failed");
        emit ReserveWithdrawn(amount);
    }

    function protect(address reactive_, bytes32 eventId, uint256 originBlock)
        external
        onlyServiceProvider
        onlyCallbackSender(reactive_)
        nonReentrant
    {
        if (processed[eventId]) {
            emit ProtectionSkipped(eventId, SkipReason.Duplicate);
            return;
        }
        processed[eventId] = true;
        if (action == Action.Off) {
            emit ProtectionSkipped(eventId, SkipReason.Disabled);
            return;
        }
        // Origin and destination are the SAME chain. Conservatively reject same-block changes.
        if (originBlock <= configurationBlock || originBlock > block.number) {
            emit ProtectionSkipped(eventId, SkipReason.StaleConfiguration);
            return;
        }
        uint256 healthBefore = lending.healthFactor(protectedUser);
        if (healthBefore >= targetHealth) {
            recovering = false;
            emit ProtectionSkipped(eventId, SkipReason.Healthy);
            return;
        }
        if (!recoveryActive() && healthBefore > threshold) {
            emit ProtectionSkipped(eventId, SkipReason.Healthy);
            return;
        }
        uint256 available = action == Action.TopUp ? collateralReserve.reserve() : reserve;
        if (available == 0) {
            recovering = false;
            emit ProtectionSkipped(eventId, SkipReason.EmptyReserve);
            return;
        }
        (uint256 collateral, uint256 debt) = lending.positions(protectedUser);
        uint256 price = lending.price();
        uint256 bps = lending.LIQUIDATION_THRESHOLD_BPS();
        uint256 needed;
        if (action == Action.TopUp) {
            // Invert each flooring stage of lending.healthFactor, rounding UP.
            uint256 adjustedValue = _ceilDiv(targetHealth * debt, 1e18);
            uint256 collateralValue = _ceilDiv(adjustedValue * 10_000, bps);
            needed = _ceilDiv(collateralValue * 1e18, price) - collateral;
        } else {
            uint256 adjustedValue = (collateral * price / 1e18) * bps / 10_000;
            uint256 targetDebt = adjustedValue * 1e18 / targetHealth;
            needed = debt - targetDebt;
        }
        uint256 amount = action == Action.TopUp ? topUpAmount : repayAmount;
        if (amount > needed) amount = needed;
        if (amount > available) amount = available;
        if (action == Action.TopUp) {
            collateralReserve.topUp(amount);
        } else {
            reserve -= amount;
            lending.repay(protectedUser, amount);
        }
        uint256 healthAfter = lending.healthFactor(protectedUser);
        // Funds added after exhaustion do not silently restart a cycle above the trigger.
        recovering = healthAfter < targetHealth && available > amount;
        vaultDepletionNonce = collateralReserve.depletionNonce();
        emit ProtectionExecuted(
            eventId, protectedUser, action, amount, healthBefore, healthAfter, block.timestamp
        );
    }

    function recoveryActive() public view returns (bool) {
        return
            recovering
                && (action != Action.TopUp || vaultDepletionNonce == collateralReserve.depletionNonce());
    }

    function _ceilDiv(uint256 numerator, uint256 denominator) internal pure returns (uint256) {
        return numerator / denominator + (numerator % denominator == 0 ? 0 : 1);
    }

    function coverDebt() external nonReentrant {
        _coverDebt();
    }
}
