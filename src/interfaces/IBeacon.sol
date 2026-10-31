// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ITwAvg } from "./ITwAvg.sol";

/// @title IBeacon
/// @notice Interface that all beacons implement.
interface IBeacon is ITwAvg {
    /// @notice Emitted when the beacon's index is updated.
    /// @param index The new value of the index.
    event IndexUpdated(uint256 index);

    /// @notice Returns the beacon's current index value along with the timestamp of its last accepted update.
    /// @dev The index scale is defined by the beacon's configuration; PerpCity consumers expect 2^96 scaling.
    /// An update timestamp records acceptance on-chain and does not necessarily date the underlying measurement.
    /// @return index The current index value.
    /// @return updatedAt Timestamp at which the index was last updated.
    function index() external view returns (uint256 index, uint256 updatedAt);
}
