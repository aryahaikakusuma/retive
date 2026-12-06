// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {AbstractReactive} from "@reactive/src/base/AbstractReactive.sol";
import {ISystemContract} from "@reactive/src/interfaces/ISystemContract.sol";

/// @notice Omni subscription for one protected position on one origin/destination chain.
contract RetiveReactive is AbstractReactive {
    address public immutable owner = msg.sender;
    uint256 public immutable originChainId;
    address public immutable lending;
    address public immutable protectedUser;
    uint256 public immutable threshold;
    uint256 public constant HEALTH_TOPIC = uint256(keccak256("HealthFactorUpdated(address,uint256)"));
    uint64 public constant CALLBACK_GAS_LIMIT = 500_000;
    address public callback;
    mapping(bytes32 => bool) public requested;

    event CallbackConfigured(address indexed callback);
    event ProtectionRequested(bytes32 indexed eventId, uint256 indexed originTxHash, uint256 healthFactor);

    constructor(uint256 originChainId_, address lending_, address user_, uint256 threshold_) payable {
        require(originChainId_ != 0 && lending_ != address(0) && user_ != address(0), "Invalid origin");
        require(threshold_ > 1e18, "Invalid threshold");
        originChainId = originChainId_;
        lending = lending_;
        protectedUser = user_;
        threshold = threshold_;
        // The user is indexed in topic1. Omni has no separate ReactVM state or vmOnly modifier.
        SYSTEM.subscribe(
            originChainId_, lending_, HEALTH_TOPIC, uint256(uint160(user_)), REACTIVE_IGNORE, REACTIVE_IGNORE
        );
    }

    /// @notice One-time wiring breaks the cross-chain constructor address dependency.
    function setCallback(address callback_) external {
        require(msg.sender == owner, "Only owner");
        require(callback == address(0) && callback_ != address(0), "Invalid callback");
        callback = callback_;
        emit CallbackConfigured(callback_);
    }

    function react(LogRecord memory log_) external onlySystem {
        // Ignore unrelated/malformed logs without reverting: even failed reactions are billed.
        if (
            callback == address(0) || log_.chainId != originChainId || log_.contractAddress != lending
                || log_.topic0 != HEALTH_TOPIC || log_.topic1 != uint256(uint160(protectedUser))
                || log_.opCode != 2 || log_.data.length != 32
        ) return;
        uint256 health = abi.decode(log_.data, (uint256));
        if (health >= threshold) return;

        bytes32 eventId = keccak256(
            abi.encode(log_.chainId, log_.contractAddress, log_.blockHash, log_.txHash, log_.logIndex)
        );
        if (requested[eventId]) return;
        requested[eventId] = true;

        // Omni replaces address(0) with THIS reactive contract's address, not the deployer's.
        SYSTEM.requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: originChainId,
                recipient: callback,
                gasLimit: CALLBACK_GAS_LIMIT,
                payload: abi.encodeWithSignature("protect(address,bytes32)", address(0), eventId)
            })
        );
        emit ProtectionRequested(eventId, log_.txHash, health);
    }

    function coverDebt() external {
        _coverDebt();
    }
}
