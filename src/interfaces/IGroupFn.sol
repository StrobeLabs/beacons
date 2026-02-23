// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IGroupFn
/// @notice Interface for group functions that calculate the index of a group.
interface IGroupFn {
    /// @notice Thrown when the prediction length does not match the expected length.
    error InvalidPredictionLength();

    /// @notice Thrown when an unexpected prediction is received.
    error InvalidPrediction();

    /// @notice Calculates a set of z-space index deltas from a group prediction.
    /// @param prediction The prediction for the group. Each element is scaled by WAD.
    /// @return zDeltas The z-space index deltas. Each element is scaled by WAD.
    function zDeltas(uint256[] memory prediction) external returns (int256[] memory);
}
