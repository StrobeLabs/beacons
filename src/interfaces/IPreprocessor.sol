// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IPreprocessor
/// @notice Interface for preprocessors that convert raw measurement data into predictions.
interface IPreprocessor {
    /// @notice Calculates a prediction from measurement data.
    /// @param measurement Measurement data.
    /// @return prediction The prediction.
    function calcPrediction(uint256[] memory measurement) external view returns (uint256);
}
