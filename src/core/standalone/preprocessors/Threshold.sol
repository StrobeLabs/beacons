// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IPreprocessor} from "../../../interfaces/IPreprocessor.sol";
import {WAD} from "../../../libraries/Constants.sol";

/// @title Threshold
/// @notice A preprocessor that transforms a fixed-point measurement into a binary prediction.
/// @dev Measurements should be scaled by `MEASUREMENT_SCALE`, and the measurement array should be of length 1.
contract Threshold is IPreprocessor {
    /// @notice Thrown when the threshold is greater than `MEASUREMENT_SCALE`.
    error ThresholdTooLarge();

    /// @notice Thrown when a measurement is greater than `MEASUREMENT_SCALE`.
    error MeasurementTooLarge();

    /// @notice The value measurements are scaled by.
    /// @dev This value corresponds to 1 in the unscaled domain.
    uint256 public immutable MEASUREMENT_SCALE;

    /// @notice The threshold that determines if a measurement corresponds to a positive or negative prediction.
    /// @dev Scaled by `MEASUREMENT_SCALE`. This value should be between 0 and 1 in the unscaled domain.
    uint256 public immutable THRESHOLD;

    /// @dev `threshold` should be scaled by `measurementScale`.
    constructor(uint256 measurementScale, uint256 threshold) {
        MEASUREMENT_SCALE = measurementScale;
        THRESHOLD = threshold;

        if (threshold > measurementScale) revert ThresholdTooLarge();
    }

    /// @inheritdoc IPreprocessor
    /// @dev Expects a measurement array of length 1.
    /// @dev The measurement should be between 0 and 1, scaled by `MEASUREMENT_SCALE`.
    function calcPrediction(uint256[] memory measurement) external view returns (uint256) {
        if (measurement.length != 1) revert InvalidMeasurementLength();
        if (measurement[0] > MEASUREMENT_SCALE) revert MeasurementTooLarge();

        // measurements equal to threshold are classified as negative
        return measurement[0] > THRESHOLD ? WAD : 0;
    }
}
