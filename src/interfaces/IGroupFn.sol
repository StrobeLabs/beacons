// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IGroupFn
/// @notice Interface for group functions that calculate z-space indices from a group prediction.
interface IGroupFn {
    /// @notice Thrown when the prediction length does not match the expected length.
    error InvalidPredictionLength();

    /// @notice Thrown when an unexpected prediction is received.
    error InvalidPrediction();

    /// @notice Calculates a set of z-space indices from a group prediction.
    /// @param zSpaceIndices The current z-space indices. Each element is scaled by WAD.
    /// @param prediction The prediction for the group. Each element is scaled by WAD.
    /// @return newZSpaceIndices The updated z-space indices. Each element is scaled by WAD.
    function zSpaceIndices(
        int256[] memory zSpaceIndices,
        uint256[] memory prediction
    )
        external
        returns (int256[] memory);
}
