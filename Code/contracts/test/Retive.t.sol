// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Test, Vm} from "forge-std/Test.sol";
import {IReactive} from "@reactive/src/interfaces/IReactive.sol";
import {ISystemContract} from "@reactive/src/interfaces/ISystemContract.sol";
import {IPayable} from "@reactive/src/interfaces/IPayable.sol";
import {MockLendingProtocol} from "../src/MockLendingProtocol.sol";
import {MockUSD} from "../src/MockUSD.sol";
import {RetiveReactive} from "../src/RetiveReactive.sol";
import {RetiveCallback} from "../src/RetiveCallback.sol";

// Only a local transport double: this does NOT prove cross-chain delivery or fee accounting.
contract MockService {
    uint256 public requests;
    uint256 public subscribedChain;
    address public subscribedContract;
    uint256 public subscribedTopic;
    uint256 public subscribedUser;
    uint256 public destinationChain;
    address public recipient;
    uint64 public gasLimit;
    bytes public payload;

    function subscribe(uint256 chain, address target, uint256 topic, uint256 user, uint256, uint256)
        external
    {
        subscribedChain = chain;
        subscribedContract = target;
        subscribedTopic = topic;
        subscribedUser = user;
    }

    function requestCallbackV_1_0(ISystemContract.CallbackConfiguration_V_1_0 memory config) external {
        requests++;
        destinationChain = config.chainId;
        recipient = config.recipient;
        gasLimit = config.gasLimit;
        payload = config.payload;
    }

    function debt(address) external pure returns (uint256) {
        return 0;
    }

    receive() external payable {}
}

contract RetiveTest is Test {
    address constant SYSTEM = 0x8888888888888888888888888888888888888888;
    address constant PROXY = 0x476F44b11F5C942c58f4c8E3d0300E5710743585;
    uint256 constant BASE = 84532;
    uint256 constant THRESHOLD = 1.3e18;
    uint256 constant REPAY = 0.25e18;
    address user = address(0xA11CE);
    address stranger = address(0xBAD);
    MockService service;
    MockLendingProtocol lending;
    MockUSD token;
    RetiveReactive reactive;
    RetiveCallback callback;

    function setUp() public {
        vm.chainId(BASE);
        vm.deal(user, 1 ether);
        vm.deal(address(this), 10 ether);
        MockService template = new MockService();
        vm.etch(SYSTEM, address(template).code);
        vm.etch(PROXY, address(template).code);
        service = MockService(payable(SYSTEM));
        lending = new MockLendingProtocol();
        token = lending.token();
        reactive = new RetiveReactive{value: 1 ether}(BASE, address(lending), user, THRESHOLD);
        callback = new RetiveCallback{value: 0.01 ether}(
            IPayable(payable(PROXY)), address(reactive), lending, user, THRESHOLD, REPAY
        );
        reactive.setCallback(address(callback));
        vm.startPrank(user);
        lending.deposit{value: 0.001 ether}();
        lending.borrow(1e18);
        token.approve(address(callback), 0.5e18);
        callback.fundReserve(0.5e18);
        vm.stopPrank();
    }

    function testEvmSupportsLiveSystemProxyPush0() public {
        // Lasna's live system proxy uses PUSH0 (Shanghai), which Paris cannot execute.
        address probe = address(0x1234);
        vm.etch(probe, hex"5f5ff3"); // PUSH0 PUSH0 RETURN
        (bool success,) = probe.call("");
        assertTrue(success, "EVM target must support the live proxy's PUSH0 opcode");
    }

    function testSubscriptionIsNarrow() public view {
        assertEq(service.subscribedChain(), BASE);
        assertEq(service.subscribedContract(), address(lending));
        assertEq(service.subscribedTopic(), uint256(keccak256("HealthFactorUpdated(address,uint256)")));
        assertEq(service.subscribedUser(), uint256(uint160(user)));
    }

    function testFullLocalLoopMovesTokensAndReducesDebt() public {
        assertEq(lending.healthFactor(user), 1.6e18);
        IReactive.LogRecord memory log = priceDrop();
        assertEq(lending.healthFactor(user), 1.2e18);
        uint256 protocolBalance = token.balanceOf(address(lending));
        react(log);
        assertEq(service.requests(), 1);
        assertEq(service.destinationChain(), BASE);
        assertEq(service.recipient(), address(callback));
        assertEq(service.gasLimit(), 500_000);
        bytes memory payload = service.payload();
        bytes4 selector;
        address placeholder;
        bytes32 id;
        assembly {
            selector := mload(add(payload, 32))
            placeholder := mload(add(payload, 36))
            id := mload(add(payload, 68))
        }
        assertEq(selector, RetiveCallback.protect.selector);
        assertEq(placeholder, address(0));
        deliver(id);
        (, uint256 debt) = lending.positions(user);
        assertEq(debt, 0.75e18);
        assertEq(lending.healthFactor(user), 1.6e18);
        assertEq(callback.reserve(), 0.25e18);
        assertEq(token.balanceOf(address(lending)), protocolBalance + REPAY);
        assertEq(token.balanceOf(address(callback)), 0.25e18);
    }

    function testDuplicateOriginLogRequestsOnce() public {
        IReactive.LogRecord memory log = priceDrop();
        react(log);
        react(log);
        assertEq(service.requests(), 1);
    }

    function testDuplicateCallbackCannotSpendAgainEvenIfStillUnhealthy() public {
        lending.simulatePriceDrop(user, 1000e18);
        deliver(bytes32(uint256(1)));
        assertLt(lending.healthFactor(user), THRESHOLD);
        deliver(bytes32(uint256(1)));
        assertEq(callback.reserve(), 0.25e18);
    }

    function testStaleCallbackRechecksCurrentHealth() public {
        priceDrop();
        vm.prank(user);
        lending.deposit{value: 0.001 ether}();
        deliver(bytes32(uint256(1)));
        assertEq(callback.reserve(), 0.5e18);
    }

    function testDifferentQueuedCallbackSkipsRecoveredPosition() public {
        priceDrop();
        deliver(bytes32(uint256(1)));
        deliver(bytes32(uint256(2)));
        assertEq(callback.reserve(), 0.25e18);
    }

    function testEmptyReserveSkipsWithoutRevert() public {
        vm.prank(user);
        callback.withdrawReserve(0.5e18);
        priceDrop();
        deliver(bytes32(uint256(1)));
        (, uint256 debt) = lending.positions(user);
        assertEq(debt, 1e18);
        assertEq(callback.reserve(), 0);
    }

    function testSmallReserveRepaysOnlyAvailableTokens() public {
        vm.prank(user);
        callback.withdrawReserve(0.4e18);
        priceDrop();
        deliver(bytes32(uint256(1)));
        (, uint256 debt) = lending.positions(user);
        assertEq(debt, 0.9e18);
        assertEq(callback.reserve(), 0);
    }

    function testRepaymentCappedAtDebt() public {
        vm.startPrank(user);
        token.approve(address(lending), 0.9e18);
        lending.repay(user, 0.5e18);
        callback.withdrawReserve(0.4e18);
        lending.repay(user, 0.4e18);
        vm.stopPrank();
        // Give the reserve more than both the debt and fixed repayment amount,
        // so this exercises the debt cap rather than the reserve cap.
        lending.deposit{value: 0.001 ether}();
        lending.borrow(0.2e18);
        token.transfer(user, 0.2e18);
        vm.startPrank(user);
        token.approve(address(callback), 0.2e18);
        callback.fundReserve(0.2e18);
        vm.stopPrank();
        lending.simulatePriceDrop(user, 100e18);
        deliver(bytes32(uint256(1)));
        (, uint256 debt) = lending.positions(user);
        assertEq(debt, 0);
        assertEq(callback.reserve(), 0.2e18);
        assertEq(lending.healthFactor(user), type(uint256).max);
    }

    function testCallbackRequiresBothProxyAndReactiveSender() public {
        priceDrop();
        vm.expectRevert();
        callback.protect(address(reactive), bytes32(uint256(1)));
        vm.prank(PROXY);
        vm.expectRevert();
        callback.protect(stranger, bytes32(uint256(1)));
        assertEq(callback.reserve(), 0.5e18);
    }

    function testReactRequiresSystem() public {
        IReactive.LogRecord memory log = priceDrop();
        vm.expectRevert();
        reactive.react(log);
    }

    function testFiltersWrongChainContractTopicUserAndMalformedData() public {
        IReactive.LogRecord memory log = priceDrop();
        log.chainId = 1;
        react(log);
        log.chainId = BASE;
        log.contractAddress = stranger;
        react(log);
        log.contractAddress = address(lending);
        log.topic0 = 0;
        react(log);
        log.topic0 = uint256(keccak256("HealthFactorUpdated(address,uint256)"));
        log.topic1 = uint256(uint160(stranger));
        react(log);
        log.topic1 = uint256(uint160(user));
        log.opCode = 1;
        react(log);
        log.opCode = 2;
        log.data = hex"01";
        react(log);
        assertEq(service.requests(), 0);
    }

    function testHealthyAndExactThresholdDoNotRequest() public {
        IReactive.LogRecord memory log = priceDrop();
        log.data = abi.encode(THRESHOLD);
        react(log);
        log.data = abi.encode(2e18);
        react(log);
        assertEq(service.requests(), 0);
    }

    function testCallbackAtExactThresholdDoesNotRepay() public {
        lending.simulatePriceDrop(user, 1625e18);
        assertEq(lending.healthFactor(user), THRESHOLD);
        deliver(bytes32(uint256(1)));
        assertEq(callback.reserve(), 0.5e18);
    }

    function testCallbackConfigurationIsOwnerOnlyAndOneTime() public {
        RetiveReactive fresh = new RetiveReactive(BASE, address(lending), user, THRESHOLD);
        vm.prank(stranger);
        vm.expectRevert();
        fresh.setCallback(address(callback));
        vm.expectRevert();
        fresh.setCallback(address(0));
        fresh.setCallback(address(callback));
        vm.expectRevert();
        fresh.setCallback(stranger);
    }

    function testUnconfiguredReactiveDoesNotRequest() public {
        RetiveReactive fresh = new RetiveReactive(BASE, address(lending), user, THRESHOLD);
        IReactive.LogRecord memory log = priceDrop();
        vm.prank(SYSTEM);
        fresh.react(log);
        assertEq(service.requests(), 0);
    }

    function testReserveAndPriceControlsRejectStrangers() public {
        vm.startPrank(stranger);
        vm.expectRevert();
        callback.withdrawReserve(1);
        vm.expectRevert();
        callback.fundReserve(1);
        vm.expectRevert();
        lending.simulatePriceDrop(user, 1000e18);
        vm.stopPrank();
    }

    function testCannotOverborrowOrWithdrawUnsafeCollateral() public {
        vm.startPrank(user);
        vm.expectRevert();
        lending.borrow(1e18);
        vm.expectRevert();
        lending.withdraw(0.0009 ether);
        lending.withdraw(0.0001 ether);
        vm.stopPrank();
        assertGe(lending.healthFactor(user), 1e18);
    }

    function testPaymentOnlyServiceProviderAndSeparateFromTokenReserve() public {
        vm.expectRevert();
        callback.pay(0.001 ether);
        vm.prank(PROXY);
        callback.pay(0.001 ether);
        assertEq(address(callback).balance, 0.009 ether);
        assertEq(callback.reserve(), 0.5e18);
        vm.expectRevert();
        reactive.pay(0.1 ether);
        vm.prank(SYSTEM);
        reactive.pay(0.1 ether);
        assertEq(address(reactive).balance, 0.9 ether);
    }

    function testFuzzRepayNeverExceedsDebtOrReserve(uint96 rawPrice, uint96 rawReserve) public {
        uint256 price = bound(rawPrice, 1, 1624e18);
        uint256 remaining = bound(rawReserve, 0, 0.5e18);
        vm.prank(user);
        callback.withdrawReserve(0.5e18 - remaining);
        lending.simulatePriceDrop(user, price);
        deliver(bytes32(uint256(1)));
        (, uint256 debt) = lending.positions(user);
        uint256 spent = remaining < REPAY ? remaining : REPAY;
        assertEq(debt, 1e18 - spent);
        assertEq(callback.reserve(), remaining - spent);
        assertEq(token.balanceOf(address(callback)), callback.reserve());
    }

    function priceDrop() internal returns (IReactive.LogRecord memory log) {
        vm.recordLogs();
        lending.simulatePriceDrop(user, 1500e18);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        Vm.Log memory source = logs[logs.length - 1];
        log.chainId = BASE;
        log.contractAddress = source.emitter;
        log.topic0 = uint256(source.topics[0]);
        log.topic1 = uint256(source.topics[1]);
        log.opCode = source.topics.length;
        log.data = source.data;
        log.txHash = 123;
        log.blockHash = 456;
        log.logIndex = logs.length - 1;
    }

    function react(IReactive.LogRecord memory log) internal {
        vm.prank(SYSTEM);
        reactive.react(log);
    }

    function deliver(bytes32 id) internal {
        vm.prank(PROXY);
        callback.protect(address(reactive), id);
    }
}
