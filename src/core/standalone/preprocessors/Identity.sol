// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IPreprocessor} from "../../../interfaces/IPreprocessor.sol";
import {WAD} from "../../../libraries/Constants.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";

/// @title Identity
/// @notice A preprocessor that returns the measurement scaled by WAD.
/// @dev Measurements should be scaled by `MEASUREMENT_SCALE`, and the measurement array should be of length 1.
contract Identity is IPreprocessor {
    /// @notice Thrown when 0 == `MEASUREMENT_SCALE` || `MEASUREMENT_SCALE` > type(uint256).max / WAD.
    error InvalidMeasurementScale();

    /// @notice Thrown when a measurement is greater than `MEASUREMENT_SCALE`.
    error MeasurementTooLarge();

    /// @notice The value measurements are scaled by.
    /// @dev This value corresponds to 1 in the unscaled domain.
    uint256 public immutable MEASUREMENT_SCALE;

    constructor(uint256 measurementScale) {
        if (measurementScale == 0 || measurementScale > type(uint256).max / WAD) revert InvalidMeasurementScale();
        MEASUREMENT_SCALE = measurementScale;
    }

    /// @inheritdoc IPreprocessor
    /// @dev Expects a measurement array of length 1.
    /// @dev The measurement should be between 0 and 1, scaled by `MEASUREMENT_SCALE`.
    function calcPrediction(uint256[] memory measurement) external view returns (uint256) {
        if (measurement.length != 1) revert InvalidMeasurementLength();
        if (measurement[0] > MEASUREMENT_SCALE) revert MeasurementTooLarge();
        return FixedPointMathLib.divWad(measurement[0], MEASUREMENT_SCALE);
    }
}
