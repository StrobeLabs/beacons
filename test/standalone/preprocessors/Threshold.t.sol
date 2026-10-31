// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Threshold } from "../../../src/core/standalone/preprocessors/Threshold.sol";
import { IPreprocessor } from "../../../src/interfaces/IPreprocessor.sol";
import { WAD } from "../../../src/libraries/Constants.sol";
import { Test } from "forge-std/Test.sol";

contract ThresholdTest is Test {
    uint256 public constant MAX_MEASUREMENT_SCALE = type(uint256).max / WAD;
    uint256 public constant MAX_DYNAMIC_ARRAY_LENGTH = 1000;

    function testFuzz_calcPrediction(uint256 measurementScale, uint256 threshold, uint256 measurement) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        Threshold preprocessor = new Threshold(measurementScale, threshold);

        uint256[] memory measurements = new uint256[](1);
        measurements[0] = measurement;

        uint256 prediction = preprocessor.calcPrediction(measurements);
        uint256 expectedPrediction = measurement > threshold ? WAD : 0;
        assertEq(prediction, expectedPrediction);
    }

    function testFuzz_InvalidMeasurementScale_Zero(uint256 threshold) public {
        vm.expectRevert(IPreprocessor.InvalidMeasurementScale.selector);
        new Threshold(0, threshold);
    }

    function testFuzz_InvalidMeasurementScale_TooLarge(uint256 measurementScale, uint256 threshold) public {
        measurementScale = bound(measurementScale, MAX_MEASUREMENT_SCALE + 1, type(uint256).max);
        vm.expectRevert(IPreprocessor.InvalidMeasurementScale.selector);
        new Threshold(measurementScale, threshold);
    }

    function testFuzz_InvalidMeasurementLength(uint256 measurementScale, uint256 threshold, uint256 mCount) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        Threshold preprocessor = new Threshold(measurementScale, threshold);

        mCount = bound(mCount, 0, MAX_DYNAMIC_ARRAY_LENGTH);
        vm.assume(mCount != 1);
        uint256[] memory measurements = new uint256[](mCount);

        vm.expectRevert(IPreprocessor.InvalidMeasurementLength.selector);
        preprocessor.calcPrediction(measurements);
    }
}
