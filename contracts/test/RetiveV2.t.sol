// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Test, Vm} from "forge-std/Test.sol";
import {IReactive} from "@reactive/src/interfaces/IReactive.sol";
import {IPayable} from "@reactive/src/interfaces/IPayable.sol";
import {MockService} from "./Retive.t.sol";
import {MockLendingV2} from "../src/MockLendingV2.sol";
import {RetiveReactiveV2} from "../src/RetiveReactiveV2.sol";
import {RetiveCallbackV2} from "../src/RetiveCallbackV2.sol";
import {CollateralReserve} from "../src/CollateralReserve.sol";

contract WithdrawalReceiver {
    CollateralReserve public vault;
    bool public reject;
    bool public reentered;

    function configure(CollateralReserve vault_, bool reject_) external {
        vault = vault_;
        reject = reject_;
    }

    function fund() external payable {
        vault.fund{value: msg.value}();
    }

    function withdraw(uint256 amount) external {
        vault.withdraw(amount);
    }

    receive() external payable {
        require(!reject, "Reject ETH");
        (reentered,) = address(vault).call(abi.encodeCall(vault.withdraw, (1)));
    }
}

abstract contract RetiveV2Fixture is Test {
    address constant SYSTEM = 0x8888888888888888888888888888888888888888;
    address constant PROXY = 0x476F44b11F5C942c58f4c8E3d0300E5710743585;
    address user = address(0xA11CE);
    MockLendingV2 lending;
    RetiveReactiveV2 reactive;
    RetiveCallbackV2 callback;
    CollateralReserve vault;
    MockService service;

    function setUp() public {
        vm.chainId(84532);
        vm.roll(100);
        vm.deal(user, 1 ether);
        vm.deal(address(this), 10 ether);
        MockService template = new MockService();
        vm.etch(SYSTEM, address(template).code);
        vm.etch(PROXY, address(template).code);
        service = MockService(payable(SYSTEM));
        lending = new MockLendingV2();
        reactive = new RetiveReactiveV2{value: 1 ether}(84532, address(lending), user);
        callback = new RetiveCallbackV2{value: 0.01 ether}(
            IPayable(payable(PROXY)), address(reactive), lending, user
        );
        vault = callback.collateralReserve();
        lending.setCollateralVault(address(vault));
        reactive.setCallback(address(callback));
        vm.startPrank(user);
        lending.deposit{value: 0.001 ether}();
        lending.borrow(1e18);
        lending.token().approve(address(callback), 0.5e18);
        callback.fundReserve(0.5e18);
        vault.fund{value: 0.0005 ether}();
        vm.stopPrank();
    }

    function enable(RetiveCallbackV2.Action action) internal {
        vm.prank(user);
        callback.setAction(action);
        vm.roll(block.number + 1);
    }

    function deliver(uint256 id, uint256 originBlock) internal {
        vm.prank(PROXY);
        callback.protect(address(reactive), bytes32(id), originBlock);
    }

    function drop(uint256 price) internal {
        lending.simulatePriceDrop(user, price);
    }

    function logFor(uint256 health) internal view returns (IReactive.LogRecord memory log) {
        log.chainId = 84532;
        log.contractAddress = address(lending);
        log.topic0 = reactive.HEALTH_TOPIC();
        log.topic1 = uint256(uint160(user));
        log.opCode = 2;
        log.data = abi.encode(health);
        log.blockNumber = block.number;
        log.blockHash = 456;
        log.txHash = 123;
        log.logIndex = 1;
    }

    function react(IReactive.LogRecord memory log) internal {
        vm.prank(SYSTEM);
        reactive.react(log);
    }
}

contract RetiveV2Test is RetiveV2Fixture {
    function testTopUpSingleStepLocalTransportAndPayload() public {
        enable(RetiveCallbackV2.Action.TopUp);
        drop(1500e18);
        IReactive.LogRecord memory log = logFor(lending.healthFactor(user));
        react(log);
        bytes32 id =
            keccak256(abi.encode(log.chainId, log.contractAddress, log.blockHash, log.txHash, log.logIndex));
        assertEq(service.payload(), abi.encodeCall(callback.protect, (address(0), id, block.number)));
        assertEq(service.recipient(), address(callback));
        assertEq(service.destinationChain(), 84532);
        assertEq(service.gasLimit(), 500_000);
        deliver(uint256(id), block.number);
        (uint256 collateral, uint256 debt) = lending.positions(user);
        assertEq(collateral, 0.00125 ether);
        assertEq(debt, 1e18);
        assertEq(lending.healthFactor(user), 1.5e18);
        assertEq(vault.reserve(), 0.00025 ether);
        assertEq(address(vault).balance, vault.reserve());
        assertEq(callback.reserve(), 0.5e18);
        assertEq(lending.token().balanceOf(address(callback)), 0.5e18);
        (collateral,) = lending.positions(address(vault));
        assertEq(collateral, 0);
        (collateral,) = lending.positions(address(callback));
        assertEq(collateral, 0);
    }

    function testV2RepaymentRegressionLeavesCollateralReserveUntouched() public {
        enable(RetiveCallbackV2.Action.Repay);
        drop(1500e18);
        deliver(1, block.number);
        (uint256 collateral, uint256 debt) = lending.positions(user);
        assertEq(collateral, 0.001 ether);
        assertEq(debt, 0.75e18);
        assertEq(callback.reserve(), 0.25e18);
        assertEq(vault.reserve(), 0.0005 ether);
        assertEq(lending.healthFactor(user), 1.6e18);
    }

    function testDefaultOffCannotSpendOrFallback() public {
        drop(1500e18);
        vm.roll(block.number + 1);
        deliver(1, block.number);
        assertEq(uint256(callback.action()), 0);
        assertEq(vault.reserve(), 0.0005 ether);
        assertEq(callback.reserve(), 0.5e18);
    }

    function testOldAndSameBlockRequestsSkippedAfterModeChanges() public {
        enable(RetiveCallbackV2.Action.Repay);
        drop(1500e18);
        uint256 oldBlock = block.number;
        vm.roll(block.number + 1);
        vm.prank(user);
        callback.setAction(RetiveCallbackV2.Action.TopUp);
        uint256 changedBlock = block.number;
        vm.roll(block.number + 1);
        deliver(1, oldBlock);
        deliver(2, changedBlock);
        assertEq(vault.reserve(), 0.0005 ether);
        assertEq(callback.reserve(), 0.5e18);
        deliver(3, block.number);
        assertEq(vault.reserve(), 0.00025 ether);
    }

    function testOffOnInvalidatesQueuedRequests() public {
        enable(RetiveCallbackV2.Action.TopUp);
        drop(1500e18);
        uint256 oldBlock = block.number;
        enable(RetiveCallbackV2.Action.Off);
        enable(RetiveCallbackV2.Action.TopUp);
        deliver(1, oldBlock);
        assertEq(vault.reserve(), 0.0005 ether);
        deliver(2, block.number);
        assertEq(vault.reserve(), 0.00025 ether);
    }

    function testDuplicateAndRecoveredCallbacksDoNotSpendAgain() public {
        enable(RetiveCallbackV2.Action.TopUp);
        drop(1500e18);
        deliver(1, block.number);
        deliver(1, block.number);
        assertEq(vault.reserve(), 0.00025 ether);
        vm.prank(user);
        lending.deposit{value: 0.001 ether}();
        deliver(2, block.number);
        assertEq(vault.reserve(), 0.00025 ether);
        assertFalse(callback.recoveryActive());
    }

    function testSevereDropCascadesUntilReserveEmptyWithoutRepayFallback() public {
        enable(RetiveCallbackV2.Action.TopUp);
        drop(500e18);
        deliver(1, block.number);
        deliver(1, block.number);
        assertEq(vault.reserve(), 0.00025 ether);
        deliver(2, block.number);
        deliver(3, block.number);
        (uint256 collateral, uint256 debt) = lending.positions(user);
        assertEq(collateral, 0.0015 ether);
        assertEq(debt, 1e18);
        assertEq(callback.reserve(), 0.5e18);
        assertEq(vault.reserve(), 0);
        assertLt(lending.healthFactor(user), 1.3e18);
    }

    function testTinyReserveSpentOnceAndRefillDoesNotReplay() public {
        vm.prank(user);
        vault.withdraw(0.0005 ether - 1);
        enable(RetiveCallbackV2.Action.TopUp);
        drop(1500e18);
        deliver(1, block.number);
        assertEq(vault.reserve(), 0);
        vm.prank(user);
        vault.fund{value: 100}();
        deliver(1, block.number);
        assertEq(vault.reserve(), 100);
    }

    function testAboveThresholdAndRecoveredPositionSkip() public {
        enable(RetiveCallbackV2.Action.TopUp);
        drop(1626e18);
        deliver(1, block.number);
        assertEq(vault.reserve(), 0.0005 ether);
        drop(1500e18);
        vm.prank(user);
        lending.deposit{value: 0.001 ether}();
        deliver(2, block.number);
        assertEq(vault.reserve(), 0.0005 ether);
    }

    function testPayAndActualNonzeroDebtCannotSpendVault() public {
        vm.expectRevert();
        callback.pay(1);
        vm.prank(PROXY);
        callback.pay(0.009 ether);
        vm.mockCall(
            PROXY, abi.encodeWithSignature("debt(address)", address(callback)), abi.encode(0.001 ether)
        );
        callback.coverDebt();
        assertEq(address(callback).balance, 0);
        assertEq(vault.reserve(), 0.0005 ether);
        assertEq(address(vault).balance, 0.0005 ether);
        vm.expectRevert();
        callback.coverDebt();
        vm.prank(PROXY);
        vm.expectRevert();
        callback.pay(1);
        assertEq(address(vault).balance, 0.0005 ether);
    }

    function testGasFundingAndForcedETHNeverBecomeTrackedCollateral() public {
        (bool ok,) = address(callback).call{value: 0.001 ether}("");
        assertTrue(ok);
        assertEq(vault.reserve(), 0.0005 ether);
        vm.deal(address(vault), 1 ether); // Models forced ETH, not a funding call.
        vm.prank(user);
        vault.withdraw(0.0005 ether);
        assertEq(vault.reserve(), 0);
        assertEq(address(vault).balance, 1 ether - 0.0005 ether);
        vm.prank(user);
        vm.expectRevert();
        vault.withdraw(1);
    }

    function testVaultAndActionAccessControl() public {
        vm.expectRevert();
        vault.fund{value: 1}();
        vm.expectRevert();
        vault.withdraw(1);
        vm.expectRevert();
        vault.topUp(1);
        vm.expectRevert();
        callback.setAction(RetiveCallbackV2.Action.TopUp);
        vm.expectRevert();
        callback.fundReserve(1);
        vm.expectRevert();
        callback.withdrawReserve(1);
        vm.startPrank(user);
        vm.expectRevert();
        vault.fund();
        vm.expectRevert();
        vault.withdraw(0);
        vm.expectRevert();
        vault.withdraw(1 ether);
        vm.stopPrank();
    }

    function testCallbackAndReactiveAuthentication() public {
        enable(RetiveCallbackV2.Action.TopUp);
        drop(1500e18);
        vm.expectRevert();
        callback.protect(address(reactive), bytes32(uint256(1)), block.number);
        vm.prank(PROXY);
        vm.expectRevert();
        callback.protect(user, bytes32(uint256(1)), block.number);
        IReactive.LogRecord memory log = logFor(1.2e18);
        vm.expectRevert();
        reactive.react(log);
    }

    function testNarrowSubscriptionDedupAndV1Isolation() public {
        assertEq(service.subscribedContract(), address(lending));
        assertEq(service.subscribedChain(), 84532);
        assertEq(service.subscribedUser(), uint256(uint160(user)));
        IReactive.LogRecord memory log = logFor(1.2e18);
        log.contractAddress = address(0x1234);
        react(log);
        log.contractAddress = address(lending);
        log.chainId = 1;
        react(log);
        log.chainId = 84532;
        log.topic1 = 0;
        react(log);
        log.topic1 = uint256(uint160(user));
        log.topic0 = 0;
        react(log);
        log.topic0 = reactive.HEALTH_TOPIC();
        log.opCode = 1;
        react(log);
        log.opCode = 2;
        log.data = hex"01";
        react(log);
        assertEq(service.requests(), 0);
        log.data = abi.encode(1.3e18);
        react(log);
        react(log);
        assertEq(service.requests(), 1);
        log.txHash = 124;
        log.data = abi.encode(1.95e18);
        react(log);
        assertEq(service.requests(), 2);
        log.txHash = 125;
        log.data = abi.encode(type(uint256).max);
        react(log);
        assertEq(service.requests(), 3);
    }

    function testBeneficiaryDepositRejectsUntrustedDustAndInvalidValues() public {
        vm.expectRevert("Only collateral vault");
        lending.depositFor{value: 1}(user);
        vm.prank(address(vault));
        vm.expectRevert("Invalid beneficiary");
        lending.depositFor{value: 1}(address(0));
        vm.prank(address(vault));
        vm.expectRevert("Zero deposit");
        lending.depositFor(user);
        (uint256 collateral,) = lending.positions(user);
        assertEq(collateral, 0.001 ether);
    }

    function testVaultWiringOwnerOnlyAndOneTime() public {
        MockLendingV2 fresh = new MockLendingV2();
        vm.prank(user);
        vm.expectRevert("Only owner");
        fresh.setCollateralVault(address(vault));
        vm.expectRevert("Invalid vault");
        fresh.setCollateralVault(address(0));
        fresh.setCollateralVault(address(vault));
        vm.expectRevert("Invalid vault");
        fresh.setCollateralVault(address(callback));
    }

    function testDepositFailureRollsBackReserveAndProcessedId() public {
        enable(RetiveCallbackV2.Action.TopUp);
        drop(1500e18);
        vm.mockCallRevert(address(lending), abi.encodeCall(lending.depositFor, (user)), "blocked");
        vm.prank(PROXY);
        vm.expectRevert();
        callback.protect(address(reactive), bytes32(uint256(1)), block.number);
        assertFalse(callback.processed(bytes32(uint256(1))));
        assertEq(vault.reserve(), 0.0005 ether);
        assertEq(address(vault).balance, 0.0005 ether);
    }

    function testWithdrawalReentrancyAndFailureRollback() public {
        WithdrawalReceiver receiver = new WithdrawalReceiver();
        CollateralReserve ownVault = new CollateralReserve(lending, address(receiver));
        receiver.configure(ownVault, true);
        receiver.fund{value: 0.001 ether}();
        vm.expectRevert();
        receiver.withdraw(0.0005 ether);
        assertEq(ownVault.reserve(), 0.001 ether);
        receiver.configure(ownVault, false);
        receiver.withdraw(0.0005 ether);
        assertFalse(receiver.reentered());
        assertEq(ownVault.reserve(), 0.0005 ether);
    }

    function testV2RepaySmallDebtStopsAtTarget() public {
        vm.startPrank(user);
        callback.withdrawReserve(0.4e18);
        lending.token().approve(address(lending), 0.9e18);
        lending.repay(user, 0.9e18);
        vm.stopPrank();
        lending.deposit{value: 0.001 ether}();
        lending.borrow(0.2e18);
        require(lending.token().transfer(user, 0.2e18));
        vm.startPrank(user);
        lending.token().approve(address(callback), 0.2e18);
        callback.fundReserve(0.2e18);
        vm.stopPrank();
        enable(RetiveCallbackV2.Action.Repay);
        drop(100e18);
        deliver(1, block.number);
        (, uint256 debt) = lending.positions(user);
        assertEq(debt, 0.04e18);
        assertEq(lending.healthFactor(user), 2e18);
        assertEq(callback.reserve(), 0.24e18);
        assertEq(vault.reserve(), 0.0005 ether);
    }

    function testV2RepaymentFailureRollsBack() public {
        enable(RetiveCallbackV2.Action.Repay);
        drop(1500e18);
        vm.mockCallRevert(
            address(lending), abi.encodeWithSignature("repay(address,uint256)", user, 0.25e18), "blocked"
        );
        vm.prank(PROXY);
        vm.expectRevert();
        callback.protect(address(reactive), bytes32(uint256(1)), block.number);
        assertFalse(callback.processed(bytes32(uint256(1))));
        assertEq(callback.reserve(), 0.5e18);
    }

    function testFuzzV2RepaySmallReserve(uint96 rawReserve) public {
        uint256 remaining = bound(rawReserve, 0, 0.5e18);
        if (remaining < 0.5e18) {
            vm.prank(user);
            callback.withdrawReserve(0.5e18 - remaining);
        }
        enable(RetiveCallbackV2.Action.Repay);
        drop(1500e18);
        deliver(1, block.number);
        uint256 spent = remaining < 0.25e18 ? remaining : 0.25e18;
        (, uint256 debt) = lending.positions(user);
        assertEq(debt, 1e18 - spent);
        assertEq(callback.reserve(), remaining - spent);
        assertEq(lending.token().balanceOf(address(callback)), callback.reserve());
        assertEq(vault.reserve(), 0.0005 ether);
    }

    function testActualHealthEventsCascadeAndStopWhenReserveEmpty() public {
        enable(RetiveCallbackV2.Action.TopUp);
        vm.recordLogs();
        drop(500e18);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        for (uint256 sequence = 1; sequence <= 3; sequence++) {
            bool found;
            for (uint256 i; i < logs.length; i++) {
                if (
                    logs[i].emitter != address(lending)
                        || uint256(logs[i].topics[0]) != reactive.HEALTH_TOPIC()
                ) continue;
                IReactive.LogRecord memory log = logFor(abi.decode(logs[i].data, (uint256)));
                log.txHash = sequence;
                log.logIndex = i;
                react(log);
                bytes32 id = keccak256(
                    abi.encode(log.chainId, log.contractAddress, log.blockHash, log.txHash, log.logIndex)
                );
                vm.recordLogs();
                uint256 gasBefore = gasleft();
                deliver(uint256(id), log.blockNumber);
                assertLt(gasBefore - gasleft(), 300_000, "Leave callback gas margin for live proxy");
                logs = vm.getRecordedLogs();
                found = true;
                break;
            }
            assertTrue(found, "Prior action must emit a real health event");
        }
        assertEq(service.requests(), 3);
        assertEq(vault.reserve(), 0);
        for (uint256 i; i < logs.length; i++) {
            assertTrue(logs[i].emitter != address(lending));
        }
    }

    function testTopUpZeroReserveBoundary() public {
        testFuzzTopUpConservationAndCap(type(uint96).max - 1, 0);
    }

    function testRepayFullReserveBoundary() public {
        testFuzzV2RepaySmallReserve(0.5e18);
    }

    function testFuzzTopUpConservationAndCap(uint96 rawPrice, uint96 rawReserve) public {
        uint256 price = bound(rawPrice, 1, 1624e18);
        uint256 remaining = bound(rawReserve, 0, 0.0005 ether);
        vm.prank(user);
        vault.withdraw(0.0005 ether);
        // A zero reserve needs no funding call; fund() rejects zero-value deposits.
        if (remaining > 0) {
            vm.prank(user);
            vault.fund{value: remaining}();
        }
        enable(RetiveCallbackV2.Action.TopUp);
        drop(price);
        deliver(1, block.number);
        uint256 spent = remaining < 0.00025 ether ? remaining : 0.00025 ether;
        (uint256 collateral, uint256 debt) = lending.positions(user);
        assertEq(collateral, 0.001 ether + spent);
        assertEq(debt, 1e18);
        assertEq(vault.reserve(), remaining - spent);
        assertEq(address(vault).balance, remaining - spent);
        assertEq(callback.reserve(), 0.5e18);
    }
}
