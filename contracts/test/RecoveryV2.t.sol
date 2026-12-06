// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {RetiveV2Fixture} from "./RetiveV2.t.sol";
import {RetiveCallbackV2} from "../src/RetiveCallbackV2.sol";
import {IReactive} from "@reactive/src/interfaces/IReactive.sol";
import {Vm} from "forge-std/Test.sol";

contract RecoveryV2Test is RetiveV2Fixture {
    function testRecoveryAtExactTriggerReachesTargetThroughActualLogs() public {
        vm.prank(user);
        vault.fund{value: 0.0001 ether}();
        enable(RetiveCallbackV2.Action.TopUp);
        vm.recordLogs();
        drop(1625e18);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        for (uint256 step = 1; step <= 3; step++) {
            bool found;
            for (uint256 i; i < logs.length; i++) {
                if (
                    logs[i].emitter != address(lending)
                        || uint256(logs[i].topics[0]) != reactive.HEALTH_TOPIC()
                ) continue;
                IReactive.LogRecord memory log = logFor(abi.decode(logs[i].data, (uint256)));
                log.txHash = step;
                log.logIndex = i;
                uint256 beforeRequests = service.requests();
                react(log);
                assertEq(service.requests(), beforeRequests + 1);
                bytes32 id = keccak256(
                    abi.encode(log.chainId, log.contractAddress, log.blockHash, log.txHash, log.logIndex)
                );
                uint256 beforeReserve = vault.reserve();
                vm.recordLogs();
                deliver(uint256(id), log.blockNumber);
                logs = vm.getRecordedLogs();
                assertLe(beforeReserve - vault.reserve(), callback.topUpAmount());
                assertEq(callback.recoveryActive(), step < 3);
                found = true;
                break;
            }
            assertTrue(found, "Real health event must continue the cycle");
        }
        (uint256 collateral, uint256 debt) = lending.positions(user);
        assertEq(collateral, 1538461538461539);
        assertEq(debt, 1e18);
        assertGe(lending.healthFactor(user), callback.targetHealth());
        // One less wei of collateral is below target: the final step does not overspend.
        uint256 previousAdjusted = ((collateral - 1) * lending.price() / 1e18) * 8000 / 10000;
        assertLt(previousAdjusted * 1e18 / debt, callback.targetHealth());
        assertEq(vault.reserve(), 0.0006 ether - (collateral - 0.001 ether));
        assertEq(callback.reserve(), 0.5e18);
        react(logFor(lending.healthFactor(user)));
        assertEq(service.requests(), 4); // Final target event is forwarded but cannot spend.
        deliver(999, block.number);
        assertEq(vault.reserve(), 0.0006 ether - (collateral - 0.001 ether));
    }

    function testRecoveryDoesNotStartBetweenTriggerAndTarget() public {
        enable(RetiveCallbackV2.Action.TopUp);
        drop(1750e18);
        react(logFor(lending.healthFactor(user)));
        assertEq(service.requests(), 1); // Transport forwards; Base authorizes spending.
        deliver(1, block.number);
        assertFalse(callback.recoveryActive());
        assertEq(vault.reserve(), 0.0005 ether);
    }

    function testRecoveryExhaustionStopsWithoutFallbackOrImplicitRestart() public {
        enable(RetiveCallbackV2.Action.TopUp);
        drop(1625e18);
        deliver(1, block.number);
        assertTrue(callback.recoveryActive());
        deliver(2, block.number);
        assertEq(lending.healthFactor(user), 1.95e18);
        assertFalse(callback.recoveryActive());
        assertEq(vault.reserve(), 0);
        vm.prank(user);
        vault.fund{value: 0.001 ether}();
        deliver(3, block.number);
        assertEq(vault.reserve(), 0.001 ether);
        assertEq(callback.reserve(), 0.5e18);
        drop(1000e18); // A new <=1.30 event can start a new cycle.
        deliver(4, block.number);
        assertTrue(callback.recoveryActive());
        assertEq(vault.reserve(), 0.00075 ether);
    }

    function testRecoveryRepayFinalStepCappedAtTarget() public {
        enable(RetiveCallbackV2.Action.Repay);
        drop(1625e18);
        deliver(1, block.number);
        assertTrue(callback.recoveryActive());
        deliver(2, block.number);
        (, uint256 debt) = lending.positions(user);
        assertEq(debt, 0.65e18);
        assertEq(callback.reserve(), 0.15e18);
        assertEq(lending.healthFactor(user), 2e18);
        assertFalse(callback.recoveryActive());
        assertEq(vault.reserve(), 0.0005 ether);
        deliver(3, block.number);
        assertEq(callback.reserve(), 0.15e18);
    }

    function testRecoveryModeChangeClearsCycleAndRejectsQueuedRequest() public {
        enable(RetiveCallbackV2.Action.TopUp);
        drop(1625e18);
        deliver(1, block.number);
        uint256 oldBlock = block.number;
        enable(RetiveCallbackV2.Action.Repay);
        assertFalse(callback.recoveryActive());
        deliver(2, oldBlock);
        deliver(3, block.number);
        assertEq(callback.reserve(), 0.5e18);
        assertEq(vault.reserve(), 0.00025 ether);
    }

    function testFuzzRecoveryTopUpRoundingAndCaps(uint96 rawPrice) public {
        uint256 price = bound(rawPrice, 1000e18, 1625e18);
        vm.prank(user);
        vault.fund{value: 0.002 ether}();
        enable(RetiveCallbackV2.Action.TopUp);
        drop(price);
        for (uint256 id = 1; id <= 8 && lending.healthFactor(user) < 2e18; id++) {
            uint256 beforeReserve = vault.reserve();
            deliver(id, block.number);
            assertLe(beforeReserve - vault.reserve(), callback.topUpAmount());
        }
        (uint256 collateral, uint256 debt) = lending.positions(user);
        assertGe(lending.healthFactor(user), 2e18);
        assertFalse(callback.recoveryActive());
        uint256 previousAdjusted = ((collateral - 1) * price / 1e18) * 8000 / 10000;
        assertLt(previousAdjusted * 1e18 / debt, 2e18);
        assertEq(collateral + vault.reserve(), 0.0035 ether);
        assertEq(debt, 1e18);
        assertEq(callback.reserve(), 0.5e18);
    }

    function testFuzzRecoveryRepayRoundingAndCaps(uint96 rawPrice) public {
        uint256 price = bound(rawPrice, 1, 1625e18);
        vm.startPrank(user);
        lending.token().approve(address(callback), 0.5e18);
        callback.fundReserve(0.5e18);
        vm.stopPrank();
        enable(RetiveCallbackV2.Action.Repay);
        drop(price);
        for (uint256 id = 1; id <= 4 && lending.healthFactor(user) < 2e18; id++) {
            uint256 beforeReserve = callback.reserve();
            deliver(id, block.number);
            assertLe(beforeReserve - callback.reserve(), callback.repayAmount());
        }
        (uint256 collateral, uint256 debt) = lending.positions(user);
        assertGe(lending.healthFactor(user), 2e18);
        assertFalse(callback.recoveryActive());
        uint256 adjusted = (collateral * price / 1e18) * 8000 / 10000;
        assertLt(adjusted * 1e18 / (debt + 1), 2e18);
        assertEq(callback.reserve(), debt);
        assertEq(collateral, 0.001 ether);
        assertEq(vault.reserve(), 0.0005 ether);
    }

    function testRecoveryContinuationFailurePreservesCycleAndCanRetry() public {
        enable(RetiveCallbackV2.Action.TopUp);
        drop(1625e18);
        deliver(1, block.number);
        vm.mockCallRevert(address(lending), abi.encodeCall(lending.depositFor, (user)), "blocked");
        vm.prank(PROXY);
        vm.expectRevert();
        callback.protect(address(reactive), bytes32(uint256(2)), block.number);
        assertTrue(callback.recoveryActive());
        assertFalse(callback.processed(bytes32(uint256(2))));
        assertEq(vault.reserve(), 0.00025 ether);
        vm.clearMockedCalls();
        deliver(2, block.number);
        assertFalse(callback.recoveryActive());
        assertEq(vault.reserve(), 0);
    }

    function testRecoveryRepricesEachStepWhenPriceGapsLower() public {
        vm.prank(user);
        vault.fund{value: 0.002 ether}();
        enable(RetiveCallbackV2.Action.TopUp);
        drop(1625e18);
        deliver(1, block.number);
        drop(1000e18);
        for (uint256 id = 2; id <= 6; id++) {
            deliver(id, block.number);
        }
        (uint256 collateral, uint256 debt) = lending.positions(user);
        assertEq(collateral, 0.0025 ether);
        assertEq(debt, 1e18);
        assertEq(lending.healthFactor(user), 2e18);
        assertFalse(callback.recoveryActive());
    }

    function testRecoveryEmptyAndRefillVaultCannotResumeOldCycle() public {
        enable(RetiveCallbackV2.Action.TopUp);
        drop(1625e18);
        deliver(1, block.number);
        vm.startPrank(user);
        vault.withdraw(0.00025 ether);
        assertFalse(callback.recoveryActive());
        vault.fund{value: 0.001 ether}();
        vm.stopPrank();
        deliver(2, block.number);
        assertFalse(callback.recoveryActive());
        assertEq(vault.reserve(), 0.001 ether);
        assertEq(lending.healthFactor(user), 1.625e18);
        drop(1000e18);
        deliver(3, block.number);
        deliver(4, block.number);
        assertTrue(callback.recoveryActive());
        assertEq(lending.healthFactor(user), 1.4e18);
        deliver(5, block.number);
        assertEq(lending.healthFactor(user), 1.6e18);
        assertTrue(callback.recoveryActive());
    }

    function testRecoveryEmptyAndRefillTokenReserveCannotResumeOldCycle() public {
        enable(RetiveCallbackV2.Action.Repay);
        drop(1625e18);
        deliver(1, block.number);
        vm.startPrank(user);
        callback.withdrawReserve(0.25e18);
        assertFalse(callback.recoveryActive());
        lending.token().approve(address(callback), 0.25e18);
        callback.fundReserve(0.25e18);
        vm.stopPrank();
        deliver(2, block.number);
        assertFalse(callback.recoveryActive());
        assertEq(callback.reserve(), 0.25e18);
        (, uint256 debt) = lending.positions(user);
        assertEq(debt, 0.75e18);
    }

    function testRecoveryTopUpIgnoresUnselectedTokenReserveWithdrawal() public {
        enable(RetiveCallbackV2.Action.TopUp);
        drop(1625e18);
        deliver(1, block.number);
        vm.prank(user);
        callback.withdrawReserve(0.5e18);
        assertTrue(callback.recoveryActive());
        deliver(2, block.number);
        assertEq(lending.healthFactor(user), 1.95e18);
    }

    function testRecoveryRepayIgnoresUnselectedVaultWithdrawal() public {
        enable(RetiveCallbackV2.Action.Repay);
        drop(1625e18);
        deliver(1, block.number);
        vm.prank(user);
        vault.withdraw(0.0005 ether);
        assertTrue(callback.recoveryActive());
        deliver(2, block.number);
        assertEq(lending.healthFactor(user), 2e18);
    }

    function testRecoveryUsesCurrentHealthNotTransientExternalRecovery() public {
        enable(RetiveCallbackV2.Action.TopUp);
        drop(1625e18);
        deliver(1, block.number);
        vm.startPrank(user);
        lending.deposit{value: 0.001 ether}();
        assertGe(lending.healthFactor(user), 2e18);
        lending.withdraw(0.001 ether);
        vm.stopPrank();
        // No callback observed the temporary >=2 state. Either queued event now
        // sees current HF 1.625 and continues the still-active cycle, within its cap.
        deliver(2, block.number);
        assertEq(lending.healthFactor(user), 1.95e18);
        assertEq(vault.reserve(), 0);
        assertFalse(callback.recoveryActive());
    }

    function testRecoveryWithdrawalThenCallbackStopsCycle() public {
        enable(RetiveCallbackV2.Action.TopUp);
        drop(1625e18);
        deliver(1, block.number);
        vm.prank(user);
        vault.withdraw(0.00025 ether);
        deliver(2, block.number);
        assertFalse(callback.recoveryActive());
        assertEq(lending.healthFactor(user), 1.625e18);
    }

    function testRecoveryExternalDepositReachesTargetAndClearsCycle() public {
        enable(RetiveCallbackV2.Action.TopUp);
        drop(1625e18);
        deliver(1, block.number);
        vm.prank(user);
        lending.deposit{value: 0.001 ether}();
        deliver(2, block.number);
        assertFalse(callback.recoveryActive());
        assertEq(vault.reserve(), 0.00025 ether);
    }
}
