// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IGroupTransform
/// @notice Interface for group transforms that convert a set of z-space indices into a set of index values.
interface IGroupTransform {
    /// @notice Thrown when the z-space index array is empty.
    error EmptyZSpaceArray();

    /// @notice Transforms a set of z-space indices into a set of index values.
    /// @param zSpaceIndices The z-space indices. Each element is scaled by WAD.
    /// @return indices The index values.
    function toIndices(int256[] memory zSpaceIndices) external view returns (uint256[] memory);

    /// @notice Converts a set of index values into a canonical z-space representation.
    /// @param indices The index values.
    /// @return zSpaceIndices The z-space indices. Each element is scaled by WAD.
    function toZSpaceIndices(uint256[] memory indices) external view returns (int256[] memory);

    /// @notice Returns the value outputted indices are scaled by.
    /// @return indexScale The scaling factor.
    function indexScale() external view returns (uint256);
}
