// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {AbstractReactive} from "@reactive/src/base/AbstractReactive.sol";
import {ISystemContract} from "@reactive/src/interfaces/ISystemContract.sol";
import {V3Market} from "./AaveV3.sol";

/// @notice Feed is resolved on the Base fork by DeployV3, then stored here on Lasna.
/// No Base RPC/state read exists inside react() or this Lasna constructor.
contract RetiveReactiveV3 is AbstractReactive {
    address public immutable owner;
    address public immutable policy;
    address public immutable feed;
    address public callback;
    uint256 public constant ORIGIN_CHAIN_ID = 84532;
    uint256 public constant MAX_POLICIES = V3Market.MAX_POLICIES;
    uint64 public constant CALLBACK_GAS_LIMIT = 800_000;
    uint256 public constant ANSWER_TOPIC = uint256(keccak256("AnswerUpdated(int256,uint256,uint256)"));
    uint256 public constant POLICY_TOPIC = uint256(keccak256("PolicyStatus(bytes32,bool,uint256)"));
    // Allocated once from the shared bound; neither array is ever resized.
    bytes32[] public keys;
    bytes32[] public pending;
    mapping(bytes32 => uint256) public revisions;
    mapping(bytes32 => bool) public requested;

    event CallbackConfigured(address indexed callback);
    event PolicyTracked(bytes32 indexed key, bool active, uint256 revision);
    event PolicyQueued(bytes32 indexed key, uint256 revision);
    event ProtectionRequested(
        bytes32 indexed eventId,
        bytes32 indexed key,
        uint256 indexed originTxHash,
        uint256 originBlock,
        uint256 updatedAt
    );

    constructor(address owner_, address policy_, address resolvedFeed) payable {
        require(block.chainid == V3Market.LASNA && owner_ != address(0), "Invalid deployment");
        require(policy_ != address(0) && resolvedFeed != address(0), "Invalid origin contracts");
        owner = owner_;
        policy = policy_;
        feed = resolvedFeed;
        keys = new bytes32[](MAX_POLICIES);
        pending = new bytes32[](MAX_POLICIES);
        SYSTEM.subscribe(
            ORIGIN_CHAIN_ID, policy_, POLICY_TOPIC, REACTIVE_IGNORE, REACTIVE_IGNORE, REACTIVE_IGNORE
        );
        SYSTEM.subscribe(
            ORIGIN_CHAIN_ID, resolvedFeed, ANSWER_TOPIC, REACTIVE_IGNORE, REACTIVE_IGNORE, REACTIVE_IGNORE
        );
    }

    function setCallback(address callback_) external {
        require(msg.sender == owner, "Only owner");
        require(callback == address(0) && callback_ != address(0), "Invalid callback");
        callback = callback_;
        emit CallbackConfigured(callback_);
    }

    function react(LogRecord memory log_) external onlySystem {
        if (log_.chainId != ORIGIN_CHAIN_ID || log_.opCode != 2) return;
        if (log_.contractAddress == policy && log_.topic0 == POLICY_TOPIC) {
            _track(log_);
            return;
        }
        if (
            callback == address(0) || log_.contractAddress != feed || log_.topic0 != ANSWER_TOPIC
                || log_.data.length != 32
        ) return;
        bytes32 eventId =
            keccak256(abi.encode(ORIGIN_CHAIN_ID, feed, log_.blockHash, log_.txHash, log_.logIndex));
        if (requested[eventId]) return;
        requested[eventId] = true;
        uint256 updatedAt = abi.decode(log_.data, (uint256));
        // Stale feed rounds still dispatch: only the callback can decide from current Aave HF.
        for (uint256 i; i < MAX_POLICIES; ++i) {
            bytes32 key = keys[i];
            if (key == bytes32(0)) continue;
            SYSTEM.requestCallbackV_1_0(
                ISystemContract.CallbackConfiguration_V_1_0({
                    chainId: ORIGIN_CHAIN_ID,
                    recipient: callback,
                    gasLimit: CALLBACK_GAS_LIMIT,
                    payload: abi.encodeWithSignature(
                        "protect(address,bytes32,bytes32,uint256,uint256)",
                        address(0),
                        eventId,
                        key,
                        log_.blockNumber,
                        updatedAt
                    )
                })
            );
            emit ProtectionRequested(eventId, key, log_.txHash, log_.blockNumber, updatedAt);
        }
    }

    function _track(LogRecord memory log_) internal {
        if (log_.data.length != 64 || log_.topic1 == 0) return;
        (uint256 activeWord, uint256 revision) = abi.decode(log_.data, (uint256, uint256));
        bytes32 key = bytes32(log_.topic1);
        if (activeWord > 1 || revision <= revisions[key]) return;
        uint256 empty = MAX_POLICIES;
        for (uint256 i; i < MAX_POLICIES; ++i) {
            if (keys[i] == key) {
                revisions[key] = revision;
                emit PolicyTracked(key, activeWord == 1, revision);
                if (activeWord == 0) {
                    keys[i] = bytes32(0);
                    _drainPending(i);
                }
                return;
            }
            if (keys[i] == bytes32(0)) empty = i;
        }
        uint256 pendingEmpty = MAX_POLICIES;
        for (uint256 i; i < MAX_POLICIES; ++i) {
            if (pending[i] == key) {
                revisions[key] = revision;
                if (activeWord == 0) {
                    pending[i] = bytes32(0);
                    emit PolicyTracked(key, false, revision);
                } else {
                    emit PolicyQueued(key, revision);
                }
                return;
            }
            if (pending[i] == bytes32(0)) pendingEmpty = i;
        }
        if (activeWord == 0) {
            revisions[key] = revision;
            emit PolicyTracked(key, false, revision);
        } else if (empty != MAX_POLICIES) {
            keys[empty] = key;
            revisions[key] = revision;
            emit PolicyTracked(key, true, revision);
        } else {
            // Bounded storage cannot absorb unlimited reordering. Explicitly revert (no revision
            // advance) if both sets are full, so the status remains retryable instead of being dropped.
            require(pendingEmpty != MAX_POLICIES, "Pending policy limit");
            pending[pendingEmpty] = key;
            revisions[key] = revision;
            emit PolicyQueued(key, revision);
        }
    }

    /// @dev An active clear frees one slot. Promote one live pending key in at most MAX_POLICIES steps.
    function _drainPending(uint256 slot) internal {
        for (uint256 i; i < MAX_POLICIES; ++i) {
            bytes32 key = pending[i];
            if (key == bytes32(0)) continue;
            pending[i] = bytes32(0);
            keys[slot] = key;
            emit PolicyTracked(key, true, revisions[key]);
            return;
        }
    }

    function coverDebt() external {
        _coverDebt();
    }
}
