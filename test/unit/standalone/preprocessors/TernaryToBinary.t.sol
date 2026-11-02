// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Test } from "forge-std/Test.sol";
import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";

import { TernaryToBinary } from "src/core/standalone/preprocessors/TernaryToBinary.sol";
import { IPreprocessor } from "src/interfaces/IPreprocessor.sol";
import { WAD } from "src/libraries/Constants.sol";

contract TernaryToBinaryTest is Test {
    using FixedPointMathLib for uint256;

    /// @dev A tie fails the strict relevance check even when the margin is zero.
    function test_calcPrediction_TieIsIrrelevant() public {
        TernaryToBinary preprocessor = new TernaryToBinary(WAD, 0);
        uint256[] memory m = new uint256[](3);
        (m[0], m[1], m[2]) = (0.4e18, 0.3e18, 0.1e18); // Both masses equal 0.4.
        vm.expectRevert(IPreprocessor.IrrelevantClassification.selector);
        preprocessor.calcPrediction(m);
    }

    /// @dev Raising the margin increases the relevant mass required to pass.
    function test_calcPrediction_ThresholdRequiresMoreRelevance() public {
        TernaryToBinary preprocessor = new TernaryToBinary(WAD, 0.1e18); // margin 0.1
        uint256[] memory m = new uint256[](3);

        // A relevant mass of 0.45 falls below the required 0.5.
        (m[0], m[1], m[2]) = (0.4e18, 0.3e18, 0.15e18);
        vm.expectRevert(IPreprocessor.IrrelevantClassification.selector);
        preprocessor.calcPrediction(m);

        // A relevant mass of 0.55 exceeds the required 0.5.
        (m[0], m[1], m[2]) = (0.4e18, 0.4e18, 0.15e18);
        assertEq(preprocessor.calcPrediction(m), uint256(0.4e18).divWad(0.55e18));
    }
}
