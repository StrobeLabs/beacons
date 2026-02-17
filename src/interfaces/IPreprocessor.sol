// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IPreprocessor
/// @notice Interface for preprocessors that convert raw measurement data into predictions.
interface IPreprocessor {
    /// @notice Thrown when the length of the measurement array does not match the expected length.
    error InvalidMeasurementLength();

    /// @notice Calculates a prediction from measurement data.
    /// @param measurement Measurement data.
    /// @return prediction The prediction. Scaled by WAD.
    function calcPrediction(uint256[] memory measurement) external view returns (uint256);
}
