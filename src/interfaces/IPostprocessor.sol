// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IPostprocessor
/// @notice Interface for postprocessors that transform z-space indices into beacon index values.
interface IPostprocessor {
    /// @notice Transforms a z-space index into a beacon's index value.
    /// @param zSpaceIndex The z-space index.
    /// @return index The beacon's index value.
    function transform(int256 zSpaceIndex) external view returns (uint256);
}
