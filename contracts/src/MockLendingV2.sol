// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {MockLendingProtocol} from "./MockLendingProtocol.sol";

/// @notice Fresh V2 mock deployment; leaves historical V1 source and proof unchanged.
contract MockLendingV2 is MockLendingProtocol {
    address public collateralVault;
    event CollateralVaultConfigured(address indexed vault);
    event CollateralAdded(address indexed user, address indexed payer, uint256 amount);

    /// @notice One-time V2 wiring; restrict sponsored health events to our funded reserve vault.
    function setCollateralVault(address vault) external {
        require(msg.sender == owner, "Only owner");
        require(collateralVault == address(0) && vault.code.length > 0, "Invalid vault");
        collateralVault = vault;
        emit CollateralVaultConfigured(vault);
    }

    /// @notice Only the configured vault may sponsor collateral; users still call deposit() themselves.
    function depositFor(address user) external payable {
        require(msg.sender == collateralVault, "Only collateral vault");
        require(user != address(0), "Invalid beneficiary");
        require(msg.value > 0, "Zero deposit");
        positions[user].collateral += msg.value;
        emit CollateralAdded(user, msg.sender, msg.value);
        emit HealthFactorUpdated(user, healthFactor(user));
    }
}
