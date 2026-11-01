// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title ITwAvg
/// @notice Tracks a value and its time-weighted average.
interface ITwAvg {
    /// @notice Returns the time-weighted average over the requested interval.
    /// @dev The window starts at the oldest available observation if the request extends further back. A zero lookback
    /// returns the current tracked value. Composite beacons track keeper samples. A window that includes time
    /// before the first update includes the deployment seed for that period.
    /// @param secondsAgo The lookback in seconds.
    /// @return twAvg The time-weighted average.
    function twAvg(uint32 secondsAgo) external view returns (uint256);

    /// @notice Raises the maximum number of observations the beacon can retain.
    /// @dev Capacity starts at one. Anyone can pay to add slots for future observations.
    /// @param newCap The new cardinality cap.
    function increaseCardinalityCap(uint16 newCap) external;
}
