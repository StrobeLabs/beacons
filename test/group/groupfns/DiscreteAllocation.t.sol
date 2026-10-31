// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";

import { DiscreteAllocation } from "../../../src/core/group/groupfns/DiscreteAllocation.sol";
import { WAD } from "../../../src/libraries/Constants.sol";
import { Test } from "forge-std/Test.sol";

/// @notice H-12: the winner's update magnitude must inverse-weight by the class's own unconditional
/// baseline probability only -- NOT also divide by the relevant mass (probSum).
contract DiscreteAllocationTest is Test {
    using FixedPointMathLib for uint256;

    // Small enough that the rarest class's update magnitude (scaledSigmaBase / classProb) stays under
    // the _MAX_UPDATE_MAGNITUDE fairness cap: 0.0005 / 0.05 = 0.01 < 0.02.
    uint256 internal constant _SIGMA_BASE = 0.0005e18;
    uint256 internal constant _SCALE_FACTOR = 1e18;
    uint256 internal constant _NO_DECAY = WAD;

    function _classProbs(uint256 irrelevant, uint256 a, uint256 b) internal pure returns (uint256[] memory p) {
        p = new uint256[](3);
        (p[0], p[1], p[2]) = (irrelevant, a, b);
    }

    function test_UpdateMagnitude_InverseWeightsByBaselineOnly() public {
        // [irrelevant=0.8, A=0.15, B=0.05]
        uint256[] memory classProbs = _classProbs(0.8e18, 0.15e18, 0.05e18);
        DiscreteAllocation da = new DiscreteAllocation(classProbs, _SIGMA_BASE, _SCALE_FACTOR, _NO_DECAY);

        uint256 scaledSigmaBase = _SIGMA_BASE.mulWad(_SCALE_FACTOR);
        // magnitude = scaledSigmaBase / classProb, with NO extra /probSum
        assertEq(da.updateMagnitudes(0), scaledSigmaBase.divWad(classProbs[1]));
        assertEq(da.updateMagnitudes(1), scaledSigmaBase.divWad(classProbs[2]));

        // B is rarer than A, so it must receive the larger movement
        assertGt(da.updateMagnitudes(1), da.updateMagnitudes(0));
    }

    /// @dev Core of H-12: a class's magnitude must depend only on its own baseline probability,
    /// not on how much irrelevant mass the rest of the distribution carries.
    function test_UpdateMagnitude_IndependentOfIrrelevantMass() public {
        // class A holds baseline 0.15 in both, but the irrelevant mass differs (0.8 vs 0.5)
        DiscreteAllocation lowIrrelevant =
            new DiscreteAllocation(_classProbs(0.5e18, 0.15e18, 0.35e18), _SIGMA_BASE, _SCALE_FACTOR, _NO_DECAY);
        DiscreteAllocation highIrrelevant =
            new DiscreteAllocation(_classProbs(0.8e18, 0.15e18, 0.05e18), _SIGMA_BASE, _SCALE_FACTOR, _NO_DECAY);

        // same baseline prob for A => identical magnitude regardless of relevant mass
        assertEq(lowIrrelevant.updateMagnitudes(0), highIrrelevant.updateMagnitudes(0));
    }

    /// @dev The fairness cap: a config whose largest per-update magnitude (scaledSigmaBase / rarest classProb)
    /// exceeds _MAX_UPDATE_MAGNITUDE is rejected at construction, since it would leave a non-negligible
    /// structural allocation drift. Here sigmaBase 0.01 / classProb 0.05 = 0.2 >> 0.02.
    function test_Constructor_RevertsWhenUpdateMagnitudeExceedsCap() public {
        uint256[] memory classProbs = _classProbs(0.8e18, 0.15e18, 0.05e18);
        vm.expectRevert(DiscreteAllocation.UpdateMagnitudeTooLarge.selector);
        new DiscreteAllocation(classProbs, 0.01e18, _SCALE_FACTOR, _NO_DECAY);
    }

    function test_ZSpaceIndices_WinnerBumpedByItsMagnitude() public {
        uint256[] memory classProbs = _classProbs(0.8e18, 0.15e18, 0.05e18);
        DiscreteAllocation da = new DiscreteAllocation(classProbs, _SIGMA_BASE, _SCALE_FACTOR, _NO_DECAY);

        // prediction: class A (index 1) wins
        uint256[] memory prediction = new uint256[](3);
        (prediction[0], prediction[1], prediction[2]) = (0.1e18, 0.6e18, 0.3e18);

        int256[] memory z = new int256[](2);
        int256[] memory result = da.zSpaceIndices(z, prediction);

        assertEq(result[0], int256(da.updateMagnitudes(0)));
        assertEq(result[1], int256(0));
    }

    /// @dev M-14: an irrelevant winner with DECAY == WAD is a true no-op (no revert, z unchanged).
    function test_ZSpaceIndices_IrrelevantWinner_NoOpWhenNoDecay() public {
        DiscreteAllocation da =
            new DiscreteAllocation(_classProbs(0.8e18, 0.15e18, 0.05e18), _SIGMA_BASE, _SCALE_FACTOR, _NO_DECAY);

        // irrelevant class (index 0) is highest
        uint256[] memory prediction = new uint256[](3);
        (prediction[0], prediction[1], prediction[2]) = (0.6e18, 0.3e18, 0.1e18);

        int256[] memory z = new int256[](2);
        (z[0], z[1]) = (int256(5e18), int256(-3e18));
        int256[] memory result = da.zSpaceIndices(z, prediction);

        assertEq(result[0], 5e18);
        assertEq(result[1], -3e18);
    }

    /// @dev M-14: an irrelevant winner with DECAY < WAD decays latent state only (no winner bump, no revert).
    function test_ZSpaceIndices_IrrelevantWinner_DecayOnly() public {
        DiscreteAllocation da =
            new DiscreteAllocation(_classProbs(0.8e18, 0.15e18, 0.05e18), _SIGMA_BASE, _SCALE_FACTOR, 0.5e18);

        uint256[] memory prediction = new uint256[](3);
        (prediction[0], prediction[1], prediction[2]) = (0.6e18, 0.3e18, 0.1e18);

        int256[] memory z = new int256[](2);
        (z[0], z[1]) = (int256(8e18), int256(-4e18));
        int256[] memory result = da.zSpaceIndices(z, prediction);

        // decay 0.5 applied to each, no winner increment
        assertEq(result[0], 4e18);
        assertEq(result[1], -2e18);
    }
}
