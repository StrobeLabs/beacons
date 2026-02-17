// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IIndexFn
/// @notice
interface IIndexFn {
    /// @notice Calculates the z-space index delta from a prediction.
    /// @param prediction The prediction.
    /// @return zDelta The z-space index delta.
    function zDelta(uint256 prediction) external view returns (int256);
}
