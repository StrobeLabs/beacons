// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IBeacon } from "./IBeacon.sol";
import { IComposer } from "./IComposer.sol";

/// @title ICompositeBeacon
/// @notice Publishes a live basket index and a time-weighted average of keeper samples.
interface ICompositeBeacon is IBeacon {
    /// @notice Only the keeper can call update().
    error UnauthorizedUpdate();

    /// @notice The constructor received the zero address as keeper.
    error InvalidKeeper();

    /// @inheritdoc IBeacon
    /// @dev Reads each constituent at its latest round and returns the oldest constituent timestamp.
    /// The basket can include values from different rounds.
    function index() external view override returns (uint256 index_, uint256 updatedAt);

    /// @notice Returns the time-weighted average of keeper-sampled basket values.
    /// @dev The last sample counts for the entire interval until the next {update}, even if a constituent changes
    /// in the meantime. A zero lookback returns the last sample.
    /// @param secondsAgo The lookback in seconds, limited to the available history.
    /// @return The average in the composer's output scale.
    function twAvg(uint32 secondsAgo) external view override returns (uint256);

    /// @notice Returns the reference beacons in composition order.
    /// @return referenceBeacons The constituent beacons.
    function referenceBeacons() external view returns (IBeacon[] memory);

    /// @notice Returns the composer.
    /// @return composer The composer.
    function composer() external view returns (IComposer);

    /// @notice Returns the keeper authorized to call update().
    /// @return keeper The keeper address.
    function keeper() external view returns (address);

    /// @notice Samples the basket for the time-weighted average.
    /// @dev Only the keeper can sample. The beacon records the previous sample for the elapsed interval, then emits
    /// {IndexUpdated} with the new sample. {IBeacon.index} reads constituents independently.
    function update() external;
}
