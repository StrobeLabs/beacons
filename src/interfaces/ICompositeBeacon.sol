// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IBeacon } from "./IBeacon.sol";
import { IComposer } from "./IComposer.sol";

/// @title ICompositeBeacon
/// @notice An interface for a composite beacon.
interface ICompositeBeacon is IBeacon {
    /// @notice Thrown when the caller of update() is not the keeper.
    error UnauthorizedUpdate();

    /// @notice Thrown when the keeper is set to the zero address at construction.
    error InvalidKeeper();

    /// @inheritdoc IBeacon
    /// @dev Reads constituent indices live without synchronizing their rounds. Independently updated feeds can produce
    /// a mixed-round basket between constituent updates. The timestamp is the oldest constituent timestamp.
    function index() external view override returns (uint256 index_, uint256 updatedAt);

    /// @notice Returns the time-weighted average of keeper-sampled basket values.
    /// @dev Extrapolates the last keeper sample until another {update}; live constituent changes do not backfill the
    /// elapsed interval. History retention and zero-lookback behavior follow the shared time-weighted-average
    /// interface.
    /// @param secondsAgo The requested lookback in seconds, shortened to retained history when necessary.
    /// @return The average in the composer's output scale.
    function twAvg(uint32 secondsAgo) external view override returns (uint256);

    /// @notice Returns the set of reference beacons.
    /// @return referenceBeacons The set of reference beacons.
    function referenceBeacons() external view returns (IBeacon[] memory);

    /// @notice Returns the composer.
    /// @return composer The composer.
    function composer() external view returns (IComposer);

    /// @notice Returns the keeper authorized to call update().
    /// @return keeper The keeper address.
    function keeper() external view returns (address);

    /// @notice Samples the current basket value for subsequent time-weighted-average calculations.
    /// @dev Emits {IndexUpdated}. Restricted to the keeper. Records the previous sample over the elapsed interval.
    /// Calling this function does not change the live composition returned by {IBeacon.index}.
    function update() external;
}
