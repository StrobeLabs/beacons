// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title ITwAvg
/// @notice Interface for contracts that expose a time weighted average of a value.
interface ITwAvg {
    /// @notice Calculates the time weighted average.
    /// @dev Uses the retained history; a request older than the oldest observation uses a shorter window.
    /// A zero lookback returns the currently tracked value. Composite beacons track keeper samples rather than live
    /// constituent reads. Initial history includes the creator-supplied seed until verified observations replace it.
    /// @param secondsAgo The number of seconds to look back when computing the time weighted average.
    /// @return twAvg The time weighted average.
    function twAvg(uint32 secondsAgo) external view returns (uint256);

    /// @notice Increases the maximum number of observations that can be stored to help compute time weighted averages.
    /// @dev Anyone may pay to expand the buffer. Capacity starts at one; this call does not create historical data.
    /// @param newCap The new cardinality cap.
    function increaseCardinalityCap(uint16 newCap) external;
}
