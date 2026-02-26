// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "./IBeacon.sol";
import {IComposer} from "./IComposer.sol";

/// @title ICompositeBeacon
/// @notice An interface for a composite beacon.
interface ICompositeBeacon is IBeacon {
    /// @notice Returns the set of reference beacons.
    /// @return referenceBeacons The set of reference beacons.
    function referenceBeacons() external view returns (IBeacon[] memory);

    /// @notice Returns the composer.
    /// @return composer The composer.
    function composer() external view returns (IComposer);

    /// @notice Updates the composite beacon's twAvg index.
    function update() external;
}
