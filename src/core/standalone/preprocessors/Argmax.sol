// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IPreprocessor} from "../../../interfaces/IPreprocessor.sol";
import {Base} from "./base/Base.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";

/// @title Argmax
/// @notice A preprocessor that returns the largest element in the measurement array scaled by WAD.
contract Argmax is Base {
    using FixedPointMathLib for uint256;

    constructor(uint256 measurementScale) Base(measurementScale, 0) {}

    /// @inheritdoc IPreprocessor
    function calcPrediction(uint256[] memory measurement) external view returns (uint256 prediction) {
        uint256 len = measurement.length;
        if (len == 0) revert InvalidMeasurementLength();

        for (uint256 i; i < len; i++) {
            uint256 m = measurement[i];
            if (m > MAX_MEASUREMENT) revert InvalidMeasurement();
            if (m > prediction) prediction = m;
        }
        prediction = prediction.divWad(MEASUREMENT_SCALE);
    }
}
