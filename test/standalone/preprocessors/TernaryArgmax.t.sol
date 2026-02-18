// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {TernaryArgmax} from "../../../src/core/standalone/preprocessors/TernaryArgmax.sol";
import {IPreprocessor} from "../../../src/interfaces/IPreprocessor.sol";
import {WAD} from "../../../src/libraries/Constants.sol";
import {Test} from "forge-std/Test.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";

contract TernaryArgmaxTest is Test {
    using FixedPointMathLib for uint256;

    uint256 public constant MAX_MEASUREMENT_SCALE = type(uint256).max / WAD;
    uint256 public constant MAX_MEASUREMENT = type(uint256).max / WAD;
    uint256 public constant MAX_DYNAMIC_ARRAY_LENGTH = 1000;

    function testFuzz_calcPrediction(uint256 measurementScale, uint256 m0, uint256 m1, uint256 m2) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        TernaryArgmax preprocessor = new TernaryArgmax(measurementScale);

        m1 = bound(m1, 0, MAX_MEASUREMENT);
        m2 = bound(m2, 0, MAX_MEASUREMENT);

        uint256[] memory measurements = new uint256[](3);
        measurements[0] = m0;
        measurements[1] = m1;
        measurements[2] = m2;

        uint256 maxRelevant = FixedPointMathLib.max(m1, m2);
        bool isIrrelevant = m0 >= maxRelevant;
        uint256 expectedPrediction = maxRelevant.divWad(measurementScale);

        if (isIrrelevant) vm.expectRevert(IPreprocessor.IrrelevantClassification.selector);
        uint256 prediction = preprocessor.calcPrediction(measurements);
        if (!isIrrelevant) assertEq(prediction, expectedPrediction);
    }

    function test_InvalidMeasurementScale_Zero() public {
        vm.expectRevert(IPreprocessor.InvalidMeasurementScale.selector);
        new TernaryArgmax(0);
    }

    function testFuzz_InvalidMeasurementScale_TooLarge(uint256 measurementScale) public {
        measurementScale = bound(measurementScale, MAX_MEASUREMENT_SCALE + 1, type(uint256).max);
        vm.expectRevert(IPreprocessor.InvalidMeasurementScale.selector);
        new TernaryArgmax(measurementScale);
    }

    function testFuzz_InvalidMeasurementLength(uint256 measurementScale, uint256 mCount) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        TernaryArgmax preprocessor = new TernaryArgmax(measurementScale);

        mCount = bound(mCount, 0, MAX_DYNAMIC_ARRAY_LENGTH);
        vm.assume(mCount != 3);
        uint256[] memory measurements = new uint256[](mCount);

        vm.expectRevert(IPreprocessor.InvalidMeasurementLength.selector);
        preprocessor.calcPrediction(measurements);
    }

    function testFuzz_InvalidMeasurement(uint256 measurementScale, uint256 m0, uint256 m1, uint256 m2) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        TernaryArgmax preprocessor = new TernaryArgmax(measurementScale);

        if (vm.randomBool()) {
            m1 = bound(m1, MAX_MEASUREMENT + 1, type(uint256).max);
            m2 = bound(m2, 0, MAX_MEASUREMENT);
        } else {
            m1 = bound(m1, 0, MAX_MEASUREMENT);
            m2 = bound(m2, MAX_MEASUREMENT + 1, type(uint256).max);
        }

        uint256[] memory measurements = new uint256[](3);
        measurements[0] = m0;
        measurements[1] = m1;
        measurements[2] = m2;

        vm.expectRevert(IPreprocessor.InvalidMeasurement.selector);
        preprocessor.calcPrediction(measurements);
    }
}
