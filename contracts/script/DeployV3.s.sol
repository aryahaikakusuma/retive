// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Script, console2} from "forge-std/Script.sol";
import {IPayable} from "@reactive/src/interfaces/IPayable.sol";
import {V3Market, IAaveProviderV3, IAaveOracleV3, IPriceFeedV3, IERC20V3} from "../src/v3/AaveV3.sol";
import {RetivePolicyV3} from "../src/v3/RetivePolicyV3.sol";
import {RetiveCallbackV3} from "../src/v3/RetiveCallbackV3.sol";
import {RetiveReactiveV3} from "../src/v3/RetiveReactiveV3.sol";

/// @notice run() is a two-fork rehearsal using prank only; it cannot broadcast transactions.
/// The four staged deploy/wire entry points can be simulated with --rpc-url. Signing/broadcasting
/// those stages requires separate operator approval; no stage reads or writes V1/V2 env keys.
contract DeployV3 is Script {
    function run() external {
        address owner = vm.envAddress("V3_OWNER");
        require(owner != address(0), "Set V3_OWNER");
        require(vm.envOr("V3_POOL", V3Market.POOL) == V3Market.POOL, "Wrong V3 pool");
        uint256 baseFork = vm.createSelectFork("https://sepolia.base.org");
        require(block.chainid == V3Market.BASE, "Wrong Base RPC");
        console2.log("Base snapshot block", block.number);
        address feed = resolveFeed();
        vm.startPrank(owner);
        RetivePolicyV3 policy = new RetivePolicyV3(owner);
        vm.stopPrank();

        uint256 lasnaFork = vm.createSelectFork("https://lasna-rpc.rnk.dev/");
        require(block.chainid == V3Market.LASNA, "Wrong Lasna RPC");
        console2.log("Lasna snapshot block", block.number);
        vm.startPrank(owner);
        RetiveReactiveV3 reactive = new RetiveReactiveV3{value: 0.25 ether}(owner, address(policy), feed);
        vm.stopPrank();

        vm.selectFork(baseFork);
        vm.startPrank(owner);
        RetiveCallbackV3 callback = new RetiveCallbackV3{value: 0.001 ether}(policy, address(reactive));
        policy.setCallback(address(callback));
        policy.setPoolAllowed(V3Market.POOL, true);
        vm.stopPrank();
        address wethReserve = address(callback.reserveWeth());
        address usdcReserve = address(callback.reserveUsdc());
        require(IPayable(payable(V3Market.PROXY)).debt(address(callback)) == 0, "Base fee debt");
        require(callback._CALLBACK_SENDER() == address(reactive), "Sender mismatch");

        vm.selectFork(lasnaFork);
        vm.prank(owner);
        reactive.setCallback(address(callback));
        require(IPayable(payable(V3Market.SYSTEM)).debt(address(reactive)) == 0, "Lasna fee debt");
        require(reactive.feed() == feed && reactive.callback() == address(callback), "Wiring mismatch");

        address[5] memory fresh =
            [address(policy), address(callback), address(reactive), wethReserve, usdcReserve];
        for (uint256 i; i < fresh.length; ++i) {
            assertIsolated(fresh[i]);
            for (uint256 j; j < i; ++j) {
                require(fresh[i] != fresh[j], "V3 address collision");
            }
        }
        console2.log("SIMULATED ONLY - not deployed; do not copy these into live configuration");
        console2.log("V3_POOL", V3Market.POOL);
        console2.log("V3_POLICY", address(policy));
        console2.log("V3_CALLBACK", address(callback));
        console2.log("V3_REACTIVE", address(reactive));
        console2.log("V3_RESERVE_WETH", wethReserve);
        console2.log("V3_RESERVE_USDC", usdcReserve);
        console2.log("V3_OWNER", owner);
        console2.log("Resolved feed", feed);
        console2.log("Simulated Base/Lasna fee debts", uint256(0), uint256(0));
    }

    /// @notice Stage 1, Base. No existing market is deployed or modified.
    function deployPolicy() external {
        _checkChain(V3Market.BASE);
        resolveFeed();
        address owner = vm.envAddress("V3_OWNER");
        vm.startBroadcast(owner);
        RetivePolicyV3 policy = new RetivePolicyV3(owner);
        vm.stopBroadcast();
        assertIsolated(address(policy));
        console2.log("V3_POOL", V3Market.POOL);
        console2.log("V3_POLICY", address(policy));
    }

    /// @notice Stage 2, Lasna. Resolve the source on Base in this invocation, never via an env feed override.
    function deployReactive() external {
        _checkChain(V3Market.LASNA);
        uint256 lasnaFork = vm.activeFork();
        vm.createSelectFork("https://sepolia.base.org");
        RetivePolicyV3 policy = _basePolicy();
        address feed = resolveFeed();
        vm.selectFork(lasnaFork);
        vm.startBroadcast(vm.envAddress("V3_OWNER"));
        RetiveReactiveV3 reactive =
            new RetiveReactiveV3{value: 0.25 ether}(vm.envAddress("V3_OWNER"), address(policy), feed);
        vm.stopBroadcast();
        assertIsolated(address(reactive));
        console2.log("V3_REACTIVE", address(reactive));
        console2.log("Resolved feed", feed);
    }

    /// @notice Stage 3, Base. Isolated callback and both reserves; no position creation or reserve funding.
    function deployCallback() external {
        _checkChain(V3Market.BASE);
        RetivePolicyV3 policy = _basePolicy();
        require(policy.callback() == address(0), "Callback already wired");
        address reactiveAddress = vm.envAddress("V3_REACTIVE");
        assertIsolated(reactiveAddress);
        uint256 baseFork = vm.activeFork();
        vm.createSelectFork("https://lasna-rpc.rnk.dev/");
        _checkReactive(reactiveAddress, address(policy));
        vm.selectFork(baseFork);
        vm.startBroadcast(vm.envAddress("V3_OWNER"));
        RetiveCallbackV3 callback = new RetiveCallbackV3{value: 0.001 ether}(policy, reactiveAddress);
        policy.setCallback(address(callback));
        policy.setPoolAllowed(V3Market.POOL, true);
        vm.stopBroadcast();
        assertIsolated(address(callback));
        assertIsolated(address(callback.reserveWeth()));
        assertIsolated(address(callback.reserveUsdc()));
        console2.log("V3_CALLBACK", address(callback));
        console2.log("V3_RESERVE_WETH", address(callback.reserveWeth()));
        console2.log("V3_RESERVE_USDC", address(callback.reserveUsdc()));
    }

    /// @notice Stage 4, Lasna. Verify Base wiring before committing the one-time callback recipient.
    function wireReactive() external {
        _checkChain(V3Market.LASNA);
        uint256 lasnaFork = vm.activeFork();
        address reactiveAddress = vm.envAddress("V3_REACTIVE");
        address callbackAddress = vm.envAddress("V3_CALLBACK");
        assertIsolated(reactiveAddress);
        assertIsolated(callbackAddress);
        vm.createSelectFork("https://sepolia.base.org");
        RetivePolicyV3 policy = _basePolicy();
        RetiveCallbackV3 callback = RetiveCallbackV3(payable(callbackAddress));
        require(
            policy.callback() == callbackAddress && address(callback.policy()) == address(policy),
            "Policy mismatch"
        );
        require(callback._CALLBACK_SENDER() == reactiveAddress, "Reactive mismatch");
        require(address(callback._SERVICE_PROVIDER()) == V3Market.PROXY, "Proxy mismatch");
        require(address(callback.reserveWeth()) == vm.envAddress("V3_RESERVE_WETH"), "WETH vault mismatch");
        require(address(callback.reserveUsdc()) == vm.envAddress("V3_RESERVE_USDC"), "USDC vault mismatch");
        address currentFeed = resolveFeed();
        vm.selectFork(lasnaFork);
        _checkReactive(reactiveAddress, address(policy));
        RetiveReactiveV3 reactive = RetiveReactiveV3(payable(reactiveAddress));
        require(reactive.feed() == currentFeed, "Source changed: redeploy subscriber");
        vm.startBroadcast(vm.envAddress("V3_OWNER"));
        reactive.setCallback(callbackAddress);
        vm.stopBroadcast();
    }

    function _checkChain(uint256 expected) internal view {
        require(block.chainid == expected, "Wrong chain");
        require(vm.envAddress("V3_OWNER") != address(0), "Set V3_OWNER");
        require(vm.envOr("V3_POOL", V3Market.POOL) == V3Market.POOL, "Wrong V3 pool");
    }

    function _basePolicy() internal view returns (RetivePolicyV3 policy) {
        _checkChain(V3Market.BASE);
        address policyAddress = vm.envAddress("V3_POLICY");
        assertIsolated(policyAddress);
        require(policyAddress.code.length > 0, "Policy not deployed");
        policy = RetivePolicyV3(policyAddress);
        require(policy.owner() == vm.envAddress("V3_OWNER"), "Owner mismatch");
    }

    function _checkReactive(address reactiveAddress, address policyAddress) internal view {
        _checkChain(V3Market.LASNA);
        require(reactiveAddress.code.length > 0, "Reactive not deployed");
        RetiveReactiveV3 reactive = RetiveReactiveV3(payable(reactiveAddress));
        require(
            reactive.owner() == vm.envAddress("V3_OWNER") && reactive.policy() == policyAddress,
            "Reactive configuration mismatch"
        );
        require(reactive.ORIGIN_CHAIN_ID() == V3Market.BASE, "Wrong origin");
    }

    /// @notice Must execute on Base immediately before deploying the Lasna subscriber.
    function resolveFeed() public view returns (address feed) {
        require(block.chainid == V3Market.BASE, "Resolve on Base");
        require(IAaveProviderV3(V3Market.PROVIDER).getPool() == V3Market.POOL, "Pool changed");
        require(IAaveProviderV3(V3Market.PROVIDER).getPriceOracle() == V3Market.ORACLE, "Oracle changed");
        require(IAaveOracleV3(V3Market.ORACLE).BASE_CURRENCY_UNIT() == 1e8, "Base currency changed");
        require(
            IERC20V3(V3Market.WETH).decimals() == 18 && IERC20V3(V3Market.USDC).decimals() == 6,
            "Asset decimals changed"
        );
        feed = IAaveOracleV3(V3Market.ORACLE).getSourceOfAsset(V3Market.WETH);
        require(feed.code.length > 0 && IPriceFeedV3(feed).decimals() == 8, "Invalid feed");
        (, int256 answer,, uint256 updatedAt,) = IPriceFeedV3(feed).latestRoundData();
        require(
            answer > 0 && uint256(answer) == IAaveOracleV3(V3Market.ORACLE).getAssetPrice(V3Market.WETH),
            "Oracle/feed mismatch"
        );
        console2.log("Feed answer", uint256(answer));
        console2.log("Feed updatedAt (heartbeat/deviation UNKNOWN)", updatedAt);
    }

    function assertIsolated(address fresh) public pure {
        require(
            fresh != address(0) && fresh != 0x53D8FC64116cC43A2F2e04E4805bD462dC6D0394
                && fresh != 0x6F9981238A8A3715f899931CEb19C9106B15d4Fe
                && fresh != 0x4D1F33ab5d87679C203dF1A5eF0463fb48030E2C
                && fresh != 0x6Be88456308d2f3E91407485a4aFCda5f5262b4D
                && fresh != 0x3e154907cbcA2A6B1D1cB8bB82769C6CCcf88989
                && fresh != 0xA41A6D130d6CCB0cC72F8D0FCaC87EB874769192
                && fresh != 0xAa8d06A329fc6c4E5277d32ba7E735Cb482D08cA
                && fresh != 0x45DD2Dc842CDB84743626FB20258AF06fD65E3d8,
            "V1/V2 address reuse"
        );
    }
}
