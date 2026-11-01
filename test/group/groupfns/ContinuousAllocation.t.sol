// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ContinuousAllocation } from "../../../src/core/group/groupfns/ContinuousAllocation.sol";
import { WAD } from "../../../src/libraries/Constants.sol";
import { Test } from "forge-std/Test.sol";

/// @notice Relevant mass scales the directional change. A report with zero relevant mass only applies decay.
contract ContinuousAllocationTest is Test {
    uint256 internal constant _SIGMA_BASE = 0.01e18;
    uint256 internal constant _SCALE_FACTOR = 1e18;

    /// @dev The baseline assigns 0.8 to the irrelevant class and splits the remaining mass equally.
    function _classProbs() internal pure returns (uint256[] memory p) {
        p = new uint256[](3);
        (p[0], p[1], p[2]) = (0.8e18, 0.1e18, 0.1e18);
    }

    function _pred(uint256 irrelevant, uint256 a, uint256 b) internal pure returns (uint256[] memory p) {
        p = new uint256[](3);
        (p[0], p[1], p[2]) = (irrelevant, a, b);
    }

    function _z(int256 a, int256 b) internal pure returns (int256[] memory z) {
        z = new int256[](2);
        (z[0], z[1]) = (a, b);
    }

    function _newNoDecay() internal returns (ContinuousAllocation) {
        return new ContinuousAllocation(_classProbs(), _SIGMA_BASE, _SCALE_FACTOR, WAD);
    }

    /// @dev Both reports split relevant mass 70/30. The second has 1% relevant mass and moves each index 1% as far.
    function test_LowRelevanceMass_IsDampened() public {
        ContinuousAllocation ca = _newNoDecay();

        int256[] memory full = ca.zSpaceIndices(_z(0, 0), _pred(0, 0.7e18, 0.3e18)); // predSum = 1.0
        int256[] memory faint = ca.zSpaceIndices(_z(0, 0), _pred(0.99e18, 0.007e18, 0.003e18)); // predSum = 0.01

        // The second report has one hundredth of the relevant mass.
        assertEq(full[0], faint[0] * 100);
        assertEq(full[1], faint[1] * 100);

        assertLt(faint[0], full[0]);
        assertGt(faint[1], full[1]); // Both changes are negative.
    }

    /// @dev When the prediction's conditional split equals the baseline split, delta is zero.
    function test_BaselineNeutralPrediction_NoMovement() public {
        ContinuousAllocation ca = _newNoDecay();

        // Both relevant classes have score 0.3, matching the equal baseline split.
        int256[] memory result = ca.zSpaceIndices(_z(5e18, -3e18), _pred(0.4e18, 0.3e18, 0.3e18));

        assertEq(result[0], 5e18);
        assertEq(result[1], -3e18);
    }

    function test_FullyIrrelevantPrediction_DecayOnly_NoRevert() public {
        ContinuousAllocation noDecay = _newNoDecay();

        // With full retention, zero relevant mass leaves both indices unchanged.
        int256[] memory unchanged = noDecay.zSpaceIndices(_z(7e18, -2e18), _pred(WAD, 0, 0));
        assertEq(unchanged[0], 7e18);
        assertEq(unchanged[1], -2e18);

        // With partial retention, zero relevant mass only applies decay.
        ContinuousAllocation halfDecay = new ContinuousAllocation(_classProbs(), _SIGMA_BASE, _SCALE_FACTOR, 0.5e18);
        int256[] memory decayed = halfDecay.zSpaceIndices(_z(8e18, -4e18), _pred(WAD, 0, 0));
        assertEq(decayed[0], 4e18);
        assertEq(decayed[1], -2e18);
    }
}
