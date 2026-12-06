// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Test, Vm} from "forge-std/Test.sol";
import {IReactive} from "@reactive/src/interfaces/IReactive.sol";
import {V3Market, IERC20V3, IAavePoolV3, V3Math} from "../src/v3/AaveV3.sol";
import {RetivePolicyV3} from "../src/v3/RetivePolicyV3.sol";
import {RetiveCallbackV3} from "../src/v3/RetiveCallbackV3.sol";
import {RetiveReactiveV3} from "../src/v3/RetiveReactiveV3.sol";
import {RetiveReserveV3} from "../src/v3/RetiveReserveV3.sol";
import {MockService} from "./Retive.t.sol";
import {V3MockToken, V3MockPool, V3MockData, V3MockOracle, V3SmartPosition} from "./V3Mocks.sol";

contract V3NeededHarness is RetiveCallbackV3 {
    constructor(RetivePolicyV3 registry) RetiveCallbackV3(registry, address(0x1234)) {}

    function quote(
        RetivePolicyV3.Policy memory p,
        uint256 collateral,
        uint256 debt,
        uint256 lt,
        uint256 limit
    ) external view returns (uint256) {
        return _needed(p, collateral, debt, lt, limit);
    }
}

contract RetiveV3Test is Test {
    address internal user = address(0xA11CE);
    address internal feed = address(0xFEED);
    RetivePolicyV3 internal registry;
    RetiveCallbackV3 internal callback;
    RetiveReactiveV3 internal reactive;
    MockService internal service;
    V3MockPool internal pool;
    RetiveReserveV3 internal weth;
    RetiveReserveV3 internal usdc;
    bytes32 internal key;

    function setUp() public {
        vm.chainId(V3Market.BASE);
        vm.roll(100);
        vm.deal(address(this), 10 ether);
        MockService transport = new MockService();
        vm.etch(V3Market.SYSTEM, address(transport).code);
        vm.etch(V3Market.PROXY, address(transport).code);
        service = MockService(payable(V3Market.SYSTEM));
        V3MockToken token = new V3MockToken();
        vm.etch(V3Market.WETH, address(token).code);
        vm.etch(V3Market.USDC, address(token).code);
        vm.etch(0xFB3e85601b7fEb3691bbb8779Ef0E1069E347204, address(token).code);
        vm.etch(V3Market.POOL, address(new V3MockPool()).code);
        vm.etch(V3Market.DATA, address(new V3MockData()).code);
        vm.etch(V3Market.ORACLE, address(new V3MockOracle()).code);
        pool = V3MockPool(V3Market.POOL);
        pool.setAccount(user, 2000e8, 1400e8, 0, true);
        registry = new RetivePolicyV3(address(this));
        vm.chainId(V3Market.LASNA);
        reactive = new RetiveReactiveV3{value: 1 ether}(address(this), address(registry), feed);
        vm.chainId(V3Market.BASE);
        callback = new RetiveCallbackV3{value: 0.01 ether}(registry, address(reactive));
        registry.setCallback(address(callback));
        registry.setPoolAllowed(V3Market.POOL, true);
        registry.setPositionApproved(user, true);
        reactive.setCallback(address(callback));
        weth = callback.reserveWeth();
        usdc = callback.reserveUsdc();
        fund(user, weth, 2e18);
        fund(user, usdc, 2000e6);
        key = register(user, 1, 1.3e18, 2e18, 1000e6);
        vm.roll(101);
    }

    function fund(address position, RetiveReserveV3 vault, uint256 amount) internal {
        V3MockToken(vault.token()).mint(position, amount);
        vm.startPrank(position);
        IERC20V3(vault.token()).approve(address(vault), amount);
        vault.fund(amount);
        vm.stopPrank();
    }

    function register(address position, uint8 action, uint256 threshold, uint256 target, uint256 cap)
        internal
        returns (bytes32)
    {
        vm.prank(position);
        return registry.register(V3Market.POOL, action, threshold, target, cap);
    }

    function deliver(bytes32 policyKey, uint256 id) internal {
        vm.prank(V3Market.PROXY);
        callback.protect(address(reactive), bytes32(id), policyKey, block.number, 123);
    }

    function assertSkip(bytes32 policyKey, uint256 id, RetiveCallbackV3.SkipReason reason) internal {
        vm.recordLogs();
        deliver(policyKey, id);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertEq(logs[0].topics[0], keccak256("ProtectionSkipped(bytes32,bytes32,uint8,uint256,uint256)"));
        (uint8 actual,, uint256 updatedAt) = abi.decode(logs[0].data, (uint8, uint256, uint256));
        assertEq(actual, uint8(reason));
        assertEq(updatedAt, 123);
    }

    function testRepayNeededNativeUnitsExactApprovalAndReset() public {
        deliver(key, 1);
        assertEq(registry.getPolicy(key).spent, 550e6);
        assertEq(usdc.reserveBalance(user), 1450e6);
        assertEq(weth.reserveBalance(user), 2e18);
        assertEq(pool.exactAllowance(), 550e6);
        assertEq(pool.lastRate(), 2);
        assertEq(pool.lastBeneficiary(), user);
        assertEq(IERC20V3(V3Market.USDC).allowance(address(usdc), V3Market.POOL), 0);
        (,,,,, uint256 hf) = pool.getUserAccountData(user);
        assertEq(hf, 2e18);
        assertSkip(key, 2, RetiveCallbackV3.SkipReason.Healthy);
    }

    function testTopUpNeededRoundsUpWethOnly() public {
        bytes32 top = register(user, 2, 1.3e18, 2e18, 1e18);
        vm.roll(102);
        deliver(top, 1);
        uint256 expected = V3Math.up(V3Math.up(1100e8, 10000, 8500), 1e18, 2000e8);
        assertEq(registry.getPolicy(top).spent, expected);
        assertEq(weth.reserveBalance(user), 2e18 - expected);
        assertEq(usdc.reserveBalance(user), 2000e6);
        assertEq(IERC20V3(V3Market.WETH).allowance(address(weth), V3Market.POOL), 0);
        (, uint256 debt,,,, uint256 hf) = pool.getUserAccountData(user);
        assertEq(debt, 1400e8);
        assertGe(hf, 2e18);
    }

    function testCapIsLifetimeBudgetNotPerCallbackAndCannotReset() public {
        key = register(user, 1, 1.3e18, 2e18, 10e6);
        vm.roll(102);
        deliver(key, 1);
        assertEq(registry.getPolicy(key).spent, 10e6);
        assertSkip(key, 2, RetiveCallbackV3.SkipReason.CapExhausted);
        vm.prank(user);
        registry.clear(key);
        assertEq(registry.getPolicy(key).spent, 10e6);
        vm.prank(user);
        vm.expectRevert("Invalid cap");
        registry.register(V3Market.POOL, 1, 1.3e18, 2e18, 9e6);
        register(user, 1, 1.3e18, 2e18, 10e6);
        vm.roll(103);
        assertSkip(key, 3, RetiveCallbackV3.SkipReason.CapExhausted);
        assertEq(registry.getPolicy(key).spent, 10e6);
    }

    function testCapIncreaseOnlyAddsUnspentBudget() public {
        key = register(user, 1, 1.3e18, 2e18, 10e6);
        vm.roll(102);
        deliver(key, 1);
        register(user, 1, 1.3e18, 2e18, 30e6);
        vm.roll(103);
        deliver(key, 2);
        assertEq(registry.getPolicy(key).spent, 30e6);
    }

    function testWithdrawOnlyUnspentAndOnlyOwner() public {
        deliver(key, 1);
        vm.prank(user);
        vm.expectRevert("Invalid withdrawal");
        usdc.withdraw(2000e6);
        vm.expectRevert("Invalid withdrawal");
        usdc.withdraw(1);
        vm.prank(user);
        usdc.withdraw(1450e6);
        assertEq(usdc.reserveBalance(user), 0);
        assertEq(registry.getPolicy(key).spent, 550e6);
        assertEq(IERC20V3(V3Market.USDC).balanceOf(user), 1450e6);
    }

    function testZeroDebtIsNoPositionNotHealthy() public {
        pool.setAccount(user, 2000e8, 0, 0, true);
        assertSkip(key, 1, RetiveCallbackV3.SkipReason.NoPosition);
        vm.prank(user);
        vm.expectRevert("No supported position");
        registry.register(V3Market.POOL, 1, 1.3e18, 2e18, 100e6);
    }

    function testExactThresholdAndHealthyDoNotSpend() public {
        pool.setAccount(user, 2000e8, 1300e8, 0, true);
        // 1700/1300 is above 1.30.
        assertSkip(key, 1, RetiveCallbackV3.SkipReason.Healthy);
        pool.setAccount(user, 2600e8, 1700e8, 0, true); // exactly 1.30
        assertSkip(key, 2, RetiveCallbackV3.SkipReason.Healthy);
        assertEq(registry.getPolicy(key).spent, 0);
    }

    function testPerPolicyHigherThresholdProtectsWithoutConstantOverride() public {
        pool.setAccount(user, 2000e8, 1000e8, 0, true); // HF 1.70
        key = register(user, 1, 1.8e18, 2.1e18, 1000e6);
        vm.roll(102);
        deliver(key, 1);
        assertGt(registry.getPolicy(key).spent, 0);
        (,,,,, uint256 hf) = pool.getUserAccountData(user);
        assertGe(hf, 2.1e18);
    }

    function testInvalidHealthBoundsActionsAndUnwiredRegistration() public {
        vm.startPrank(user);
        vm.expectRevert("Invalid health bounds");
        registry.register(V3Market.POOL, 1, 1e18, 2e18, 1);
        vm.expectRevert("Invalid health bounds");
        registry.register(V3Market.POOL, 1, 1.3e18, 1.3e18, 1);
        vm.expectRevert("Invalid action");
        registry.register(V3Market.POOL, 0, 1.3e18, 2e18, 1);
        vm.stopPrank();
        RetivePolicyV3 unwired = new RetivePolicyV3(address(this));
        vm.expectRevert("Wire callback first");
        unwired.register(V3Market.POOL, 1, 1.3e18, 2e18, 1);
    }

    function testFakePoolAndRevokedAllowlistCannotDrain() public {
        vm.prank(user);
        vm.expectRevert("Pool not allowed");
        registry.register(address(0xBAD), 1, 1.3e18, 2e18, 100e6);
        vm.expectRevert("Unsupported pool");
        registry.setPoolAllowed(address(0xBAD), true);
        registry.setPoolAllowed(V3Market.POOL, false);
        assertSkip(key, 1, RetiveCallbackV3.SkipReason.PoolNotAllowed);
        assertEq(registry.getPolicy(key).spent, 0);
        assertEq(IERC20V3(V3Market.USDC).allowance(address(usdc), address(0xBAD)), 0);
        vm.prank(user);
        vm.expectRevert("Pool not allowed");
        registry.register(V3Market.POOL, 1, 1.3e18, 2e18, 1);
    }

    function testDebtInDifferentPoolDoesNotQualify() public {
        V3MockPool otherPool = new V3MockPool();
        address otherUser = address(123);
        otherPool.setAccount(otherUser, 2000e8, 1400e8, 0, true);
        registry.setPositionApproved(otherUser, true);
        vm.prank(otherUser);
        vm.expectRevert("No supported position");
        registry.register(V3Market.POOL, 1, 1.3e18, 2e18, 100e6);
    }

    function testClearedInFlightReadsHealthThenSkips() public {
        vm.prank(user);
        registry.clear(key);
        vm.expectCall(V3Market.POOL, abi.encodeCall(IAavePoolV3.getUserAccountData, (user)));
        assertSkip(key, 1, RetiveCallbackV3.SkipReason.Disabled);
        assertEq(registry.getPolicy(key).spent, 0);
    }

    function testStaleConfigurationAfterReregisterAndFutureOriginSkip() public {
        vm.prank(user);
        registry.clear(key);
        register(user, 1, 1.3e18, 2e18, 1000e6);
        assertSkip(key, 1, RetiveCallbackV3.SkipReason.StaleConfiguration);
        vm.roll(102);
        vm.prank(V3Market.PROXY);
        callback.protect(address(reactive), bytes32(uint256(2)), key, 101, 123);
        vm.prank(V3Market.PROXY);
        callback.protect(address(reactive), bytes32(uint256(3)), key, 103, 123);
        assertEq(registry.getPolicy(key).spent, 0);
    }

    function testAuthenticationAndDuplicatePerKey() public {
        vm.expectRevert();
        callback.protect(address(reactive), bytes32(uint256(1)), key, 101, 123);
        vm.prank(V3Market.PROXY);
        vm.expectRevert();
        callback.protect(address(0xBAD), bytes32(uint256(1)), key, 101, 123);
        deliver(key, 1);
        assertSkip(key, 1, RetiveCallbackV3.SkipReason.Duplicate);
        assertEq(registry.getPolicy(key).spent, 550e6);
    }

    function testEmptySelectedReserveNeverFallsBack() public {
        vm.prank(user);
        usdc.withdraw(2000e6);
        assertSkip(key, 1, RetiveCallbackV3.SkipReason.EmptyReserve);
        assertEq(weth.reserveBalance(user), 2e18);
        bytes32 top = register(user, 2, 1.3e18, 2e18, 1e18);
        vm.prank(user);
        weth.withdraw(2e18);
        fund(user, usdc, 2000e6);
        vm.roll(102);
        assertSkip(top, 2, RetiveCallbackV3.SkipReason.EmptyReserve);
        assertEq(usdc.reserveBalance(user), 2000e6);
    }

    function testActualRepayNotRequestedIsCharged() public {
        pool.setActionFailure(false, 10e6);
        deliver(key, 1);
        assertEq(registry.getPolicy(key).spent, 10e6);
        assertEq(usdc.reserveBalance(user), 1990e6);
        assertEq(IERC20V3(V3Market.USDC).allowance(address(usdc), V3Market.POOL), 0);
    }

    function testRevertingAaveCallRollsBackApprovalBudgetAndReplayMark() public {
        pool.setActionFailure(true, 0);
        vm.expectRevert("Aave action failed");
        deliver(key, 1);
        assertFalse(callback.processed(bytes32(uint256(1)), key));
        assertEq(registry.getPolicy(key).spent, 0);
        assertEq(usdc.reserveBalance(user), 2000e6);
        assertEq(IERC20V3(V3Market.USDC).allowance(address(usdc), V3Market.POOL), 0);
    }

    function testFalseApprovalFailsClosed() public {
        V3MockToken(V3Market.USDC).configure(6, true);
        vm.expectRevert("Token call failed");
        deliver(key, 1);
        assertEq(registry.getPolicy(key).spent, 0);
    }

    function testChangedEModeOrDisabledCollateralSkips() public {
        pool.setAccount(user, 2000e8, 1400e8, 1, true);
        assertSkip(key, 1, RetiveCallbackV3.SkipReason.UnsupportedPosition);
        vm.prank(user);
        vm.expectRevert("No supported position");
        registry.register(V3Market.POOL, 1, 1.3e18, 2e18, 100e6);
        pool.setAccount(user, 2000e8, 1400e8, 0, false);
        assertSkip(key, 2, RetiveCallbackV3.SkipReason.UnsupportedPosition);
    }

    function testSmartAccountIsBeneficiaryNotSigner() public {
        V3SmartPosition smart = new V3SmartPosition();
        pool.setAccount(address(smart), 2000e8, 1400e8, 0, true);
        registry.setPositionApproved(address(smart), true);
        V3MockToken(V3Market.USDC).mint(address(smart), 1000e6);
        smart.fund(usdc, 1000e6);
        bytes32 smartKey = smart.register(registry, 1, 1.3e18, 2e18, 1000e6);
        vm.roll(102);
        deliver(smartKey, 1);
        assertEq(pool.lastBeneficiary(), address(smart));
        assertEq(registry.getPolicy(smartKey).owner, address(smart));
        assertEq(registry.getPolicy(key).spent, 0);
    }

    function testOwnerOnlyAdministrationAndCustody() public {
        vm.startPrank(user);
        vm.expectRevert("Only owner");
        registry.setPoolAllowed(V3Market.POOL, false);
        vm.expectRevert("Only owner");
        registry.setCallback(address(callback));
        vm.expectRevert("Only callback");
        registry.recordSpend(key, 1);
        vm.expectRevert("Only callback");
        usdc.execute(user, 1);
        vm.expectRevert("Only owner");
        reactive.setCallback(address(callback));
        vm.stopPrank();
        vm.expectRevert("Only position owner");
        registry.clear(key);
        vm.expectRevert("Invalid callback");
        registry.setCallback(address(callback));
    }

    function testFeePaymentsCannotSpendProtectionTokens() public {
        vm.prank(V3Market.PROXY);
        callback.pay(0.001 ether);
        vm.prank(V3Market.SYSTEM);
        reactive.pay(0.1 ether);
        assertEq(weth.reserveBalance(user), 2e18);
        assertEq(usdc.reserveBalance(user), 2000e6);
        callback.coverDebt();
        reactive.coverDebt();
    }

    function testFuzzRepayThreeBounds(uint96 capInput, uint96 reserveInput) public {
        uint256 cap = bound(uint256(capInput), 1, 3000e6);
        uint256 available = bound(uint256(reserveInput), 1, 2000e6);
        register(user, 1, 1.3e18, 2e18, cap);
        if (available < 2000e6) {
            vm.prank(user);
            usdc.withdraw(2000e6 - available);
        }
        vm.roll(102);
        deliver(key, 1);
        uint256 expected = V3Math.min(550e6, V3Math.min(cap, available));
        assertEq(registry.getPolicy(key).spent, expected);
        assertEq(usdc.reserveBalance(user), available - expected);
        assertEq(weth.reserveBalance(user), 2e18);
    }

    function testFuzzTopUpThreeBounds(uint96 capInput, uint96 reserveInput) public {
        uint256 cap = bound(uint256(capInput), 1, 3e18);
        uint256 available = bound(uint256(reserveInput), 1, 2e18);
        bytes32 top = register(user, 2, 1.3e18, 2e18, cap);
        if (available < 2e18) {
            vm.prank(user);
            weth.withdraw(2e18 - available);
        }
        vm.roll(102);
        deliver(top, 1);
        uint256 needed = V3Math.up(V3Math.up(1100e8, 10000, 8500), 1e18, 2000e8);
        uint256 expected = V3Math.min(needed, V3Math.min(cap, available));
        assertEq(registry.getPolicy(top).spent, expected);
        assertEq(weth.reserveBalance(user), available - expected);
        assertEq(usdc.reserveBalance(user), 2000e6);
    }

    function statusLog(bytes32 policyKey, bool active, uint256 revision)
        internal
        view
        returns (IReactive.LogRecord memory log)
    {
        log.chainId = V3Market.BASE;
        log.contractAddress = address(registry);
        log.topic0 = reactive.POLICY_TOPIC();
        log.topic1 = uint256(policyKey);
        log.data = abi.encode(active, revision);
        log.opCode = 2;
    }

    function answerLog() internal view returns (IReactive.LogRecord memory log) {
        log.chainId = V3Market.BASE;
        log.contractAddress = feed;
        log.topic0 = reactive.ANSWER_TOPIC();
        log.topic1 = 2000e8;
        log.topic2 = 77;
        log.data = abi.encode(uint256(123)); // deliberately old; forwarded, never used as HF
        log.blockNumber = block.number;
        log.blockHash = 0xB10C;
        log.txHash = 0x1234;
        log.logIndex = 2;
        log.opCode = 2;
    }

    function react(IReactive.LogRecord memory log) internal {
        vm.prank(V3Market.SYSTEM);
        reactive.react(log);
    }

    function testTransportUsesOriginDedupeNoHealthPayloadAndStaleRound() public {
        assertEq(service.subscribedChain(), V3Market.BASE);
        assertEq(service.subscribedContract(), feed);
        assertEq(service.subscribedTopic(), reactive.ANSWER_TOPIC());
        react(statusLog(key, true, 1));
        IReactive.LogRecord memory log = answerLog();
        vm.chainId(V3Market.LASNA);
        react(log);
        bytes32 id = keccak256(abi.encode(uint256(84532), feed, log.blockHash, log.txHash, log.logIndex));
        assertEq(
            service.payload(), abi.encodeCall(callback.protect, (address(0), id, key, block.number, 123))
        );
        assertEq(service.gasLimit(), 800000);
        assertEq(service.destinationChain(), 84532);
        assertEq(service.recipient(), address(callback));
        assertTrue(reactive.requested(id));
        react(log);
        assertEq(service.requests(), 1);
        vm.chainId(V3Market.BASE);
        vm.prank(V3Market.PROXY);
        callback.protect(address(reactive), id, key, block.number, 123);
        assertEq(registry.getPolicy(key).spent, 550e6);
    }

    function testTransportIgnoresForeignOrMalformedLogs() public {
        react(statusLog(key, true, 1));
        IReactive.LogRecord memory log = answerLog();
        log.chainId = V3Market.LASNA;
        react(log);
        log = answerLog();
        log.contractAddress = address(0xBAD);
        react(log);
        log = answerLog();
        log.topic0 = 0;
        react(log);
        log = answerLog();
        log.opCode = 1;
        react(log);
        log = answerLog();
        log.data = hex"01";
        react(log);
        assertEq(service.requests(), 0);
        log = answerLog();
        vm.expectRevert();
        reactive.react(log);
    }

    function testTenPolicyHardBoundAndStatusReplay() public {
        for (uint256 i = 1; i <= 11; ++i) {
            react(statusLog(bytes32(i), true, 1));
        }
        react(answerLog());
        assertEq(service.requests(), 10);
        react(statusLog(bytes32(uint256(1)), false, 2));
        react(statusLog(bytes32(uint256(1)), true, 1)); // old registration cannot resurrect
        IReactive.LogRecord memory next = answerLog();
        ++next.logIndex;
        react(next);
        assertEq(service.requests(), 20); // queued key 11 was promoted automatically on clear
        assertEq(reactive.revisions(bytes32(uint256(11))), 1);
        react(statusLog(bytes32(uint256(11)), true, 1)); // duplicate does not occupy another slot
        ++next.logIndex;
        react(next);
        assertEq(service.requests(), 30);
    }

    function testRegistryAtMostTenActiveAndClearReleasesSlot() public {
        for (uint256 i = 1; i < 10; ++i) {
            address position = address(uint160(i));
            pool.setAccount(position, 2000e8, 1400e8, 0, true);
            registry.setPositionApproved(position, true);
            fund(position, usdc, 1);
            register(position, 1, 1.3e18, 2e18, 1);
        }
        pool.setAccount(address(99), 2000e8, 1400e8, 0, true);
        registry.setPositionApproved(address(99), true);
        fund(address(99), usdc, 1);
        vm.expectRevert("Policy limit");
        register(address(99), 1, 1.3e18, 2e18, 1);
        vm.prank(user);
        registry.clear(key);
        register(address(99), 1, 1.3e18, 2e18, 1);
        assertEq(registry.activeCount(), 10);
    }

    function testPositionAdmissionOwnerOnlyAndRevocable() public {
        address candidate = address(0xB001);
        pool.setAccount(candidate, 2000e8, 1400e8, 0, true);
        fund(candidate, usdc, 100e6);
        vm.expectRevert("Position not approved");
        register(candidate, 1, 1.3e18, 2e18, 100e6);
        vm.prank(candidate);
        vm.expectRevert("Only owner");
        registry.setPositionApproved(candidate, true);
        vm.expectRevert("Invalid position");
        registry.setPositionApproved(address(0), true);
        registry.setPositionApproved(candidate, true);
        bytes32 candidateKey = register(candidate, 1, 1.3e18, 2e18, 100e6);
        registry.setPositionApproved(candidate, false);
        assertFalse(registry.approvedPositions(candidate));
        vm.expectRevert("Position not approved");
        register(candidate, 1, 1.3e18, 2e18, 200e6);
        assertTrue(registry.getPolicy(candidateKey).active); // admission revocation is not policy cancellation
        vm.prank(candidate);
        registry.clear(candidateKey);
        vm.expectRevert("Position not approved");
        register(candidate, 1, 1.3e18, 2e18, 100e6);
        registry.setPositionApproved(candidate, true);
        register(candidate, 1, 1.3e18, 2e18, 100e6);
    }

    function testRevocationDoesNotSeizeReserveOrCancelExistingAuthorization() public {
        registry.setPositionApproved(user, false);
        deliver(key, 1);
        assertEq(registry.getPolicy(key).spent, 550e6);
        uint256 remaining = usdc.reserveBalance(user);
        vm.prank(user);
        usdc.withdraw(remaining);
        assertEq(usdc.reserveBalance(user), 0);
        vm.expectRevert("Invalid withdrawal");
        weth.withdraw(1);
    }

    function testUnfundedRepayRegistrationAlwaysRevertsEvenWithWeth() public {
        vm.prank(user);
        usdc.withdraw(2000e6);
        assertGt(weth.reserveBalance(user), 0);
        vm.expectRevert("Empty action reserve");
        register(user, 1, 1.3e18, 2e18, 100e6);
        vm.prank(user);
        registry.clear(key);
        vm.expectRevert("Empty action reserve");
        register(user, 1, 1.3e18, 2e18, 100e6);
        fund(user, usdc, 1);
        register(user, 1, 1.3e18, 2e18, 100e6);
        vm.prank(user);
        usdc.withdraw(1);
        vm.expectRevert("Empty action reserve");
        register(user, 1, 1.3e18, 2e18, 100e6);
    }

    function testUnfundedTopUpRegistrationRejectsOtherAssetAndNativeGas() public {
        vm.prank(user);
        weth.withdraw(2e18);
        assertGt(usdc.reserveBalance(user), 0);
        assertGt(address(callback).balance, 0);
        vm.expectRevert("Empty action reserve");
        register(user, 2, 1.3e18, 2e18, 1e18);
        fund(user, weth, 1);
        register(user, 2, 1.3e18, 2e18, 1e18);
    }

    function testAnotherOwnersFundedReserveCannotQualifyRegistration() public {
        address candidate = address(0xB002);
        registry.setPositionApproved(candidate, true);
        pool.setAccount(candidate, 2000e8, 1400e8, 0, true);
        vm.expectRevert("Empty action reserve");
        register(candidate, 1, 1.3e18, 2e18, 100e6);
        vm.expectRevert("Empty action reserve");
        register(candidate, 2, 1.3e18, 2e18, 1e18);
    }

    function testTargetUpperBoundAndTinyCapAtMaximumTarget() public {
        vm.expectRevert("Invalid health bounds");
        register(user, 2, 1.3e18, 10e18 + 1, 1e12);
        vm.expectRevert("Invalid health bounds");
        register(user, 2, 1.3e18, type(uint256).max, 1e12);
        bytes32 top = register(user, 2, 1.3e18, 10e18, 1e12);
        vm.roll(102);
        deliver(top, 1);
        assertEq(registry.getPolicy(top).spent, 1e12);
        assertEq(weth.reserveBalance(user), 2e18 - 1e12);
        assertEq(IERC20V3(V3Market.WETH).allowance(address(weth), V3Market.POOL), 0);
        assertSkip(top, 2, RetiveCallbackV3.SkipReason.CapExhausted);
    }

    function testMaximumTargetUsesRemainingNotOriginalCap() public {
        bytes32 top = register(user, 2, 1.3e18, 10e18, 1e12);
        vm.roll(102);
        deliver(top, 1);
        register(user, 2, 1.3e18, 10e18, 3e12);
        vm.roll(103);
        deliver(top, 2);
        assertEq(registry.getPolicy(top).spent, 3e12);
        assertEq(weth.reserveBalance(user), 2e18 - 3e12);
    }

    function testCapAwareNeededHandlesFormerOverflowWithTinyBudget() public {
        V3NeededHarness harness = new V3NeededHarness(registry);
        RetivePolicyV3.Policy memory p = registry.getPolicy(key);
        p.action = 2;
        p.target = type(uint256).max; // raw arithmetic regression; registration now rejects this target
        assertEq(harness.quote(p, 4000e8, 2800e8, 8500, 1e12), 1e12);
        assertEq(harness.quote(p, 4000e8, 2800e8, 8500, 0), 0);
    }

    function testFuzzCapAwareTopUpMatchesUnboundedQuote(
        uint128 collateral,
        uint128 debt,
        uint64 target,
        uint128 limit
    ) public {
        V3NeededHarness harness = new V3NeededHarness(registry);
        RetivePolicyV3.Policy memory p = registry.getPolicy(key);
        p.action = 2;
        p.target = bound(target, 1e18 + 1, 10e18);
        uint256 adjusted = V3Math.mulDiv(collateral, 8500, 10_000);
        uint256 targetAdjusted = V3Math.up(p.target, debt, 1e18);
        uint256 expected;
        if (targetAdjusted > adjusted) {
            uint256 value = V3Math.up(targetAdjusted - adjusted, 10_000, 8500);
            expected = V3Math.min(V3Math.up(value, 1e18, 2000e8), limit);
        }
        assertEq(harness.quote(p, collateral, debt, 8500, limit), expected);
    }

    function testSharedPolicyLimitAndArrayBounds() public {
        assertEq(registry.MAX_POLICIES(), V3Market.MAX_POLICIES);
        assertEq(reactive.MAX_POLICIES(), registry.MAX_POLICIES());
        assertEq(registry.MAX_POLICIES(), 10);
        vm.expectRevert();
        reactive.keys(10);
        vm.expectRevert();
        reactive.pending(10);
    }

    function testFullThenClearRecoversActualReplacementWithoutRedelivery() public {
        react(statusLog(key, true, 1));
        bytes32 retired;
        address retiredOwner;
        for (uint256 i; i < 9; ++i) {
            address member = address(uint160(0xC000 + i));
            pool.setAccount(member, 2000e8, 1400e8, 0, true);
            registry.setPositionApproved(member, true);
            fund(member, usdc, 1);
            bytes32 memberKey = register(member, 1, 1.3e18, 2e18, 1);
            react(statusLog(memberKey, true, 1));
            retired = memberKey;
            retiredOwner = member;
        }
        vm.prank(retiredOwner);
        registry.clear(retired);
        address replacement = address(0xD000);
        pool.setAccount(replacement, 2000e8, 1400e8, 0, true);
        registry.setPositionApproved(replacement, true);
        fund(replacement, usdc, 1);
        bytes32 replacementKey = register(replacement, 1, 1.3e18, 2e18, 1);
        react(statusLog(replacementKey, true, 1)); // replacement reaches Lasna before the old clear
        assertTrue(_pendingContains(replacementKey));
        assertFalse(_trackedContains(replacementKey));
        react(statusLog(retired, false, 2));
        assertFalse(_pendingContains(replacementKey));
        assertTrue(_trackedContains(replacementKey));
        assertFalse(_trackedContains(retired));
        assertEq(registry.activeCount(), 10);
        react(answerLog());
        assertEq(service.requests(), 10);
    }

    function testPendingClearAndStaleStatusCannotResurrectPolicy() public {
        _fillTracking();
        bytes32 queued = bytes32(uint256(11));
        react(statusLog(queued, true, 1));
        react(statusLog(queued, true, 2));
        react(statusLog(queued, false, 3));
        react(statusLog(queued, true, 2));
        react(statusLog(bytes32(uint256(1)), false, 2));
        assertFalse(_pendingContains(queued));
        assertFalse(_trackedContains(queued));
        assertEq(reactive.revisions(queued), 3);
        react(answerLog());
        assertEq(service.requests(), 9);
    }

    function testPendingDuplicateUpdatesDoNotConsumeAdditionalSlots() public {
        _fillTracking();
        bytes32 queued = bytes32(uint256(11));
        react(statusLog(queued, true, 1));
        react(statusLog(queued, true, 1));
        react(statusLog(queued, true, 2));
        uint256 matches;
        for (uint256 i; i < 10; ++i) {
            if (reactive.pending(i) == queued) ++matches;
        }
        assertEq(matches, 1);
        react(statusLog(bytes32(uint256(1)), false, 2));
        assertTrue(_trackedContains(queued));
        assertEq(reactive.revisions(queued), 2);
        react(statusLog(queued, false, 1));
        assertTrue(_trackedContains(queued));
    }

    function testPendingCapacityExplicitlyRevertsAndRemainsRetryable() public {
        _fillTracking();
        for (uint256 i = 11; i <= 20; ++i) {
            react(statusLog(bytes32(i), true, 1));
        }
        IReactive.LogRecord memory overflow = statusLog(bytes32(uint256(21)), true, 1);
        vm.expectRevert("Pending policy limit");
        react(overflow);
        assertEq(reactive.revisions(bytes32(uint256(21))), 0);
        for (uint256 i = 11; i <= 20; ++i) {
            assertTrue(_pendingContains(bytes32(i)));
        }
        react(statusLog(bytes32(uint256(1)), false, 2));
        react(overflow);
        assertTrue(_pendingContains(bytes32(uint256(21))));
        assertEq(reactive.revisions(bytes32(uint256(21))), 1);
    }

    function testAllPendingKeysDrainAcrossClearsWithoutExceedingReactionBound() public {
        _fillTracking();
        for (uint256 i = 11; i <= 20; ++i) {
            react(statusLog(bytes32(i), true, 1));
        }
        for (uint256 i = 1; i <= 10; ++i) {
            react(statusLog(bytes32(i), false, 2));
        }
        for (uint256 i = 11; i <= 20; ++i) {
            assertTrue(_trackedContains(bytes32(i)));
            assertFalse(_pendingContains(bytes32(i)));
        }
        react(answerLog());
        assertEq(service.requests(), 10);
    }

    function _fillTracking() internal {
        for (uint256 i = 1; i <= 10; ++i) {
            react(statusLog(bytes32(i), true, 1));
        }
    }

    function _trackedContains(bytes32 policyKey) internal view returns (bool) {
        for (uint256 i; i < 10; ++i) {
            if (reactive.keys(i) == policyKey) return true;
        }
        return false;
    }

    function _pendingContains(bytes32 policyKey) internal view returns (bool) {
        for (uint256 i; i < 10; ++i) {
            if (reactive.pending(i) == policyKey) return true;
        }
        return false;
    }

    function testCappedMathHandlesOverflowAndCancellationExactly() public pure {
        uint256 max = type(uint256).max;
        assertEq(V3Math.upTo(max, max, 1, 0, 7), 7);
        assertEq(V3Math.upTo(max, max, max, 1, max), max - 1);
        assertEq(V3Math.upTo(max, max - 1, max - 2, 5, max), max - 3);
        assertEq(V3Math.upTo(5, 3, 2, 2, 10), 6);
        assertEq(V3Math.upTo(5, 3, 2, 8, 10), 0);
        assertEq(V3Math.upTo(max, max, 1, max, 0), 0);
    }

    function testFuzzCappedMathMatchesRepresentableReference(
        uint128 x,
        uint128 y,
        uint128 denominator,
        uint128 subtract,
        uint128 limit
    ) public pure {
        uint256 d = denominator == 0 ? 1 : denominator;
        uint256 product = uint256(x) * uint256(y);
        uint256 desired = product / d + (product % d == 0 ? 0 : 1);
        desired = desired > subtract ? desired - subtract : 0;
        assertEq(V3Math.upTo(x, y, d, subtract, limit), V3Math.min(desired, limit));
    }

    function testFullPrecisionMath() public pure {
        assertEq(V3Math.mulDiv(1 << 200, 1 << 100, 1 << 100), 1 << 200);
        assertEq(V3Math.up(10, 10, 3), 34);
    }
}
