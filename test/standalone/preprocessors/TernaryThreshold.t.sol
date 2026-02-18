// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {TernaryThreshold} from "../../../src/core/standalone/preprocessors/TernaryThreshold.sol";
import {IPreprocessor} from "../../../src/interfaces/IPreprocessor.sol";
import {WAD} from "../../../src/libraries/Constants.sol";
import {Test} from "forge-std/Test.sol";

contract TernaryThresholdTest is Test {
    uint256 public constant MAX_MEASUREMENT_SCALE = type(uint256).max / WAD;
    uint256 public constant MAX_DYNAMIC_ARRAY_LENGTH = 1000;

    function testFuzz_calcPrediction(uint256 measurementScale, uint256 m0, uint256 m1, uint256 m2) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        TernaryThreshold preprocessor = new TernaryThreshold(measurementScale);

        uint256[] memory measurements = new uint256[](3);
        measurements[0] = m0;
        measurements[1] = m1;
        measurements[2] = m2;

        uint256 expectedPrediction = m1 >= m2 ? WAD : 0;
        bool isIrrelevant = m0 >= m1 && m0 >= m2;

        if (isIrrelevant) vm.expectRevert(IPreprocessor.IrrelevantClassification.selector);
        uint256 prediction = preprocessor.calcPrediction(measurements);
        if (!isIrrelevant) assertEq(prediction, expectedPrediction);
    }

    function test_InvalidMeasurementScale_Zero() public {
        vm.expectRevert(IPreprocessor.InvalidMeasurementScale.selector);
        new TernaryThreshold(0);
    }

    function testFuzz_InvalidMeasurementScale_TooLarge(uint256 measurementScale) public {
        measurementScale = bound(measurementScale, MAX_MEASUREMENT_SCALE + 1, type(uint256).max);
        vm.expectRevert(IPreprocessor.InvalidMeasurementScale.selector);
        new TernaryThreshold(measurementScale);
    }

    function testFuzz_InvalidMeasurementLength(uint256 measurementScale, uint256 mCount) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        TernaryThreshold preprocessor = new TernaryThreshold(measurementScale);

        mCount = bound(mCount, 0, MAX_DYNAMIC_ARRAY_LENGTH);
        vm.assume(mCount != 3);
        uint256[] memory measurements = new uint256[](mCount);

        vm.expectRevert(IPreprocessor.InvalidMeasurementLength.selector);
        preprocessor.calcPrediction(measurements);
    }
}
