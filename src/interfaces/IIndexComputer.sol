// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IIndexComputer
/// @notice Interface that index computers implement.
interface IIndexComputer {
    /// @notice Computes a beacon's next index value based on the current index and a measurement.
    /// @param index The current index.
    /// @param measurement The measurement.
    /// @return nextIndex The next index.
    function nextIndex(uint256 index, uint256 measurement) external returns (uint256 nextIndex);
}
