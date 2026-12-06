// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {AbstractReactive} from "@reactive/src/base/AbstractReactive.sol";
import {ISystemContract} from "@reactive/src/interfaces/ISystemContract.sol";

/// @notice V2 transport includes the Base origin block for configuration-stale request rejection.
contract RetiveReactiveV2 is AbstractReactive {
    address public immutable owner = msg.sender;
    uint256 public immutable originChainId;
    address public immutable lending;
    address public immutable protectedUser;
    uint256 public constant threshold = 1.3e18;
    uint256 public constant HEALTH_TOPIC = uint256(keccak256("HealthFactorUpdated(address,uint256)"));
    uint64 public constant CALLBACK_GAS_LIMIT = 500_000;
    address public callback;
    mapping(bytes32 => bool) public requested;

    event CallbackConfigured(address indexed callback);
    event ProtectionRequested(bytes32 indexed eventId, uint256 indexed originTxHash, uint256 healthFactor);

    constructor(uint256 originChainId_, address lending_, address user_) payable {
        require(originChainId_ != 0 && lending_ != address(0) && user_ != address(0), "Invalid origin");
        originChainId = originChainId_;
        lending = lending_;
        protectedUser = user_;
        SYSTEM.subscribe(
            originChainId_, lending_, HEALTH_TOPIC, uint256(uint160(user_)), REACTIVE_IGNORE, REACTIVE_IGNORE
        );
    }

    function setCallback(address callback_) external {
        require(msg.sender == owner, "Only owner");
        require(callback == address(0) && callback_ != address(0), "Invalid callback");
        callback = callback_;
        emit CallbackConfigured(callback_);
    }

    function react(LogRecord memory log_) external onlySystem {
        if (
            callback == address(0) || log_.chainId != originChainId || log_.contractAddress != lending
                || log_.topic0 != HEALTH_TOPIC || log_.topic1 != uint256(uint160(protectedUser))
                || log_.opCode != 2 || log_.data.length != 32
        ) return;
        uint256 health = abi.decode(log_.data, (uint256));
        // Base owns recovery state. Forward every valid user health event, including
        // above-trigger continuation and target/debt-free events that can close a cycle.
        // This can incur fees even when Base skips spending; no off-chain keeper is used.
        bytes32 eventId = keccak256(
            abi.encode(log_.chainId, log_.contractAddress, log_.blockHash, log_.txHash, log_.logIndex)
        );
        if (requested[eventId]) return;
        requested[eventId] = true;
        SYSTEM.requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: originChainId,
                recipient: callback,
                gasLimit: CALLBACK_GAS_LIMIT,
                payload: abi.encodeWithSignature(
                    "protect(address,bytes32,uint256)", address(0), eventId, log_.blockNumber
                )
            })
        );
        emit ProtectionRequested(eventId, log_.txHash, health);
    }

    function coverDebt() external {
        _coverDebt();
    }
}
