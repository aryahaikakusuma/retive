// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {AbstractCallback} from "@reactive/src/base/AbstractCallback.sol";
import {IPayable} from "@reactive/src/interfaces/IPayable.sol";
import {MockLendingProtocol} from "./MockLendingProtocol.sol";
import {MockUSD} from "./MockUSD.sol";

/// @notice Partial debt repayment from a single user's explicitly funded mock-token reserve.
contract RetiveCallback is AbstractCallback {
    MockLendingProtocol public immutable lending;
    MockUSD public immutable token;
    address public immutable protectedUser;
    uint256 public immutable threshold;
    uint256 public immutable repayAmount;
    uint256 public reserve;
    mapping(bytes32 => bool) public processed;

    enum SkipReason {
        Duplicate,
        Healthy,
        EmptyReserve
    }

    event ReserveFunded(uint256 amount);
    event ReserveWithdrawn(uint256 amount);
    event ProtectionSkipped(bytes32 indexed eventId, SkipReason reason);
    event ProtectionExecuted(
        bytes32 indexed eventId,
        address indexed user,
        uint256 repaid,
        uint256 healthBefore,
        uint256 healthAfter,
        uint256 timestamp
    );

    constructor(
        IPayable proxy_,
        address reactive_,
        MockLendingProtocol lending_,
        address user_,
        uint256 threshold_,
        uint256 repayAmount_
    ) payable AbstractCallback(proxy_, reactive_) {
        require(address(proxy_).code.length > 0 && reactive_ != address(0), "Invalid transport");
        require(address(lending_).code.length > 0 && user_ != address(0), "Invalid position");
        require(threshold_ > 1e18 && repayAmount_ > 0, "Invalid protection");
        lending = lending_;
        token = lending_.token();
        protectedUser = user_;
        threshold = threshold_;
        repayAmount = repayAmount_;
        require(token.approve(address(lending_), type(uint256).max), "Approval failed");
    }

    function fundReserve(uint256 amount) external {
        require(msg.sender == protectedUser, "Only protected user");
        require(amount > 0, "Zero reserve");
        require(token.transferFrom(msg.sender, address(this), amount), "Transfer failed");
        reserve += amount;
        emit ReserveFunded(amount);
    }

    function withdrawReserve(uint256 amount) external {
        require(msg.sender == protectedUser, "Only protected user");
        require(amount <= reserve, "Insufficient reserve");
        reserve -= amount;
        require(token.transfer(msg.sender, amount), "Transfer failed");
        emit ReserveWithdrawn(amount);
    }

    function protect(address reactive_, bytes32 eventId)
        external
        onlyServiceProvider
        onlyCallbackSender(reactive_)
    {
        if (processed[eventId]) {
            emit ProtectionSkipped(eventId, SkipReason.Duplicate);
            return;
        }
        processed[eventId] = true;

        // Never trust a delayed origin health value; the position may already have recovered.
        uint256 healthBefore = lending.healthFactor(protectedUser);
        if (healthBefore >= threshold) {
            emit ProtectionSkipped(eventId, SkipReason.Healthy);
            return;
        }
        if (reserve == 0) {
            emit ProtectionSkipped(eventId, SkipReason.EmptyReserve);
            return;
        }

        (, uint256 debt) = lending.positions(protectedUser);
        uint256 amount = repayAmount;
        if (amount > debt) amount = debt;
        if (amount > reserve) amount = reserve;
        reserve -= amount;
        lending.repay(protectedUser, amount);
        emit ProtectionExecuted(
            eventId, protectedUser, amount, healthBefore, lending.healthFactor(protectedUser), block.timestamp
        );
    }

    function coverDebt() external {
        _coverDebt();
    }
}
