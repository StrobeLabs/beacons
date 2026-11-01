// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";

import { GMNormalize } from "../../../src/core/group/transforms/GMNormalize.sol";
import { Q96 } from "../../../src/libraries/Constants.sol";
import { Test } from "forge-std/Test.sol";

/// @notice The geometric mean stays at the configured scale even when a centered value exceeds the exponent limit.
contract GMNormalizeTest is Test {
    using FixedPointMathLib for uint256;

    uint256 internal constant _INDEX_SCALE = Q96;

    GMNormalize internal gm;

    function setUp() public {
        gm = new GMNormalize(_INDEX_SCALE);
    }

    function _z(int256 a, int256 b, int256 c) internal pure returns (int256[] memory z) {
        z = new int256[](3);
        (z[0], z[1], z[2]) = (a, b, c);
    }

    /// @dev The sum of the normalized logarithms is zero when the geometric mean equals _INDEX_SCALE.
    function _lnSum(uint256[] memory indices) internal pure returns (int256 lnSum) {
        for (uint256 i = 0; i < indices.length; i++) {
            lnSum += FixedPointMathLib.lnWad(int256(indices[i].divWad(_INDEX_SCALE)));
        }
    }

    function test_ToIndices_PreservesGeometricMean_WhenSpreadExceedsClampRange() public view {
        // The inputs sum to zero, and the first has magnitude 30e18, above the 20e18 exponent limit.
        uint256[] memory indices = gm.toIndices(_z(-30e18, 10e18, 20e18));

        // Clamping only the first value would leave a log sum of about 10e18.
        assertApproxEqAbs(_lnSum(indices), 0, 1e13);

        assertLt(indices[0], indices[1]);
        assertLt(indices[1], indices[2]);
    }

    function test_ToIndices_PreservesGeometricMean_WithinClampRange() public view {
        uint256[] memory indices = gm.toIndices(_z(-2e18, 0, 2e18));
        assertApproxEqAbs(_lnSum(indices), 0, 1e13);
    }

    function test_ToIndices_SingleElement_ReturnsIndexScale() public view {
        int256[] memory z = new int256[](1);
        z[0] = 12_345;
        uint256[] memory indices = gm.toIndices(z);
        assertEq(indices[0], _INDEX_SCALE);
    }
}
