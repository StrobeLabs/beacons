// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {Threshold} from "../../../src/core/standalone/preprocessors/Threshold.sol";
import {IPreprocessor} from "../../../src/interfaces/IPreprocessor.sol";
import {WAD} from "../../../src/libraries/Constants.sol";
import {Test} from "forge-std/Test.sol";

contract ThresholdTest is Test {
    function testFuzz_calcPrediction(uint256 measurementScale, uint256 threshold, uint256 measurement) public {
        measurementScale = bound(measurementScale, 1, type(uint256).max);
        threshold = bound(threshold, 0, measurementScale);
        measurement = bound(measurement, 0, measurementScale);

        Threshold preprocessor = new Threshold(measurementScale, threshold);

        uint256[] memory measurements = new uint256[](1);
        measurements[0] = measurement;

        uint256 prediction = preprocessor.calcPrediction(measurements);
        uint256 expectedPrediction = measurement > threshold ? WAD : 0;
        assertEq(prediction, expectedPrediction);
    }

    function testFuzz_ThresholdTooLarge(uint256 measurementScale, uint256 threshold) public {
        measurementScale = bound(measurementScale, 1, type(uint256).max - 1);
        threshold = bound(threshold, measurementScale + 1, type(uint256).max);

        vm.expectRevert(Threshold.ThresholdTooLarge.selector);
        new Threshold(measurementScale, threshold);
    }

    function testFuzz_MeasurementTooLarge(uint256 measurementScale, uint256 threshold, uint256 measurement) public {
        measurementScale = bound(measurementScale, 1, type(uint256).max - 1);
        threshold = bound(threshold, 0, measurementScale);
        measurement = bound(measurement, measurementScale + 1, type(uint256).max);

        Threshold preprocessor = new Threshold(measurementScale, threshold);

        uint256[] memory measurements = new uint256[](1);
        measurements[0] = measurement;

        vm.expectRevert(Threshold.MeasurementTooLarge.selector);
        preprocessor.calcPrediction(measurements);
    }

    function testFuzz_InvalidMeasurementLength(uint256 measurementScale, uint256 threshold, uint256 measurement)
        public
    {
        measurementScale = bound(measurementScale, 1, type(uint256).max);
        threshold = bound(threshold, 0, measurementScale);
        measurement = bound(measurement, 0, measurementScale);

        Threshold preprocessor = new Threshold(measurementScale, threshold);

        uint256[] memory measurements = new uint256[](2);
        measurements[0] = measurement;

        vm.expectRevert(IPreprocessor.InvalidMeasurementLength.selector);
        preprocessor.calcPrediction(measurements);
    }
}
