// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "./IBeacon.sol";

/// @title IIndexComposer
/// @notice Interface that index composers implement.
interface IIndexComposer {
    /// @notice Composes a list of beacon indices into a single index.
    /// @param beacons The beacons that produced the indices (for weight/config lookup).
    /// @param indices The indices from each beacon.
    /// @return index The resulting composed index.
    function compose(IBeacon[] memory beacons, uint256[] memory indices) external returns (uint256 index);

    /// @notice Checks if a beacon can be added to a composite using this composer.
    /// @dev For weighted composers, returns true if beacon has a weight configured.
    ///      For stateless composers (mean, median, etc.), can always return true.
    /// @param beacon The beacon to check.
    /// @return True if the beacon is configured for composition.
    function canAdd(IBeacon beacon) external view returns (bool);
}
