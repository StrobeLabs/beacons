// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {ITwAvg} from "./ITwAvg.sol";

/// @title IBeacon
/// @notice Interface that beacons implement.
interface IBeacon is ITwAvg {
    /// @notice Event emitted when the beacon's index is updated (verifiable beacons) or queried (composite beacons).
    /// @param index The new value of the index.
    event IndexUpdated(uint256 index);

    /// @notice Returns the beacon's current index value.
    /// @return index The current index value.
    function index() external returns (uint256 index);
}
