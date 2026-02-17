// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {Identity} from "../../../src/core/standalone/preprocessors/Identity.sol";
import {IPreprocessor} from "../../../src/interfaces/IPreprocessor.sol";
import {WAD} from "../../../src/libraries/Constants.sol";
import {Test} from "forge-std/Test.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";

contract IdentityTest is Test {
    uint256 public constant MAX_MEASUREMENT_SCALE = type(uint256).max / WAD;

    function testFuzz_calcPrediction(uint256 measurementScale, uint256 measurement) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        measurement = bound(measurement, 0, measurementScale);

        Identity preprocessor = new Identity(measurementScale);

        uint256[] memory measurements = new uint256[](1);
        measurements[0] = measurement;

        uint256 prediction = preprocessor.calcPrediction(measurements);
        uint256 expectedPrediction = FixedPointMathLib.divWad(measurement, measurementScale);
        assertEq(prediction, expectedPrediction);
    }

    function test_ZeroMeasurementScale_TooSmall() public {
        vm.expectRevert(Identity.InvalidMeasurementScale.selector);
        new Identity(0);
    }

    function testFuzz_ZeroMeasurementScale_TooLarge(uint256 measurementScale) public {
        measurementScale = bound(measurementScale, MAX_MEASUREMENT_SCALE + 1, type(uint256).max);
        vm.expectRevert(Identity.InvalidMeasurementScale.selector);
        new Identity(measurementScale);
    }

    function testFuzz_MeasurementTooLarge(uint256 measurementScale, uint256 measurement) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        measurement = bound(measurement, measurementScale + 1, type(uint256).max);

        Identity preprocessor = new Identity(measurementScale);

        uint256[] memory measurements = new uint256[](1);
        measurements[0] = measurement;

        vm.expectRevert(Identity.MeasurementTooLarge.selector);
        preprocessor.calcPrediction(measurements);
    }

    function testFuzz_InvalidMeasurementLength(uint256 measurementScale, uint256 measurement) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        measurement = bound(measurement, 0, measurementScale);

        Identity preprocessor = new Identity(measurementScale);

        uint256[] memory measurements = new uint256[](2);
        measurements[0] = measurement;

        vm.expectRevert(IPreprocessor.InvalidMeasurementLength.selector);
        preprocessor.calcPrediction(measurements);
    }
}
