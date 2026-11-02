// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IPreprocessor
/// @notice Converts raw measurements into a prediction.
interface IPreprocessor {
    /// @notice The measurement scale is zero or exceeds type(uint256).max / WAD.
    error InvalidMeasurementScale();

    /// @notice The measurement array has an unsupported length.
    error InvalidMeasurementLength();

    /// @notice A measurement exceeds the range this preprocessor accepts.
    error InvalidMeasurement();

    /// @notice The preprocessor classifies the measurement as irrelevant.
    error IrrelevantClassification();

    /// @notice Calculates a prediction from measurement data.
    /// @param measurement Measurement data.
    /// @return prediction The WAD-scaled prediction.
    function calcPrediction(uint256[] memory measurement) external view returns (uint256);

    /// @notice Returns the raw measurement value that represents one.
    /// @return measurementScale The input scale.
    function measurementScale() external view returns (uint256);

    /// @notice Returns the fixed input length, or zero for variable-length input.
    /// @return measurementLength The fixed length, or zero.
    function measurementLength() external view returns (uint256);
}
