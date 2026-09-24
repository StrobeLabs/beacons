// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";

import {IPreprocessor} from "../../../interfaces/IPreprocessor.sol";
import {BasePreprocessor} from "./base/BasePreprocessor.sol";

/// @title Identity
/// @notice A preprocessor that returns the measurement scaled by WAD.
/// @dev The measurement array should be of length 1 where:
///      measurement[0] = measurement scaled by `MEASUREMENT_SCALE`
contract Identity is BasePreprocessor {
    constructor(uint256 measurementScale) BasePreprocessor(measurementScale, 1) {}

    /// @inheritdoc IPreprocessor
    function calcPrediction(uint256[] memory measurement) external view returns (uint256) {
        if (measurement.length != MEASUREMENT_LENGTH) revert InvalidMeasurementLength();

        uint256 m = measurement[0];
        if (m > MAX_MEASUREMENT) revert InvalidMeasurement();

        return FixedPointMathLib.divWad(measurement[0], MEASUREMENT_SCALE);
    }
}
