// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";

import { TernaryToBinary } from "../../../src/core/standalone/preprocessors/TernaryToBinary.sol";
import { IPreprocessor } from "../../../src/interfaces/IPreprocessor.sol";
import { WAD } from "../../../src/libraries/Constants.sol";
import { Test } from "forge-std/Test.sol";

contract TernaryToBinaryTest is Test {
    using FixedPointMathLib for uint256;

    uint256 public constant MAX_MEASUREMENT_SCALE = type(uint256).max / WAD;
    uint256 public constant MAX_MEASUREMENT = type(uint256).max / WAD;
    uint256 public constant MAX_DYNAMIC_ARRAY_LENGTH = 1000;

    function testFuzz_calcPrediction(
        uint256 measurementScale,
        uint256 threshold,
        uint256 m0,
        uint256 m1,
        uint256 m2
    )
        public
    {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        threshold = bound(threshold, 0, measurementScale);
        TernaryToBinary preprocessor = new TernaryToBinary(measurementScale, threshold);

        m0 = bound(m0, 0, measurementScale);
        m1 = bound(m1, 0, measurementScale);
        m2 = bound(m2, 0, measurementScale);
        vm.assume(m1 + m2 != 0);

        uint256[] memory measurements = new uint256[](3);
        (measurements[0], measurements[1], measurements[2]) = (m0, m1, m2);

        uint256 rel = m1 + m2;
        // relevant iff rel > irr + threshold; otherwise (including ties) irrelevant
        bool isIrrelevant = rel <= m0 + threshold;
        uint256 expectedPrediction = m1.divWad(rel);

        if (isIrrelevant) vm.expectRevert(IPreprocessor.IrrelevantClassification.selector);
        uint256 prediction = preprocessor.calcPrediction(measurements);
        if (!isIrrelevant) assertEq(prediction, expectedPrediction);
    }

    function testFuzz_InvalidMeasurementScale_Zero(uint256 threshold) public {
        vm.expectRevert(IPreprocessor.InvalidMeasurementScale.selector);
        new TernaryToBinary(0, threshold);
    }

    function testFuzz_InvalidMeasurementScale_TooLarge(uint256 measurementScale, uint256 threshold) public {
        measurementScale = bound(measurementScale, MAX_MEASUREMENT_SCALE + 1, type(uint256).max);
        threshold = bound(threshold, 0, measurementScale);

        vm.expectRevert(IPreprocessor.InvalidMeasurementScale.selector);
        new TernaryToBinary(measurementScale, threshold);
    }

    function testFuzz_InvalidThreshold(uint256 measurementScale, uint256 threshold) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        threshold = bound(threshold, measurementScale + 1, type(uint256).max);

        vm.expectRevert(TernaryToBinary.InvalidThreshold.selector);
        new TernaryToBinary(measurementScale, threshold);
    }

    function testFuzz_InvalidMeasurementLength(uint256 measurementScale, uint256 threshold, uint256 mCount) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        threshold = bound(threshold, 0, measurementScale);
        TernaryToBinary preprocessor = new TernaryToBinary(measurementScale, threshold);

        mCount = bound(mCount, 0, MAX_DYNAMIC_ARRAY_LENGTH);
        vm.assume(mCount != 3);
        uint256[] memory measurements = new uint256[](mCount);

        vm.expectRevert(IPreprocessor.InvalidMeasurementLength.selector);
        preprocessor.calcPrediction(measurements);
    }

    function testFuzz_InvalidMeasurement(
        uint256 measurementScale,
        uint256 threshold,
        uint256 m0,
        uint256 m1,
        uint256 m2,
        uint256 invalidMeasurement
    )
        public
    {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        threshold = bound(threshold, 0, measurementScale);
        TernaryToBinary preprocessor = new TernaryToBinary(measurementScale, threshold);

        m0 = bound(m0, 0, measurementScale);
        m1 = bound(m1, 0, measurementScale);
        m2 = bound(m2, 0, measurementScale);

        invalidMeasurement = bound(invalidMeasurement, 0, 2);
        if (invalidMeasurement == 0) m0 = bound(m0, measurementScale + 1, type(uint256).max);
        if (invalidMeasurement == 1) m1 = bound(m1, measurementScale + 1, type(uint256).max);
        if (invalidMeasurement == 2) m2 = bound(m2, measurementScale + 1, type(uint256).max);

        uint256[] memory measurements = new uint256[](3);
        (measurements[0], measurements[1], measurements[2]) = (m0, m1, m2);

        vm.expectRevert(IPreprocessor.InvalidMeasurement.selector);
        preprocessor.calcPrediction(measurements);
    }

    function testFuzz_ZeroRelevantClassification(uint256 measurementScale, uint256 threshold) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        threshold = bound(threshold, 0, measurementScale);
        TernaryToBinary preprocessor = new TernaryToBinary(measurementScale, threshold);

        uint256[] memory measurements = new uint256[](3);
        measurements[0] = threshold > 0 ? bound(threshold, 0, threshold - 1) : 0;
        measurements[1] = 0;
        measurements[2] = 0;

        vm.expectRevert(TernaryToBinary.ZeroRelevantClassification.selector);
        preprocessor.calcPrediction(measurements);
    }

    /// @dev A tie (relevant mass == irrelevant mass, threshold 0) is irrelevant under the whitepaper margin.
    /// The pre-fix condition (irr > rel + threshold) wrongly accepted it.
    function test_calcPrediction_TieIsIrrelevant() public {
        TernaryToBinary preprocessor = new TernaryToBinary(WAD, 0);
        uint256[] memory m = new uint256[](3);
        (m[0], m[1], m[2]) = (0.4e18, 0.3e18, 0.1e18); // irr = 0.4, rel = 0.4 -> tie -> irrelevant
        vm.expectRevert(IPreprocessor.IrrelevantClassification.selector);
        preprocessor.calcPrediction(m);
    }

    /// @dev Raising the threshold must require MORE relevance (accept fewer), not fewer.
    function test_calcPrediction_ThresholdRequiresMoreRelevance() public {
        TernaryToBinary preprocessor = new TernaryToBinary(WAD, 0.1e18); // margin 0.1
        uint256[] memory m = new uint256[](3);

        // rel = 0.45 <= irr + margin (0.5) -> irrelevant
        (m[0], m[1], m[2]) = (0.4e18, 0.3e18, 0.15e18);
        vm.expectRevert(IPreprocessor.IrrelevantClassification.selector);
        preprocessor.calcPrediction(m);

        // rel = 0.55 > irr + margin (0.5) -> relevant
        (m[0], m[1], m[2]) = (0.4e18, 0.4e18, 0.15e18);
        assertEq(preprocessor.calcPrediction(m), uint256(0.4e18).divWad(0.55e18));
    }
}
