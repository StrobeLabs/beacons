// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {Argmax} from "../../../src/core/standalone/preprocessors/Argmax.sol";
import {IPreprocessor} from "../../../src/interfaces/IPreprocessor.sol";
import {WAD} from "../../../src/libraries/Constants.sol";
import {Test} from "forge-std/Test.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";

contract ArgmaxTest is Test {
    using FixedPointMathLib for uint256;

    uint256 public constant MAX_MEASUREMENT_SCALE = type(uint256).max / WAD;
    uint256 public constant MAX_MEASUREMENT = type(uint256).max / WAD;

    function testFuzz_calcPrediction(uint256 measurementScale, uint256 mCount) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        Argmax preprocessor = new Argmax(measurementScale);

        mCount = bound(mCount, 1, 100);
        uint256[] memory measurements = new uint256[](mCount);
        for (uint256 i; i < mCount; i++) {
            measurements[i] = vm.randomUint(0, MAX_MEASUREMENT);
        }

        uint256 prediction = preprocessor.calcPrediction(measurements);
        uint256 expectedPrediction;
        for (uint256 i; i < mCount; i++) {
            if (measurements[i] > expectedPrediction) expectedPrediction = measurements[i];
        }
        expectedPrediction = expectedPrediction.divWad(measurementScale);

        assertEq(prediction, expectedPrediction);
    }

    function test_InvalidMeasurementScale_Zero() public {
        vm.expectRevert(IPreprocessor.InvalidMeasurementScale.selector);
        new Argmax(0);
    }

    function testFuzz_InvalidMeasurementScale_TooLarge(uint256 measurementScale) public {
        measurementScale = bound(measurementScale, MAX_MEASUREMENT_SCALE + 1, type(uint256).max);
        vm.expectRevert(IPreprocessor.InvalidMeasurementScale.selector);
        new Argmax(measurementScale);
    }

    function testFuzz_InvalidMeasurementLength(uint256 measurementScale) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        Argmax preprocessor = new Argmax(measurementScale);

        uint256[] memory measurements = new uint256[](0);

        vm.expectRevert(IPreprocessor.InvalidMeasurementLength.selector);
        preprocessor.calcPrediction(measurements);
    }

    function testFuzz_InvalidMeasurement(uint256 measurementScale, uint256 measurement) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        Argmax preprocessor = new Argmax(measurementScale);

        measurement = bound(measurement, MAX_MEASUREMENT + 1, type(uint256).max);
        uint256[] memory measurements = new uint256[](1);
        measurements[0] = measurement;

        vm.expectRevert(IPreprocessor.InvalidMeasurement.selector);
        preprocessor.calcPrediction(measurements);
    }
}
