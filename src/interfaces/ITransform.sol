// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title ITransform
/// @notice Interface for transforms that convert z-space indices into beacon index values.
interface ITransform {
    /// @notice Transforms a z-space index into a beacon's index value.
    /// @param zSpaceIndex The z-space index. Scaled by WAD.
    /// @return index The beacon's index value.
    function toIndex(int256 zSpaceIndex) external view returns (uint256);

    /// @notice Converts an index value into its z-space representation.
    /// @param index The beacon's index value.
    /// @return zSpaceIndex The z-space index. Scaled by WAD.
    function toZSpace(uint256 index) external view returns (int256);
}
