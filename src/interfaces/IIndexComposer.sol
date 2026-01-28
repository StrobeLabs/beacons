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

    /// @notice Checks if a beacon is configured for use with this composer.
    /// @param beacon The beacon to check.
    /// @return True if the beacon is configured for composition.
    function configured(IBeacon beacon) external view returns (bool);

    /// @notice Checks if all beacons are configured for use with this composer.
    /// @param beacons The beacons to check.
    /// @return True if all beacons are configured for composition.
    function configured(IBeacon[] memory beacons) external view returns (bool);
}
