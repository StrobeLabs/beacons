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

    /// @notice The closed z-space interval this transform meaningfully distinguishes.
    /// @dev Callers accumulating z-space state should clamp it into [minZ, maxZ]. Values outside the
    ///      interval either revert `toIndex` (an unbounded transform's safe exponentiation range) or
    ///      saturate the output (a bounded transform past its sigmoid edge), so storing them only breaks
    ///      liveness or builds hidden latent movement that a reversal must first unwind.
    /// @return minZ The lowest meaningful z-space index. Scaled by WAD.
    /// @return maxZ The highest meaningful z-space index. Scaled by WAD.
    function zBounds() external view returns (int256 minZ, int256 maxZ);

    /// @notice Whether the beacon should subtract the base function's per-update drift correction before
    ///         this transform, so the published index is a martingale.
    /// @dev True only for transforms whose curvature would otherwise inject a Jensen drift into the index
    ///      (Unbounded). The bounded sigmoid's curvature is the intended mean-reversion, so it returns false.
    ///      toIndex() cannot apply the correction itself: it is a pure function of z, whereas the correction
    ///      is a per-update, path-dependent term folded into z at accumulation.
    /// @return corrects Whether the drift correction applies.
    function correctsDrift() external view returns (bool);
}
