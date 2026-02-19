// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {Argmax} from "../../../src/core/standalone/preprocessors/Argmax.sol";
import {IPreprocessor} from "../../../src/interfaces/IPreprocessor.sol";
import {WAD} from "../../../src/libraries/Constants.sol";
import {Test} from "forge-std/Test.sol";
import {console} from "forge-std/console.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";

contract ArgmaxTest is Test {
    using FixedPointMathLib for uint256;

    uint256 public constant MAX_MEASUREMENT_SCALE = type(uint256).max / WAD;
    uint256 public constant MAX_MEASUREMENT = type(uint256).max / WAD;
    uint256 public constant MAX_DYNAMIC_ARRAY_LENGTH = 10;

    function testFuzz_calcPrediction(uint256 measurementScale, uint256 mCount) public {
        measurementScale = bound(measurementScale, 1, MAX_MEASUREMENT_SCALE);
        Argmax preprocessor = new Argmax(measurementScale);

        mCount = bound(mCount, 2, MAX_DYNAMIC_ARRAY_LENGTH);
        uint256[] memory measurements = new uint256[](mCount);
        for (uint256 i; i < mCount; i++) {
            measurements[i] = vm.randomUint(0, MAX_MEASUREMENT);
        }

        uint256 largestM;
        uint256 expectedLargestIndex;
        for (uint256 i; i < mCount; i++) {
            if (measurements[i] > largestM) {
                largestM = measurements[i];
                expectedLargestIndex = i;
            }
        }
        expectedLargestIndex = expectedLargestIndex * WAD;

        if (expectedLargestIndex == 0) vm.expectRevert(IPreprocessor.IrrelevantClassification.selector);
        uint256 largestIndex = preprocessor.calcPrediction(measurements);
        for (uint256 i; i < mCount; i++) {
            console.log("measurements[", i, "]", measurements[i]);
        }
        console.log("largestIndex", largestIndex);
        console.log("expectedLargestIndex", expectedLargestIndex);
        if (expectedLargestIndex != 0) assertEq(largestIndex, expectedLargestIndex);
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

        uint256[] memory measurements;
        if (vm.randomBool()) measurements = new uint256[](0);
        else measurements = new uint256[](1);

        vm.expectRevert(IPreprocessor.InvalidMeasurementLength.selector);
        preprocessor.calcPrediction(measurements);
    }
}
