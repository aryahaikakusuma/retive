// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Script, console2} from "forge-std/Script.sol";
import {IPayable} from "@reactive/src/interfaces/IPayable.sol";
import {MockLendingV2} from "../src/MockLendingV2.sol";
import {RetiveReactiveV2} from "../src/RetiveReactiveV2.sol";
import {RetiveCallbackV2} from "../src/RetiveCallbackV2.sol";

/// @notice Isolated V2 stages. Never reuse V1 environment keys or broadcast artifacts.
contract DeployV2 is Script {
    uint256 constant BASE = 84532;
    uint256 constant LASNA = 5318007;
    address constant PROXY = 0x476F44b11F5C942c58f4c8E3d0300E5710743585;
    address constant V1_LENDING = 0x53D8FC64116cC43A2F2e04E4805bD462dC6D0394;

    function deployBase() external {
        _start(BASE);
        MockLendingV2 lending = new MockLendingV2();
        vm.stopBroadcast();
        console2.log("V2_LENDING_ADDRESS", address(lending));
        console2.log("V2_TOKEN_ADDRESS", address(lending.token()));
    }

    function deployReactive() external {
        address lending = _lendingAddress();
        _start(LASNA);
        RetiveReactiveV2 reactive = new RetiveReactiveV2{value: vm.envUint("V2_REACTIVE_FUNDING_WEI")}(
            BASE, lending, vm.envAddress("DEPLOYER_ADDRESS")
        );
        vm.stopBroadcast();
        console2.log("V2_REACTIVE_ADDRESS", address(reactive));
    }

    function deployCallback() external {
        MockLendingV2 lending = MockLendingV2(_lendingAddress());
        _start(BASE);
        RetiveCallbackV2 callback = new RetiveCallbackV2{value: vm.envUint("V2_CALLBACK_FUNDING_WEI")}(
            IPayable(payable(PROXY)),
            vm.envAddress("V2_REACTIVE_ADDRESS"),
            lending,
            vm.envAddress("DEPLOYER_ADDRESS")
        );
        vm.stopBroadcast();
        console2.log("V2_CALLBACK_ADDRESS", address(callback));
        console2.log("V2_COLLATERAL_RESERVE_ADDRESS", address(callback.collateralReserve()));
    }

    function wireReactive() external {
        RetiveReactiveV2 reactive = RetiveReactiveV2(payable(vm.envAddress("V2_REACTIVE_ADDRESS")));
        require(reactive.lending() == _lendingAddress(), "V2 lending mismatch");
        require(reactive.protectedUser() == vm.envAddress("DEPLOYER_ADDRESS"), "User mismatch");
        require(reactive.originChainId() == BASE, "Origin mismatch");
        _start(LASNA);
        reactive.setCallback(vm.envAddress("V2_CALLBACK_ADDRESS"));
        vm.stopBroadcast();
    }

    function wireCollateralVault() external {
        RetiveCallbackV2 callback = _callback();
        _start(BASE);
        callback.lending().setCollateralVault(address(callback.collateralReserve()));
        vm.stopBroadcast();
    }

    function preparePosition() external {
        RetiveCallbackV2 callback = _callback();
        MockLendingV2 lending = callback.lending();
        address user = vm.envAddress("DEPLOYER_ADDRESS");
        (uint256 collateral, uint256 debt) = lending.positions(user);
        require(collateral == 0 && debt == 0 && lending.price() == 2000e18, "Use fresh V2 position");
        require(
            lending.collateralVault() == address(callback.collateralReserve()), "Wire collateral vault first"
        );
        require(callback.action() == RetiveCallbackV2.Action.Off, "Disable spending first");
        require(
            callback.reserve() == 0 && callback.collateralReserve().reserve() == 0, "Reserves already funded"
        );
        _start(BASE);
        lending.deposit{value: 0.001 ether}();
        lending.borrow(1e18);
        lending.token().approve(address(callback), 0.5e18);
        callback.fundReserve(0.5e18);
        // Enough for the full 1.30 -> 2.00 cycle, not just its first two steps.
        callback.collateralReserve().fund{value: 0.0006 ether}();
        vm.stopBroadcast();
        console2.log("Health factor", lending.healthFactor(user));
        console2.log("Top-up reserve wei", callback.collateralReserve().reserve());
    }

    function enableTopUp() external {
        _setAction(RetiveCallbackV2.Action.TopUp);
    }

    function enableRepay() external {
        _setAction(RetiveCallbackV2.Action.Repay);
    }

    function disableSpending() external {
        _setAction(RetiveCallbackV2.Action.Off);
    }

    function triggerPriceDrop() external {
        RetiveCallbackV2 callback = _callback();
        MockLendingV2 lending = callback.lending();
        address user = vm.envAddress("DEPLOYER_ADDRESS");
        require(lending.collateralVault() == address(callback.collateralReserve()), "Vault mismatch");
        require(block.number > callback.configurationBlock(), "Wait for a later Base block");
        require(lending.price() == 2000e18, "Use fresh V2 price");
        (uint256 collateral, uint256 debt) = lending.positions(user);
        require(collateral == 0.001 ether && debt == 1e18, "Unexpected demo position");
        require(callback.action() != RetiveCallbackV2.Action.Off, "Spending disabled");
        if (callback.action() == RetiveCallbackV2.Action.TopUp) {
            require(callback.collateralReserve().reserve() >= callback.topUpAmount(), "Fund ETH reserve");
        } else {
            require(callback.reserve() >= callback.repayAmount(), "Fund token reserve");
        }
        require(IPayable(payable(PROXY)).debt(address(callback)) == 0, "Callback fee debt");
        require(address(callback).balance > 0, "Fund callback gas");
        _start(BASE);
        lending.simulatePriceDrop(user, 1625e18);
        vm.stopBroadcast();
    }

    function _setAction(RetiveCallbackV2.Action action) internal {
        RetiveCallbackV2 callback = _callback();
        _start(BASE);
        callback.setAction(action);
        vm.stopBroadcast();
    }

    function _callback() internal view returns (RetiveCallbackV2 callback) {
        require(block.chainid == BASE, "Wrong chain");
        callback = RetiveCallbackV2(payable(vm.envAddress("V2_CALLBACK_ADDRESS")));
        require(address(callback.lending()) == _lendingAddress(), "Lending mismatch");
        require(callback.protectedUser() == vm.envAddress("DEPLOYER_ADDRESS"), "User mismatch");
        require(callback._CALLBACK_SENDER() == vm.envAddress("V2_REACTIVE_ADDRESS"), "Reactive mismatch");
        require(address(callback._SERVICE_PROVIDER()) == PROXY, "Proxy mismatch");
    }

    function _lendingAddress() internal view returns (address lending) {
        lending = vm.envAddress("V2_LENDING_ADDRESS");
        require(lending != address(0) && lending != V1_LENDING, "Use isolated V2 lending");
    }

    function _start(uint256 expectedChain) internal {
        require(block.chainid == expectedChain, "Wrong chain");
        vm.startBroadcast(vm.envAddress("DEPLOYER_ADDRESS"));
    }
}
