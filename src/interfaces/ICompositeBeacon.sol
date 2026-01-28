// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "./IBeacon.sol";
import {IIndexComposer} from "./IIndexComposer.sol";

/// @title ICompositeBeacon
/// @notice Interface that composite beacons implement.
interface ICompositeBeacon is IBeacon {
    /// @notice Emitted when a component is added to the composite beacon.
    /// @param component The beacon that was added.
    event ComponentAdded(IBeacon indexed component);

    /// @notice Emitted when a component is removed from the composite beacon.
    /// @param component The beacon that was removed.
    event ComponentRemoved(IBeacon indexed component);

    /// @notice Emitted when the index composer is updated.
    /// @param newComposer The new index composer.
    event IndexComposerUpdated(IIndexComposer indexed newComposer);

    /// @notice Thrown when attempting to add a component that already exists.
    error ComponentAlreadyExists();

    /// @notice Thrown when attempting to remove a component that does not exist.
    error ComponentNotFound();

    /// @notice Thrown when the component is not configured in the index composer.
    error ComponentNotConfigured();

    /// @notice Thrown when removal would leave the composite with no components.
    error MinimumComponentsRequired();

    /// @notice Returns the components of the composite beacon.
    /// @return components The beacons that make up the composite beacon.
    function components() external view returns (IBeacon[] memory components);

    /// @notice Returns the index composer of the composite beacon.
    /// @return indexComposer The index composer.
    function indexComposer() external view returns (IIndexComposer indexComposer);

    /// @notice Adds a component to the composite beacon.
    /// @param component The beacon to add.
    function addComponent(IBeacon component) external;

    /// @notice Removes a component from the composite beacon.
    /// @param component The beacon to remove.
    function removeComponent(IBeacon component) external;
}
