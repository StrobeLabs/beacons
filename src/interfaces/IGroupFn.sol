// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IGroupFn
/// @notice Updates member z-space indices from a group prediction.
interface IGroupFn {
    /// @notice The prediction has the wrong number of elements.
    error InvalidPredictionLength();

    /// @notice The prediction is outside the group function's domain.
    error InvalidPrediction();

    /// @notice Calculates the next z-space index for each member.
    /// @param zSpaceIndices The current WAD-scaled z-space indices.
    /// @param prediction The WAD-scaled prediction values for the group.
    /// @return newZSpaceIndices The updated WAD-scaled z-space indices.
    function zSpaceIndices(
        int256[] memory zSpaceIndices,
        uint256[] memory prediction
    )
        external
        returns (int256[] memory);
}
