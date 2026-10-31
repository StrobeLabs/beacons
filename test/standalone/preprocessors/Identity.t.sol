// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";

import { Identity } from "../../../src/core/standalone/preprocessors/Identity.sol";
import { IPreprocessor } from "../../../src/interfaces/IPreprocessor.sol";
import { WAD } from "../../../src/libraries/Constants.sol";
import { Test } from "forge-std/Test.sol";

contract IdentityTest is Test {
    uint256 public constant MAX_MEASUREMENT = type(uint256).max / WAD;
    uint256 public constant MAX_MEASUREMENT_SCALE = type(uint256).max / WAD;
    uint256 public constant MAX_DYNAMIC_ARRAY_LENGTH = 1000;

    function testFuzz_calcPrediction(uint256 measurementScale, uint256 measurement) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        Identity preprocessor = new Identity(measurementScale);

        measurement = bound(measurement, 0, MAX_MEASUREMENT);
        uint256[] memory measurements = new uint256[](1);
        measurements[0] = measurement;

        uint256 prediction = preprocessor.calcPrediction(measurements);
        uint256 expectedPrediction = FixedPointMathLib.divWad(measurement, measurementScale);
        assertEq(prediction, expectedPrediction);
    }

    function test_InvalidMeasurementScale_Zero() public {
        vm.expectRevert(IPreprocessor.InvalidMeasurementScale.selector);
        new Identity(0);
    }

    function testFuzz_InvalidMeasurementScale_TooLarge(uint256 measurementScale) public {
        measurementScale = bound(measurementScale, MAX_MEASUREMENT_SCALE + 1, type(uint256).max);
        vm.expectRevert(IPreprocessor.InvalidMeasurementScale.selector);
        new Identity(measurementScale);
    }

    function testFuzz_InvalidMeasurementLength(uint256 measurementScale, uint256 mCount) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        Identity preprocessor = new Identity(measurementScale);

        mCount = bound(mCount, 0, MAX_DYNAMIC_ARRAY_LENGTH);
        vm.assume(mCount != 1);
        uint256[] memory measurements = new uint256[](mCount);

        vm.expectRevert(IPreprocessor.InvalidMeasurementLength.selector);
        preprocessor.calcPrediction(measurements);
    }

    function testFuzz_InvalidMeasurement(uint256 measurementScale, uint256 measurement) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        Identity preprocessor = new Identity(measurementScale);

        measurement = bound(measurement, MAX_MEASUREMENT + 1, type(uint256).max);
        uint256[] memory measurements = new uint256[](1);
        measurements[0] = measurement;

        vm.expectRevert(IPreprocessor.InvalidMeasurement.selector);
        preprocessor.calcPrediction(measurements);
    }
}
