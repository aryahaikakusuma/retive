// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {V3Market, IAavePoolV3, IAaveDataV3, IERC20V3} from "./AaveV3.sol";
import {RetiveReserveV3} from "./RetiveReserveV3.sol";

interface IPolicyReservesV3 {
    function reserveWeth() external view returns (RetiveReserveV3);
    function reserveUsdc() external view returns (RetiveReserveV3);
}

contract RetivePolicyV3 {
    struct Policy {
        address owner;
        address pool;
        address collateralAsset;
        address debtAsset;
        uint8 action;
        uint256 threshold;
        uint256 target;
        uint256 cap;
        uint256 spent;
        bool active;
    }

    uint8 public constant REPAY = 1;
    uint8 public constant TOP_UP = 2;
    uint256 public constant MAX_POLICIES = V3Market.MAX_POLICIES;
    uint256 public constant MAX_TARGET = 10e18;
    address public immutable owner;
    address public callback;
    uint256 public activeCount;
    mapping(address => bool) public allowedPools;
    mapping(address => bool) public approvedPositions;
    mapping(bytes32 => Policy) private policies;
    mapping(bytes32 => uint256) public configurationBlock;
    // Sequence persists across clear/re-register, so old status logs cannot resurrect a cleared key.
    mapping(bytes32 => uint256) public revision;

    event PoolAllowed(address indexed pool, bool allowed);
    event PositionApprovalChanged(address indexed position, bool approved);
    event CallbackConfigured(address indexed callback);
    event PolicyStatus(bytes32 indexed key, bool active, uint256 revision);
    event PolicyRegistered(
        bytes32 indexed key,
        address indexed position,
        uint8 action,
        uint256 threshold,
        uint256 target,
        uint256 cap,
        uint256 spent
    );
    event BudgetSpent(bytes32 indexed key, uint256 amount, uint256 cumulativeSpent);

    constructor(address owner_) {
        require(block.chainid == V3Market.BASE && owner_ != address(0), "Invalid deployment");
        owner = owner_;
    }

    function setPoolAllowed(address pool, bool allowed) external {
        require(msg.sender == owner, "Only owner");
        require(pool == V3Market.POOL, "Unsupported pool");
        allowedPools[pool] = allowed;
        emit PoolAllowed(pool, allowed);
    }

    /// @notice Admission only: revocation blocks registration/updates, not existing policies or withdrawals.
    function setPositionApproved(address position, bool approved) external {
        require(msg.sender == owner, "Only owner");
        require(position != address(0), "Invalid position");
        approvedPositions[position] = approved;
        emit PositionApprovalChanged(position, approved);
    }

    function setCallback(address callback_) external {
        require(msg.sender == owner, "Only owner");
        require(callback == address(0) && callback_.code.length > 0, "Invalid callback");
        callback = callback_;
        emit CallbackConfigured(callback_);
    }

    function keyFor(address position, address pool, uint8 action) public pure returns (bytes32) {
        return keccak256(abi.encode(V3Market.BASE, position, pool, V3Market.WETH, V3Market.USDC, action));
    }

    /// @notice The caller IS the Aave position holder (including a smart account), never tx.origin.
    /// cap is a lifetime budget in the action token's native units, including prior spending.
    function register(address pool, uint8 action, uint256 threshold, uint256 target, uint256 cap)
        external
        returns (bytes32 key)
    {
        require(callback != address(0), "Wire callback first");
        require(approvedPositions[msg.sender], "Position not approved");
        require(pool == V3Market.POOL && allowedPools[pool], "Pool not allowed");
        require(action == REPAY || action == TOP_UP, "Invalid action");
        require(threshold > 1e18 && target > threshold && target <= MAX_TARGET, "Invalid health bounds");
        (, uint256 debt,,,,) = IAavePoolV3(pool).getUserAccountData(msg.sender);
        require(debt != 0 && supportedPosition(msg.sender), "No supported position");
        RetiveReserveV3 reserve = action == REPAY
            ? IPolicyReservesV3(callback).reserveUsdc()
            : IPolicyReservesV3(callback).reserveWeth();
        require(reserve.reserveBalance(msg.sender) > 0, "Empty action reserve");
        key = keyFor(msg.sender, pool, action);
        Policy storage p = policies[key];
        require(cap > 0 && cap >= p.spent, "Invalid cap");
        if (!p.active) {
            require(activeCount < MAX_POLICIES, "Policy limit");
            ++activeCount;
        }
        uint256 spent = p.spent;
        policies[key] = Policy(
            msg.sender, pool, V3Market.WETH, V3Market.USDC, action, threshold, target, cap, spent, true
        );
        configurationBlock[key] = block.number;
        emit PolicyRegistered(key, msg.sender, action, threshold, target, cap, spent);
        emit PolicyStatus(key, true, ++revision[key]);
    }

    function clear(bytes32 key) external {
        Policy storage p = policies[key];
        require(msg.sender == p.owner, "Only position owner");
        require(p.active, "Already inactive");
        p.active = false;
        --activeCount;
        configurationBlock[key] = block.number;
        emit PolicyStatus(key, false, ++revision[key]);
    }

    function getPolicy(bytes32 key) external view returns (Policy memory) {
        return policies[key];
    }

    function recordSpend(bytes32 key, uint256 amount) external {
        require(msg.sender == callback, "Only callback");
        Policy storage p = policies[key];
        require(p.active && allowedPools[p.pool], "Policy disabled");
        require(amount <= p.cap - p.spent, "Budget exceeded");
        p.spent += amount;
        emit BudgetSpent(key, amount, p.spent);
    }

    /// @dev E-mode changes asset LTs; phase 1 deliberately does not support it.
    /// Validate debt and collateral in THIS pool, not a wallet-wide position cache.
    function supportedPosition(address position) public view returns (bool) {
        if (IAavePoolV3(V3Market.POOL).getUserEMode(position) != 0) return false;
        (,, address variableDebt) = IAaveDataV3(V3Market.DATA).getReserveTokensAddresses(V3Market.USDC);
        (uint256 wethBalance,,,,,,,, bool collateralEnabled) =
            IAaveDataV3(V3Market.DATA).getUserReserveData(V3Market.WETH, position);
        return wethBalance > 0 && collateralEnabled && IERC20V3(variableDebt).balanceOf(position) > 0;
    }
}
