// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {V3Market, IERC20V3} from "../src/v3/AaveV3.sol";
import {RetivePolicyV3} from "../src/v3/RetivePolicyV3.sol";
import {RetiveReserveV3} from "../src/v3/RetiveReserveV3.sol";

contract V3MockToken {
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    uint8 public decimals;
    bool public failApproval;

    function configure(uint8 d, bool fail) external {
        decimals = d;
        failApproval = fail;
    }

    function mint(address to, uint256 amount) external {
        balanceOf[to] += amount;
    }

    function burn(address from, uint256 amount) external {
        balanceOf[from] -= amount;
    }

    function approve(address to, uint256 amount) external returns (bool) {
        if (failApproval) return false;
        allowance[msg.sender][to] = amount;
        return true;
    }

    function transfer(address to, uint256 amount) external returns (bool) {
        balanceOf[msg.sender] -= amount;
        balanceOf[to] += amount;
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        allowance[from][msg.sender] -= amount;
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        return true;
    }
}

contract V3MockPool {
    address public constant DEBT = 0xFB3e85601b7fEb3691bbb8779Ef0E1069E347204;

    struct Account {
        uint256 collateral;
        uint256 debt;
        uint256 eMode;
        bool enabled;
    }
    mapping(address => Account) public accounts;
    uint256 public exactAllowance;
    uint256 public lastRate;
    address public lastBeneficiary;
    bool public failAction;
    uint256 public repayLimit;

    function setAccount(address user, uint256 collateral, uint256 debt, uint256 eMode, bool enabled)
        external
    {
        accounts[user] = Account(collateral, debt, eMode, enabled);
        V3MockToken token = V3MockToken(DEBT);
        token.burn(user, token.balanceOf(user));
        token.mint(user, debt / 100);
    }

    function setActionFailure(bool fail, uint256 limit) external {
        failAction = fail;
        repayLimit = limit;
    }

    function getUserAccountData(address user)
        external
        view
        returns (uint256, uint256, uint256, uint256, uint256, uint256)
    {
        Account memory a = accounts[user];
        uint256 hf = a.debt == 0 ? type(uint256).max : a.collateral * 8500 / 10000 * 1e18 / a.debt;
        return (a.collateral, a.debt, 0, 8500, 8350, hf);
    }

    function getUserEMode(address user) external view returns (uint256) {
        return accounts[user].eMode;
    }

    function repay(address asset, uint256 amount, uint256 rate, address user)
        external
        returns (uint256 actual)
    {
        require(!failAction, "Aave action failed");
        require(asset == V3Market.USDC && rate == 2 && amount < type(uint256).max, "Bad repay");
        lastRate = rate;
        lastBeneficiary = user;
        exactAllowance = IERC20V3(asset).allowance(msg.sender, address(this));
        require(exactAllowance == amount, "Not exact approval");
        actual = amount < accounts[user].debt / 100 ? amount : accounts[user].debt / 100;
        if (repayLimit != 0 && actual > repayLimit) actual = repayLimit;
        require(IERC20V3(asset).transferFrom(msg.sender, address(this), actual), "Transfer failed");
        accounts[user].debt -= actual * 100;
        V3MockToken(DEBT).burn(user, actual);
    }

    function supply(address asset, uint256 amount, address user, uint16 referral) external {
        require(!failAction, "Aave action failed");
        require(asset == V3Market.WETH && referral == 0, "Bad supply");
        lastBeneficiary = user;
        exactAllowance = IERC20V3(asset).allowance(msg.sender, address(this));
        require(exactAllowance == amount, "Not exact approval");
        require(IERC20V3(asset).transferFrom(msg.sender, address(this), amount), "Transfer failed");
        accounts[user].collateral += amount * 2000e8 / 1e18;
    }
}

contract V3MockData {
    function getReserveTokensAddresses(address) external pure returns (address, address, address) {
        return (address(0xA), address(0), 0xFB3e85601b7fEb3691bbb8779Ef0E1069E347204);
    }

    function getReserveConfigurationData(address)
        external
        pure
        returns (uint256, uint256, uint256, uint256, uint256, bool, bool, bool, bool, bool)
    {
        return (18, 8350, 8500, 10300, 1000, true, true, false, true, false);
    }

    function getUserReserveData(address, address user)
        external
        view
        returns (uint256, uint256, uint256, uint256, uint256, uint256, uint256, uint40, bool)
    {
        (uint256 collateral,,, bool enabled) = V3MockPool(V3Market.POOL).accounts(user);
        return (collateral, 0, 0, 0, 0, 0, 0, 0, enabled);
    }
}

contract V3MockOracle {
    function getAssetPrice(address asset) external pure returns (uint256) {
        return asset == V3Market.WETH ? 2000e8 : 1e8;
    }
}

contract V3SmartPosition {
    function register(RetivePolicyV3 registry, uint8 action, uint256 threshold, uint256 target, uint256 cap)
        external
        returns (bytes32)
    {
        return registry.register(V3Market.POOL, action, threshold, target, cap);
    }

    function fund(RetiveReserveV3 reserve, uint256 amount) external {
        IERC20V3(reserve.token()).approve(address(reserve), amount);
        reserve.fund(amount);
    }
}
