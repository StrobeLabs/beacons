// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title ITransform
/// @notice Converts between z-space and published beacon indices.
interface ITransform {
    /// @notice Transforms a z-space index into a beacon's index value.
    /// @param zSpaceIndex The z-space index. Scaled by WAD.
    /// @return index The beacon's index value.
    function toIndex(int256 zSpaceIndex) external view returns (uint256);

    /// @notice Converts an index value into its z-space representation.
    /// @param index The beacon's index value.
    /// @return zSpaceIndex The z-space index. Scaled by WAD.
    function toZSpace(uint256 index) external view returns (int256);

    /// @notice Returns the inclusive bounds for the stored z-space index.
    /// @dev Clamp the accumulated index to [minZ, maxZ]. Outside that interval, Unbounded.toIndex reverts and
    /// Bounded.toIndex saturates. Storing a value beyond saturation can delay the next change in the published index.
    /// @return minZ The WAD-scaled lower bound.
    /// @return maxZ The WAD-scaled upper bound.
    function zBounds() external view returns (int256 minZ, int256 maxZ);

    /// @notice Returns whether the beacon should subtract the drift correction when it updates z.
    /// @dev Unbounded requests the correction to offset the drift from exponentiating z. Bounded keeps
    /// the sigmoid's mean reversion. The beacon applies the correction per update because toIndex takes only z.
    /// @return corrects Whether the drift correction applies.
    function correctsDrift() external view returns (bool);
}
