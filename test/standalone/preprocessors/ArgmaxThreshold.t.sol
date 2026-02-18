// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {Argmax} from "../../../src/core/standalone/preprocessors/Argmax.sol";
import {IPreprocessor} from "../../../src/interfaces/IPreprocessor.sol";
import {WAD} from "../../../src/libraries/Constants.sol";
import {Test} from "forge-std/Test.sol";

contract ArgmaxTest is Test {
    uint256 public constant MAX_MEASUREMENT_SCALE = type(uint256).max / WAD;

    function testFuzz_calcPrediction(uint256 measurementScale, uint256 m0, uint256 m1, uint256 m2) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        Argmax preprocessor = new Argmax(measurementScale);

        uint256[] memory measurements = new uint256[](3);
        measurements[0] = m0;
        measurements[1] = m1;
        measurements[2] = m2;

        uint256 prediction = preprocessor.calcPrediction(measurements);
        uint256 expectedPrediction = m0 >= m1 && m0 >= m2 ? 0 : m1 >= m2 ? WAD : 2 * WAD;
        assertEq(prediction, expectedPrediction);
    }

    function testFuzz_InvalidMeasurementScale_Zero() public {
        vm.expectRevert(IPreprocessor.InvalidMeasurementScale.selector);
        new Argmax(0);
    }

    function testFuzz_InvalidMeasurementScale_TooLarge(uint256 measurementScale) public {
        measurementScale = bound(measurementScale, MAX_MEASUREMENT_SCALE + 1, type(uint256).max);
        vm.expectRevert(IPreprocessor.InvalidMeasurementScale.selector);
        new Argmax(measurementScale);
    }

    function testFuzz_InvalidMeasurementLength(uint256 measurementScale, uint256 m0, uint256 m1, uint256 m2) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        Argmax preprocessor = new Argmax(measurementScale);

        uint256[] memory measurements = new uint256[](4);
        measurements[0] = m0;
        measurements[1] = m1;
        measurements[2] = m2;
        measurements[3] = 0;

        vm.expectRevert(IPreprocessor.InvalidMeasurementLength.selector);
        preprocessor.calcPrediction(measurements);
    }
}
