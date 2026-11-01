// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ITwAvg } from "./ITwAvg.sol";

/// @title IBeacon
/// @notice Publishes an index, its update time, and a time-weighted average.
interface IBeacon is ITwAvg {
    /// @notice The beacon has published an index update.
    /// @param index The new value of the index.
    event IndexUpdated(uint256 index);

    /// @notice Returns the current index and its on-chain update time.
    /// @dev Beacon configuration sets the index scale. PerpCity consumers expect a scale of 2^96.
    /// The underlying measurement can predate the on-chain update.
    /// @return index The current index value.
    /// @return updatedAt The on-chain update timestamp.
    function index() external view returns (uint256 index, uint256 updatedAt);
}
