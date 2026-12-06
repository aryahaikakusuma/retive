// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

/// @notice Phase 1 is deliberately pinned to one market and two assets. No feed address is pinned.
library V3Market {
    uint256 internal constant BASE = 84532;
    uint256 internal constant LASNA = 5318007;
    uint256 internal constant MAX_POLICIES = 10;
    address internal constant SYSTEM = 0x8888888888888888888888888888888888888888;
    address internal constant PROXY = 0x476F44b11F5C942c58f4c8E3d0300E5710743585;
    address internal constant PROVIDER = 0xE4C23309117Aa30342BFaae6c95c6478e0A4Ad00;
    address internal constant POOL = 0x8bAB6d1b75f19e9eD9fCe8b9BD338844fF79aE27;
    address internal constant ORACLE = 0x943b0dE18d4abf4eF02A85912F8fc07684C141dF;
    address internal constant DATA = 0xBc9f5b7E248451CdD7cA54e717a2BFe1F32b566b;
    address internal constant WETH = 0x4200000000000000000000000000000000000006;
    address internal constant USDC = 0xba50Cd2A20f6DA35D788639E581bca8d0B5d4D5f;
}

interface IERC20V3 {
    function balanceOf(address) external view returns (uint256);
    function allowance(address, address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
    function transferFrom(address, address, uint256) external returns (bool);
    function decimals() external view returns (uint8);
}

interface IAavePoolV3 {
    function getUserAccountData(address user)
        external
        view
        returns (uint256, uint256, uint256, uint256, uint256, uint256);
    function getUserEMode(address user) external view returns (uint256);
    function repay(address asset, uint256 amount, uint256 rateMode, address onBehalfOf)
        external
        returns (uint256);
    function supply(address asset, uint256 amount, address onBehalfOf, uint16 referralCode) external;
}

interface IAaveProviderV3 {
    function getPool() external view returns (address);
    function getPriceOracle() external view returns (address);
}

interface IAaveOracleV3 {
    function getSourceOfAsset(address asset) external view returns (address);
    function getAssetPrice(address asset) external view returns (uint256);
    function BASE_CURRENCY_UNIT() external view returns (uint256);
}

interface IAaveDataV3 {
    function getReserveTokensAddresses(address asset) external view returns (address, address, address);
    function getReserveConfigurationData(address asset)
        external
        view
        returns (uint256, uint256, uint256, uint256, uint256, bool, bool, bool, bool, bool);
    function getUserReserveData(address asset, address user)
        external
        view
        returns (uint256, uint256, uint256, uint256, uint256, uint256, uint256, uint40, bool);
}

interface IPriceFeedV3 {
    function decimals() external view returns (uint8);
    function latestRoundData() external view returns (uint80, int256, uint256, uint256, uint80);
}

/// @dev Full-precision mulDiv, adapted from OpenZeppelin Math (MIT), using the Remco Bloemen algorithm.
library V3Math {
    function mulDiv(uint256 x, uint256 y, uint256 denominator) internal pure returns (uint256) {
        (uint256 low, uint256 high) = _product(x, y);
        return _divide(low, high, denominator, mulmod(x, y, denominator));
    }

    /// @notice min(max(ceil(x*y/d) - subtract, 0), limit), without materializing an unbounded quotient.
    /// Compare 512-bit products against the spending bound BEFORE division or round-up can overflow.
    function upTo(uint256 x, uint256 y, uint256 d, uint256 subtract, uint256 limit)
        internal
        pure
        returns (uint256)
    {
        require(d != 0, "Zero denominator");
        if (limit == 0) return 0;
        (uint256 low, uint256 high) = _product(x, y);
        {
            (uint256 subLow, uint256 subHigh) = _product(subtract, d);
            if (high < subHigh || (high == subHigh && low <= subLow)) return 0;
            unchecked {
                high = high - subHigh - (low < subLow ? 1 : 0);
                low -= subLow;
            }
        }
        {
            (uint256 capLow, uint256 capHigh) = _product(limit, d);
            if (high > capHigh || (high == capHigh && low >= capLow)) return limit;
        }
        // subtract*d has zero remainder. The comparison above guarantees a representable result.
        uint256 remainder = mulmod(x, y, d);
        return _divide(low, high, d, remainder) + (remainder == 0 ? 0 : 1);
    }

    function _product(uint256 x, uint256 y) private pure returns (uint256 low, uint256 high) {
        assembly ("memory-safe") {
            let mm := mulmod(x, y, not(0))
            low := mul(x, y)
            high := sub(sub(mm, low), lt(mm, low))
        }
    }

    function _divide(uint256 low, uint256 high, uint256 denominator, uint256 remainder)
        private
        pure
        returns (uint256 result)
    {
        unchecked {
            if (high == 0) return low / denominator;
            require(denominator > high, "Math overflow");
            assembly ("memory-safe") {
                high := sub(high, gt(remainder, low))
                low := sub(low, remainder)
            }
            uint256 twos = denominator & (0 - denominator);
            assembly ("memory-safe") {
                denominator := div(denominator, twos)
                low := div(low, twos)
                twos := add(div(sub(0, twos), twos), 1)
            }
            low |= high * twos;
            uint256 inverse = (3 * denominator) ^ 2;
            inverse *= 2 - denominator * inverse;
            inverse *= 2 - denominator * inverse;
            inverse *= 2 - denominator * inverse;
            inverse *= 2 - denominator * inverse;
            inverse *= 2 - denominator * inverse;
            inverse *= 2 - denominator * inverse;
            result = low * inverse;
        }
    }

    function up(uint256 x, uint256 y, uint256 d) internal pure returns (uint256) {
        return mulDiv(x, y, d) + (mulmod(x, y, d) == 0 ? 0 : 1);
    }

    function min(uint256 a, uint256 b) internal pure returns (uint256) {
        return a < b ? a : b;
    }
}

library V3Token {
    function callOptionalReturn(address token, bytes memory data) internal {
        (bool ok, bytes memory result) = token.call(data);
        require(ok && (result.length == 0 || abi.decode(result, (bool))), "Token call failed");
    }
}
