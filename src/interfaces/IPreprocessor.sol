// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IPreprocessor
/// @notice Interface for preprocessors that convert raw measurement data into predictions.
interface IPreprocessor {
    /// @notice Thrown when measurementScale == 0 || measurementScale > type(uint256).max / WAD.
    error InvalidMeasurementScale();

    /// @notice Thrown when the length of the measurement array does not match the expected length.
    error InvalidMeasurementLength();

    /// @notice Thrown when the measurement > type(uint256).max / WAD.
    error InvalidMeasurement();

    /// @notice Thrown when the irrelevant class has the highest measurement value.
    error IrrelevantClassification();

    /// @notice Calculates a prediction from measurement data.
    /// @param measurement Measurement data.
    /// @return prediction The prediction. Scaled by WAD.
    function calcPrediction(uint256[] memory measurement) external view returns (uint256);

    /// @notice Returns the value measurements are expected to be scaled by.
    /// @dev This value corresponds to 1 in the unscaled domain.
    /// @return measurementScale The value measurements should be scaled by.
    function measurementScale() external view returns (uint256);

    /// @notice Returns the expected length of the measurement array.
    /// @dev Returns 0 if any length is valid.
    /// @return measurementLength The expected length of the measurement array.
    function measurementLength() external view returns (uint256);
}
