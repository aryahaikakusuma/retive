// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {MockUSD} from "./MockUSD.sol";

/// @notice Testnet demo: native ETH collateral, mock USD debt, and an owner-controlled price.
/// @dev No interest, liquidation engine, or real oracle. Never use with real funds.
contract MockLendingProtocol {
    struct Position {
        uint256 collateral;
        uint256 debt;
    }

    address public immutable owner = msg.sender;
    MockUSD public immutable token;
    uint256 public price = 2000e18;
    uint256 public constant LIQUIDATION_THRESHOLD_BPS = 8000;
    mapping(address => Position) public positions;

    event HealthFactorUpdated(address indexed user, uint256 healthFactor);
    event PriceUpdated(uint256 previousPrice, uint256 newPrice, uint256 timestamp);
    event Repaid(address indexed user, address indexed payer, uint256 amount);

    constructor() {
        token = new MockUSD();
    }

    function deposit() external payable {
        require(msg.value > 0, "Zero deposit");
        positions[msg.sender].collateral += msg.value;
        emit HealthFactorUpdated(msg.sender, healthFactor(msg.sender));
    }

    function borrow(uint256 amount) external {
        require(amount > 0, "Zero borrow");
        positions[msg.sender].debt += amount;
        require(healthFactor(msg.sender) >= 1e18, "Unsafe position");
        require(token.transfer(msg.sender, amount), "Transfer failed");
        emit HealthFactorUpdated(msg.sender, healthFactor(msg.sender));
    }

    function withdraw(uint256 amount) external {
        Position storage position = positions[msg.sender];
        require(amount > 0 && amount <= position.collateral, "Invalid withdrawal");
        position.collateral -= amount;
        require(healthFactor(msg.sender) >= 1e18, "Unsafe position");
        (bool success,) = payable(msg.sender).call{value: amount}("");
        require(success, "ETH transfer failed");
        emit HealthFactorUpdated(msg.sender, healthFactor(msg.sender));
    }

    /// @notice Any payer may repay a user's debt, but must supply actual mock tokens.
    function repay(address user, uint256 amount) external {
        require(amount > 0 && amount <= positions[user].debt, "Invalid repayment");
        positions[user].debt -= amount;
        require(token.transferFrom(msg.sender, address(this), amount), "Transfer failed");
        emit Repaid(user, msg.sender, amount);
        emit HealthFactorUpdated(user, healthFactor(user));
    }

    /// @dev ponytail: emits for one selected user only; multi-user price fan-out is outside Phase 1.
    function simulatePriceDrop(address user, uint256 newPrice) external {
        require(msg.sender == owner, "Only owner");
        require(newPrice > 0 && newPrice < price, "Price must decrease");
        emit PriceUpdated(price, newPrice, block.timestamp);
        price = newPrice;
        emit HealthFactorUpdated(user, healthFactor(user));
    }

    /// @return Health factor scaled by 1e18; debt-free positions return uint256.max.
    function healthFactor(address user) public view returns (uint256) {
        Position memory position = positions[user];
        if (position.debt == 0) return type(uint256).max;
        uint256 collateralValue = position.collateral * price / 1e18;
        return collateralValue * LIQUIDATION_THRESHOLD_BPS / 10_000 * 1e18 / position.debt;
    }
}
