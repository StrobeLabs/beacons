// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title ITwAvg
/// @notice Interface implemented by beacons that expose a time weighted average of their index.
interface ITwAvg {
    /// @notice Gets the time weighted average.
    /// @param secondsAgo The number of seconds to look back when computing the time weighted average.
    /// @return twAvg The time weighted average.
    function twAvg(uint32 secondsAgo) external returns (uint256 twAvg);

    /// @notice Increases the number of observations that can be stored to help compute time weighted averages.
    /// @param newCap The new cardinality cap.
    function increaseCardinalityCap(uint16 newCap) external;
}
