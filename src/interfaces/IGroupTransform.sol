// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IGroupTransform
/// @notice Converts between member z-space indices and published indices.
interface IGroupTransform {
    /// @notice The z-space index array is empty.
    error EmptyZSpaceArray();

    /// @notice Calculates the index of each member.
    /// @param zSpaceIndices The z-space indices. Each element is scaled by WAD.
    /// @return indices The index values.
    function toIndices(int256[] memory zSpaceIndices) external view returns (uint256[] memory);

    /// @notice Converts member indices to their canonical z-space representation.
    /// @param indices The index values.
    /// @return zSpaceIndices The z-space indices. Each element is scaled by WAD.
    function toZSpaceIndices(uint256[] memory indices) external view returns (int256[] memory);

    /// @notice Returns the scale of the published indices.
    /// @return indexScale The scaling factor.
    function indexScale() external view returns (uint256);
}
