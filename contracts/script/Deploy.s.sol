// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Script, console2} from "forge-std/Script.sol";
import {IPayable} from "@reactive/src/interfaces/IPayable.sol";
import {MockLendingProtocol} from "../src/MockLendingProtocol.sol";
import {RetiveReactive} from "../src/RetiveReactive.sol";
import {RetiveCallback} from "../src/RetiveCallback.sol";

/// @notice Run one stage at a time; save addresses in .env between chains.
/// @dev Scripts simulate unless the operator explicitly passes --broadcast.
contract Deploy is Script {
    uint256 constant BASE = 84532;
    uint256 constant LASNA = 5318007;
    uint256 constant THRESHOLD = 1.3e18;
    address constant PROXY = 0x476F44b11F5C942c58f4c8E3d0300E5710743585;

    function deployBase() external {
        _start(BASE);
        MockLendingProtocol lending = new MockLendingProtocol();
        vm.stopBroadcast();
        console2.log("LENDING_ADDRESS", address(lending));
        console2.log("TOKEN_ADDRESS", address(lending.token()));
    }

    function deployReactive() external {
        _start(LASNA);
        RetiveReactive reactive = new RetiveReactive{value: vm.envUint("REACTIVE_FUNDING_WEI")}(
            BASE, vm.envAddress("LENDING_ADDRESS"), vm.envAddress("DEPLOYER_ADDRESS"), THRESHOLD
        );
        vm.stopBroadcast();
        console2.log("REACTIVE_ADDRESS", address(reactive));
    }

    function deployCallback() external {
        _start(BASE);
        RetiveCallback callback = new RetiveCallback{value: vm.envUint("CALLBACK_FUNDING_WEI")}(
            IPayable(payable(PROXY)),
            vm.envAddress("REACTIVE_ADDRESS"),
            MockLendingProtocol(vm.envAddress("LENDING_ADDRESS")),
            vm.envAddress("DEPLOYER_ADDRESS"),
            THRESHOLD,
            0.25e18
        );
        vm.stopBroadcast();
        console2.log("CALLBACK_ADDRESS", address(callback));
    }

    function wireReactive() external {
        _start(LASNA);
        RetiveReactive(payable(vm.envAddress("REACTIVE_ADDRESS")))
            .setCallback(vm.envAddress("CALLBACK_ADDRESS"));
        vm.stopBroadcast();
    }

    function preparePosition() external {
        address user = vm.envAddress("DEPLOYER_ADDRESS");
        MockLendingProtocol lending = MockLendingProtocol(vm.envAddress("LENDING_ADDRESS"));
        RetiveCallback callback = RetiveCallback(payable(vm.envAddress("CALLBACK_ADDRESS")));
        require(block.chainid == BASE, "Wrong chain");
        require(address(callback.lending()) == address(lending), "Lending mismatch");
        require(callback.protectedUser() == user && callback.threshold() == THRESHOLD, "Protection mismatch");
        (uint256 collateral, uint256 debt) = lending.positions(user);
        require(collateral == 0 && debt == 0 && lending.price() == 2000e18, "Use a fresh demo position");
        _start(BASE);
        lending.deposit{value: 0.001 ether}();
        lending.borrow(1e18);
        lending.token().approve(address(callback), 0.5e18);
        callback.fundReserve(0.5e18);
        vm.stopBroadcast();
        console2.log("Health factor", lending.healthFactor(user));
        console2.log("Mock USD reserve", callback.reserve());
    }

    function triggerPriceDrop() external {
        MockLendingProtocol lending = MockLendingProtocol(vm.envAddress("LENDING_ADDRESS"));
        require(block.chainid == BASE && lending.price() == 2000e18, "Use a fresh demo price");
        _start(BASE);
        lending.simulatePriceDrop(vm.envAddress("DEPLOYER_ADDRESS"), 1500e18);
        vm.stopBroadcast();
    }

    function _start(uint256 expectedChain) internal {
        require(block.chainid == expectedChain, "Wrong chain");
        vm.startBroadcast(vm.envAddress("DEPLOYER_ADDRESS"));
    }
}
