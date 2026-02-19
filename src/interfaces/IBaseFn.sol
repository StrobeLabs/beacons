// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IBaseFn
/// @notice Interface for base functions that convert predictions into z-space index deltas.
interface IBaseFn {
    /// @notice Thrown when an unexpected prediction is received.
    error InvalidPrediction();

    /// @notice Calculates the z-space index delta from a prediction.
    /// @param prediction The prediction. Scaled by WAD.
    /// @return zDelta The z-space index delta.
    function zDelta(uint256 prediction) external returns (int256);
}
