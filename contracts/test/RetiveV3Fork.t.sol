// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Test, Vm, console2} from "forge-std/Test.sol";
import {IReactive} from "@reactive/src/interfaces/IReactive.sol";
import {IPayable} from "@reactive/src/interfaces/IPayable.sol";
import {
    V3Market,
    IERC20V3,
    IAavePoolV3,
    IAaveDataV3,
    IAaveOracleV3,
    IPriceFeedV3
} from "../src/v3/AaveV3.sol";
import {RetivePolicyV3} from "../src/v3/RetivePolicyV3.sol";
import {RetiveCallbackV3} from "../src/v3/RetiveCallbackV3.sol";
import {RetiveReactiveV3} from "../src/v3/RetiveReactiveV3.sol";
import {DeployV3} from "../script/DeployV3.s.sol";

interface IWethV3 {
    function deposit() external payable;
}

interface IBorrowV3 {
    function borrow(address asset, uint256 amount, uint256 rate, uint16 referral, address user) external;
}

/// @notice Opt in with V3_RUN_FORK=true. RPC calls are READ ONLY; ALL transactions exist only in local forks.
contract RetiveV3ForkTest is Test {
    uint256 constant BASE_BLOCK = 66997648;
    uint256 constant LASNA_BLOCK = 9872838;
    address internal position = address(0xA11CE3000);
    uint256 internal baseFork;
    uint256 internal lasnaFork;
    address internal feed;
    RetivePolicyV3 internal registry;
    RetiveCallbackV3 internal callback;
    RetiveReactiveV3 internal reactive;
    bytes32 internal key;

    function setUp() public {
        vm.skip(!vm.envOr("V3_RUN_FORK", false));
        baseFork = vm.createSelectFork("https://sepolia.base.org", BASE_BLOCK);
        assertEq(block.chainid, 84532);
        feed = new DeployV3().resolveFeed();
        registry = new RetivePolicyV3(address(this));
        lasnaFork = vm.createSelectFork("https://lasna-rpc.rnk.dev/", LASNA_BLOCK);
        assertEq(block.chainid, 5318007);
        vm.deal(address(this), 2 ether);
        reactive = new RetiveReactiveV3{value: 0.25 ether}(address(this), address(registry), feed);
        vm.selectFork(baseFork);
        vm.deal(address(this), 2 ether);
        callback = new RetiveCallbackV3{value: 0.001 ether}(registry, address(reactive));
        registry.setCallback(address(callback));
        registry.setPoolAllowed(V3Market.POOL, true);
        registry.setPositionApproved(position, true);
        vm.selectFork(lasnaFork);
        reactive.setCallback(address(callback));
        vm.selectFork(baseFork);
        _preparePosition();
    }

    function _preparePosition() internal {
        // Real pool supply/borrow on a LOCAL fork, not deal() of aTokens or fabricated account data.
        vm.deal(position, 3 ether);
        uint256 debtUnits = IAaveOracleV3(V3Market.ORACLE).getAssetPrice(V3Market.WETH) / 200;
        vm.startPrank(position);
        IWethV3(V3Market.WETH).deposit{value: 2 ether}();
        IERC20V3(V3Market.WETH).approve(V3Market.POOL, 1 ether);
        IAavePoolV3(V3Market.POOL).supply(V3Market.WETH, 1 ether, position, 0);
        IBorrowV3(V3Market.POOL).borrow(V3Market.USDC, debtUnits, 2, 0, position);
        IERC20V3(V3Market.USDC).approve(address(callback.reserveUsdc()), debtUnits / 2);
        callback.reserveUsdc().fund(debtUnits / 2);
        IERC20V3(V3Market.WETH).approve(address(callback.reserveWeth()), 0.5 ether);
        callback.reserveWeth().fund(0.5 ether);
        vm.stopPrank();
    }

    function _register(uint8 action, uint256 threshold, uint256 cap) internal {
        vm.prank(position);
        key = registry.register(V3Market.POOL, action, threshold, 2e18, cap);
        vm.roll(block.number + 1);
    }

    function _measure(string memory label, bytes32 eventId, uint256 updatedAt)
        internal
        returns (uint256 gasUsed)
    {
        address wethReserve = address(callback.reserveWeth());
        address usdcReserve = address(callback.reserveUsdc());
        (address aWeth,,) = IAaveDataV3(V3Market.DATA).getReserveTokensAddresses(V3Market.WETH);
        (address aUsdc,, address debtUsdc) =
            IAaveDataV3(V3Market.DATA).getReserveTokensAddresses(V3Market.USDC);
        // Cool these accounts/slots after all setup reads. This is target-call gas, not total proxy gas.
        vm.cool(address(callback));
        vm.cool(address(registry));
        vm.cool(wethReserve);
        vm.cool(usdcReserve);
        vm.cool(V3Market.POOL);
        vm.cool(V3Market.DATA);
        vm.cool(V3Market.ORACLE);
        vm.cool(V3Market.WETH);
        vm.cool(V3Market.USDC);
        vm.cool(aWeth);
        vm.cool(aUsdc);
        vm.cool(debtUsdc);
        vm.startPrank(V3Market.PROXY);
        uint256 beforeGas = gasleft();
        callback.protect{gas: 800_000}(address(reactive), eventId, key, block.number, updatedAt);
        gasUsed = beforeGas - gasleft();
        vm.stopPrank();
        console2.log(label, gasUsed);
        assertLt(gasUsed, 800_000);
    }

    function _feeDebts() internal {
        assertEq(IPayable(payable(V3Market.PROXY)).debt(address(callback)), 0);
        console2.log("Base fork callback fee debt", uint256(0));
        vm.selectFork(lasnaFork);
        assertEq(IPayable(payable(V3Market.SYSTEM)).debt(address(reactive)), 0);
        console2.log("Lasna fork reactive fee debt", uint256(0));
        vm.selectFork(baseFork);
    }

    function testForkMarketConfigurationAndSource() public view {
        _assertReserve(V3Market.WETH, 18, 8350, 8500, 10300);
        _assertReserve(V3Market.USDC, 6, 8250, 8600, 10500);
        assertEq(IAaveOracleV3(V3Market.ORACLE).getSourceOfAsset(V3Market.WETH), feed);
        (address aWeth,, address vWeth) = IAaveDataV3(V3Market.DATA).getReserveTokensAddresses(V3Market.WETH);
        (address aUsdc,, address vUsdc) = IAaveDataV3(V3Market.DATA).getReserveTokensAddresses(V3Market.USDC);
        assertEq(aWeth, 0x73a5bB60b0B0fc35710DDc0ea9c407031E31Bdbb);
        assertEq(vWeth, 0x562abf6562d6A2b165aDa02b5946bc3E7b4dD653);
        assertEq(aUsdc, 0x10F1A9D11CDf50041f3f8cB7191CBE2f31750ACC);
        assertEq(vUsdc, 0xFB3e85601b7fEb3691bbb8779Ef0E1069E347204);
    }

    function _assertReserve(
        address asset,
        uint256 expectedDecimals,
        uint256 expectedLtv,
        uint256 expectedLt,
        uint256 expectedBonus
    ) internal view {
        (
            uint256 decimals,
            uint256 ltv,
            uint256 lt,
            uint256 bonus,,
            bool collateral,
            bool borrow,
            bool stableBorrow,
            bool active,
            bool frozen
        ) = IAaveDataV3(V3Market.DATA).getReserveConfigurationData(asset);
        assertEq(decimals, expectedDecimals);
        assertEq(ltv, expectedLtv);
        assertEq(lt, expectedLt);
        assertEq(bonus, expectedBonus);
        assertTrue(collateral && borrow && active);
        assertFalse(stableBorrow || frozen);
    }

    function testForkRepayGasAndRealAaveMovement() public {
        _register(1, 1.8e18, 1000e6);
        (, uint256 beforeDebt,,,, uint256 beforeHF) = IAavePoolV3(V3Market.POOL).getUserAccountData(position);
        assertLt(beforeHF, 1.8e18);
        uint256 reserveBefore = callback.reserveUsdc().reserveBalance(position);
        _measure("Repay callback gas (fork, direct target)", bytes32(uint256(1)), 1796321354);
        (, uint256 afterDebt,,,, uint256 afterHF) = IAavePoolV3(V3Market.POOL).getUserAccountData(position);
        uint256 spent = registry.getPolicy(key).spent;
        console2.log("Repay USDC units spent", spent);
        console2.log("Repay HF before/after", beforeHF, afterHF);
        assertGt(spent, 0);
        assertLt(afterDebt, beforeDebt);
        assertGe(afterHF, 2e18);
        assertEq(callback.reserveUsdc().reserveBalance(position), reserveBefore - spent);
        assertEq(callback.reserveWeth().reserveBalance(position), 0.5 ether);
        assertEq(IERC20V3(V3Market.USDC).allowance(address(callback.reserveUsdc()), V3Market.POOL), 0);
        _feeDebts();
    }

    function testForkTopUpGasAndRealAaveMovement() public {
        _register(2, 1.8e18, 0.5 ether);
        (uint256 beforeCollateral, uint256 beforeDebt,,,, uint256 beforeHF) =
            IAavePoolV3(V3Market.POOL).getUserAccountData(position);
        uint256 usdcBefore = callback.reserveUsdc().reserveBalance(position);
        _measure("TopUp callback gas (fork, direct target)", bytes32(uint256(1)), 1796321354);
        (uint256 afterCollateral, uint256 afterDebt,,,, uint256 afterHF) =
            IAavePoolV3(V3Market.POOL).getUserAccountData(position);
        uint256 spent = registry.getPolicy(key).spent;
        console2.log("TopUp WETH units spent", spent);
        console2.log("TopUp HF before/after", beforeHF, afterHF);
        assertGt(spent, 0);
        assertGt(afterCollateral, beforeCollateral);
        assertEq(afterDebt, beforeDebt);
        assertGe(afterHF, 2e18);
        assertEq(callback.reserveWeth().reserveBalance(position), 0.5 ether - spent);
        assertEq(callback.reserveUsdc().reserveBalance(position), usdcBefore);
        assertEq(IERC20V3(V3Market.WETH).allowance(address(callback.reserveWeth()), V3Market.POOL), 0);
        _feeDebts();
    }

    function testForkHealthyReceiptAndTwoChainTransportSimulation() public {
        vm.recordLogs();
        _register(1, 1.3e18, 1000e6);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        Vm.Log memory status;
        for (uint256 i; i < logs.length; ++i) {
            if (logs[i].topics[0] == keccak256("PolicyStatus(bytes32,bool,uint256)")) status = logs[i];
        }
        uint256 originBlock = block.number;
        uint256 reserveBefore = callback.reserveUsdc().reserveBalance(position);
        (, int256 answer,, uint256 updatedAt,) = IPriceFeedV3(feed).latestRoundData();
        vm.selectFork(lasnaFork);
        IReactive.LogRecord memory log;
        log.chainId = 84532;
        log.contractAddress = address(registry);
        log.topic0 = uint256(status.topics[0]);
        log.topic1 = uint256(status.topics[1]);
        log.data = status.data;
        log.opCode = 2;
        vm.prank(V3Market.SYSTEM);
        reactive.react(log);
        // Synthetic transport envelope using live round values; NOT a new Chainlink update or live receipt.
        log.contractAddress = feed;
        log.topic0 = reactive.ANSWER_TOPIC();
        log.topic1 = uint256(answer);
        log.topic2 = 1;
        log.data = abi.encode(updatedAt);
        log.blockNumber = originBlock;
        log.blockHash = uint256(keccak256("fork-only-origin-block"));
        log.txHash = uint256(keccak256("fork-only-origin-tx"));
        log.logIndex = 0;
        bytes32 eventId = keccak256(abi.encode(uint256(84532), feed, log.blockHash, log.txHash, log.logIndex));
        vm.recordLogs();
        vm.prank(V3Market.SYSTEM);
        reactive.react(log);
        logs = vm.getRecordedLogs();
        bool requested;
        for (uint256 i; i < logs.length; ++i) {
            if (
                logs[i].emitter == address(reactive) && logs[i].topics.length > 1
                    && logs[i].topics[1] == eventId
            ) {
                requested = true;
            }
        }
        assertTrue(requested);
        assertTrue(reactive.requested(eventId));
        vm.selectFork(baseFork);
        vm.recordLogs();
        _measure("Healthy callback gas (fork, direct target)", eventId, updatedAt);
        logs = vm.getRecordedLogs();
        bool healthy;
        for (uint256 i; i < logs.length; ++i) {
            if (logs[i].emitter == address(callback)) {
                assertEq(logs[i].topics[1], eventId);
                (RetiveCallbackV3.SkipReason reason,, uint256 recordedAt) =
                    abi.decode(logs[i].data, (RetiveCallbackV3.SkipReason, uint256, uint256));
                healthy = reason == RetiveCallbackV3.SkipReason.Healthy;
                assertEq(recordedAt, updatedAt);
            }
        }
        assertTrue(healthy);
        assertEq(registry.getPolicy(key).spent, 0);
        assertEq(callback.reserveUsdc().reserveBalance(position), reserveBefore);
        _feeDebts();
    }
}
