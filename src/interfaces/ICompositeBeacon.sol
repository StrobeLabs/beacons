// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "./IBeacon.sol";
import {IComposer} from "./IComposer.sol";

/// @title ICompositeBeacon
/// @notice An interface for a composite beacon.
interface ICompositeBeacon is IBeacon {
    /// @notice Thrown when the caller of update() is not the keeper.
    error UnauthorizedUpdate();

    /// @notice Thrown when the keeper is set to the zero address at construction.
    error InvalidKeeper();

    /// @notice Returns the set of reference beacons.
    /// @return referenceBeacons The set of reference beacons.
    function referenceBeacons() external view returns (IBeacon[] memory);

    /// @notice Returns the composer.
    /// @return composer The composer.
    function composer() external view returns (IComposer);

    /// @notice Returns the keeper authorized to call update().
    /// @return keeper The keeper address.
    function keeper() external view returns (address);

    /// @notice Updates the composite beacon's twAvg index.
    /// @dev Restricted to the keeper. Permissionless updates would let anyone overwrite the circular
    /// observation buffer every block, silently compressing the retained TWAP window (audit H-02).
    function update() external;
}
