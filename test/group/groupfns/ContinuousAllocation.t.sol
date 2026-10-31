// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ContinuousAllocation } from "../../../src/core/group/groupfns/ContinuousAllocation.sol";
import { WAD } from "../../../src/libraries/Constants.sol";
import { Test } from "forge-std/Test.sol";

/// @notice H-08: the directional delta must be scaled by total relevant mass, so a mostly-irrelevant
/// prediction is dampened instead of moving the index as hard as a fully-relevant one with the same
/// conditional split. A fully-irrelevant prediction (predSum == 0) applies decay only, never reverts.
contract ContinuousAllocationTest is Test {
    uint256 internal constant _SIGMA_BASE = 0.01e18;
    uint256 internal constant _SCALE_FACTOR = 1e18;

    /// @dev baseline [irrelevant=0.8, A=0.1, B=0.1] => conditional baseline [0.5, 0.5]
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

    /// @dev Same conditional 70/30 split, but second prediction is ~99% irrelevant: it must move the
    /// index by exactly the relevant-mass ratio (0.01) of the fully-relevant prediction's move.
    function test_LowRelevanceMass_IsDampened() public {
        ContinuousAllocation ca = _newNoDecay();

        int256[] memory full = ca.zSpaceIndices(_z(0, 0), _pred(0, 0.7e18, 0.3e18)); // predSum = 1.0
        int256[] memory faint = ca.zSpaceIndices(_z(0, 0), _pred(0.99e18, 0.007e18, 0.003e18)); // predSum = 0.01

        // faint move is 1/100th of the full move (relevant mass ratio 0.01 / 1.0)
        assertEq(full[0], faint[0] * 100);
        assertEq(full[1], faint[1] * 100);

        // and strictly smaller in magnitude
        assertLt(faint[0], full[0]);
        assertGt(faint[1], full[1]); // both negative; faint is closer to zero
    }

    /// @dev When the prediction's conditional split equals the baseline split, delta is zero.
    function test_BaselineNeutralPrediction_NoMovement() public {
        ContinuousAllocation ca = _newNoDecay();

        // relevant split 0.3 / 0.3 == baseline 0.5 / 0.5
        int256[] memory result = ca.zSpaceIndices(_z(5e18, -3e18), _pred(0.4e18, 0.3e18, 0.3e18));

        assertEq(result[0], 5e18);
        assertEq(result[1], -3e18);
    }

    function test_FullyIrrelevantPrediction_DecayOnly_NoRevert() public {
        ContinuousAllocation noDecay = _newNoDecay();

        // predSum == 0; with DECAY == WAD the z-indices are unchanged and it must not revert
        int256[] memory unchanged = noDecay.zSpaceIndices(_z(7e18, -2e18), _pred(WAD, 0, 0));
        assertEq(unchanged[0], 7e18);
        assertEq(unchanged[1], -2e18);

        // with DECAY < WAD only the decay is applied (no directional delta)
        ContinuousAllocation halfDecay = new ContinuousAllocation(_classProbs(), _SIGMA_BASE, _SCALE_FACTOR, 0.5e18);
        int256[] memory decayed = halfDecay.zSpaceIndices(_z(8e18, -4e18), _pred(WAD, 0, 0));
        assertEq(decayed[0], 4e18);
        assertEq(decayed[1], -2e18);
    }
}
