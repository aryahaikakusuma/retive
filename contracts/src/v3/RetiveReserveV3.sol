// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {V3Market, IERC20V3, IAavePoolV3, V3Token} from "./AaveV3.sol";

/// @notice One token per vault. Native ETH (callback fees) never shares protection custody.
contract RetiveReserveV3 {
    address public immutable token;
    address public immutable callback;
    mapping(address => uint256) public reserveBalance;
    bool private entered;

    event ReserveFunded(address indexed owner, uint256 amount);
    event ReserveWithdrawn(address indexed owner, uint256 amount);
    event ReserveSpent(address indexed owner, uint256 amount);

    constructor(address token_) {
        require(token_ == V3Market.WETH || token_ == V3Market.USDC, "Unsupported asset");
        token = token_;
        callback = msg.sender;
    }

    modifier nonReentrant() {
        require(!entered, "Reentrant call");
        entered = true;
        _;
        entered = false;
    }

    function fund(uint256 amount) external nonReentrant {
        require(amount != 0, "Zero funding");
        uint256 beforeBalance = IERC20V3(token).balanceOf(address(this));
        V3Token.callOptionalReturn(
            token, abi.encodeCall(IERC20V3.transferFrom, (msg.sender, address(this), amount))
        );
        require(IERC20V3(token).balanceOf(address(this)) - beforeBalance == amount, "Transfer mismatch");
        reserveBalance[msg.sender] += amount;
        emit ReserveFunded(msg.sender, amount);
    }

    /// @notice Only the unspent balance is withdrawable; aToken collateral/debt reduction is not held here.
    function withdraw(uint256 amount) external nonReentrant {
        require(amount > 0 && amount <= reserveBalance[msg.sender], "Invalid withdrawal");
        reserveBalance[msg.sender] -= amount;
        V3Token.callOptionalReturn(token, abi.encodeCall(IERC20V3.transfer, (msg.sender, amount)));
        emit ReserveWithdrawn(msg.sender, amount);
    }

    function execute(address position, uint256 amount) external nonReentrant returns (uint256 actual) {
        require(msg.sender == callback, "Only callback");
        require(
            amount > 0 && amount < type(uint256).max && amount <= reserveBalance[position], "Invalid amount"
        );
        uint256 beforeBalance = IERC20V3(token).balanceOf(address(this));
        // No standing approval, including between successful callbacks.
        V3Token.callOptionalReturn(token, abi.encodeCall(IERC20V3.approve, (V3Market.POOL, amount)));
        if (token == V3Market.USDC) {
            actual = IAavePoolV3(V3Market.POOL).repay(token, amount, 2, position);
        } else {
            IAavePoolV3(V3Market.POOL).supply(token, amount, position, 0);
            actual = amount;
        }
        V3Token.callOptionalReturn(token, abi.encodeCall(IERC20V3.approve, (V3Market.POOL, 0)));
        require(
            actual <= amount && beforeBalance - IERC20V3(token).balanceOf(address(this)) == actual,
            "Spend mismatch"
        );
        reserveBalance[position] -= actual;
        emit ReserveSpent(position, actual);
    }
}
