// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";

import { DiscreteAllocation } from "../../../src/core/group/groupfns/DiscreteAllocation.sol";
import { WAD } from "../../../src/libraries/Constants.sol";
import { Test } from "forge-std/Test.sol";

/// @notice The winner's increment depends on its unconditional baseline probability.
contract DiscreteAllocationTest is Test {
    using FixedPointMathLib for uint256;

    // The rarest class receives an increment of 0.0005 / 0.05 = 0.01, below the 0.02 cap.
    uint256 internal constant _SIGMA_BASE = 0.0005e18;
    uint256 internal constant _SCALE_FACTOR = 1e18;
    uint256 internal constant _NO_DECAY = WAD;

    function _classProbs(uint256 irrelevant, uint256 a, uint256 b) internal pure returns (uint256[] memory p) {
        p = new uint256[](3);
        (p[0], p[1], p[2]) = (irrelevant, a, b);
    }

    function test_UpdateMagnitude_InverseWeightsByBaselineOnly() public {
        uint256[] memory classProbs = _classProbs(0.8e18, 0.15e18, 0.05e18);
        DiscreteAllocation da = new DiscreteAllocation(classProbs, _SIGMA_BASE, _SCALE_FACTOR, _NO_DECAY);

        uint256 scaledSigmaBase = _SIGMA_BASE.mulWad(_SCALE_FACTOR);
        // Divide by the winner's share of all classes.
        assertEq(da.updateMagnitudes(0), scaledSigmaBase.divWad(classProbs[1]));
        assertEq(da.updateMagnitudes(1), scaledSigmaBase.divWad(classProbs[2]));

        // B wins less often, so its increment is larger.
        assertGt(da.updateMagnitudes(1), da.updateMagnitudes(0));
    }

    /// @dev Changing the irrelevant class's share leaves A's increment unchanged when A keeps the same share.
    function test_UpdateMagnitude_IndependentOfIrrelevantMass() public {
        // A has probability 0.15 in both distributions.
        DiscreteAllocation lowIrrelevant =
            new DiscreteAllocation(_classProbs(0.5e18, 0.15e18, 0.35e18), _SIGMA_BASE, _SCALE_FACTOR, _NO_DECAY);
        DiscreteAllocation highIrrelevant =
            new DiscreteAllocation(_classProbs(0.8e18, 0.15e18, 0.05e18), _SIGMA_BASE, _SCALE_FACTOR, _NO_DECAY);

        assertEq(lowIrrelevant.updateMagnitudes(0), highIrrelevant.updateMagnitudes(0));
    }

    /// @dev At volatility 0.01, the rarest class would move by 0.01 / 0.05 = 0.2, above the 0.02 cap.
    function test_Constructor_RevertsWhenUpdateMagnitudeExceedsCap() public {
        uint256[] memory classProbs = _classProbs(0.8e18, 0.15e18, 0.05e18);
        vm.expectRevert(DiscreteAllocation.UpdateMagnitudeTooLarge.selector);
        new DiscreteAllocation(classProbs, 0.01e18, _SCALE_FACTOR, _NO_DECAY);
    }

    function test_ZSpaceIndices_WinnerBumpedByItsMagnitude() public {
        uint256[] memory classProbs = _classProbs(0.8e18, 0.15e18, 0.05e18);
        DiscreteAllocation da = new DiscreteAllocation(classProbs, _SIGMA_BASE, _SCALE_FACTOR, _NO_DECAY);

        // Class A has the highest score.
        uint256[] memory prediction = new uint256[](3);
        (prediction[0], prediction[1], prediction[2]) = (0.1e18, 0.6e18, 0.3e18);

        int256[] memory z = new int256[](2);
        int256[] memory result = da.zSpaceIndices(z, prediction);

        assertEq(result[0], int256(da.updateMagnitudes(0)));
        assertEq(result[1], int256(0));
    }

    /// @dev An irrelevant winner leaves both indices unchanged at full retention.
    function test_ZSpaceIndices_IrrelevantWinner_NoOpWhenNoDecay() public {
        DiscreteAllocation da =
            new DiscreteAllocation(_classProbs(0.8e18, 0.15e18, 0.05e18), _SIGMA_BASE, _SCALE_FACTOR, _NO_DECAY);

        uint256[] memory prediction = new uint256[](3);
        (prediction[0], prediction[1], prediction[2]) = (0.6e18, 0.3e18, 0.1e18);

        int256[] memory z = new int256[](2);
        (z[0], z[1]) = (int256(5e18), int256(-3e18));
        int256[] memory result = da.zSpaceIndices(z, prediction);

        assertEq(result[0], 5e18);
        assertEq(result[1], -3e18);
    }

    /// @dev An irrelevant winner applies only decay.
    function test_ZSpaceIndices_IrrelevantWinner_DecayOnly() public {
        DiscreteAllocation da =
            new DiscreteAllocation(_classProbs(0.8e18, 0.15e18, 0.05e18), _SIGMA_BASE, _SCALE_FACTOR, 0.5e18);

        uint256[] memory prediction = new uint256[](3);
        (prediction[0], prediction[1], prediction[2]) = (0.6e18, 0.3e18, 0.1e18);

        int256[] memory z = new int256[](2);
        (z[0], z[1]) = (int256(8e18), int256(-4e18));
        int256[] memory result = da.zSpaceIndices(z, prediction);

        assertEq(result[0], 4e18);
        assertEq(result[1], -2e18);
    }
}
