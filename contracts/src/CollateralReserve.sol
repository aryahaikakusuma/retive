// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {MockLendingV2} from "./MockLendingV2.sol";

/// @notice ETH collateral custody, deliberately outside AbstractPayer's gas-payment balance.
contract CollateralReserve {
    address public immutable callback = msg.sender;
    MockLendingV2 public immutable lending;
    address public immutable protectedUser;
    uint256 public reserve;
    // A refill cannot hide that the user emptied this reserve during a recovery cycle.
    uint256 public depletionNonce;
    bool private entered;

    event Funded(uint256 amount);
    event Withdrawn(uint256 amount);
    event ToppedUp(address indexed user, uint256 amount);

    constructor(MockLendingV2 lending_, address user_) {
        require(address(lending_).code.length > 0 && user_ != address(0), "Invalid position");
        lending = lending_;
        protectedUser = user_;
    }

    modifier nonReentrant() {
        require(!entered, "Reentrant call");
        entered = true;
        _;
        entered = false;
    }

    function fund() external payable nonReentrant {
        require(msg.sender == protectedUser, "Only protected user");
        require(msg.value > 0, "Zero reserve");
        reserve += msg.value;
        emit Funded(msg.value);
    }

    function withdraw(uint256 amount) external nonReentrant {
        require(msg.sender == protectedUser, "Only protected user");
        require(amount > 0 && amount <= reserve, "Invalid withdrawal");
        reserve -= amount;
        if (reserve == 0) depletionNonce++;
        (bool success,) = payable(protectedUser).call{value: amount}("");
        require(success, "ETH transfer failed");
        emit Withdrawn(amount);
    }

    /// @dev No arbitrary destination: the callback can only credit this user's lending collateral.
    function topUp(uint256 amount) external nonReentrant {
        require(msg.sender == callback, "Only callback");
        require(amount > 0 && amount <= reserve, "Invalid top-up");
        reserve -= amount;
        lending.depositFor{value: amount}(protectedUser);
        emit ToppedUp(protectedUser, amount);
    }
}
