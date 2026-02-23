// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IGroupTransform
/// @notice Interface for group transforms that convert a set of z-space indices into a set of index values.
interface IGroupTransform {
    /// @notice Transforms a set of z-space indices into a set of index values.
    /// @param zSpaceIndices The z-space indices. Each element is scaled by WAD.
    /// @return indices The index values.
    function toIndices(int256[] memory zSpaceIndices) external view returns (uint256[] memory);
}
