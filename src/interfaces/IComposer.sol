// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IComposer
/// @notice An interface for a composer that transforms a set of reference beacon indices into a composite beacon index.
interface IComposer {
    /// @notice Composes a set of reference beacon indices into a composite beacon index.
    /// @param indices The set of reference beacon indices.
    /// @return index The composite beacon index.
    function compose(uint256[] memory indices) external view returns (uint256);
}
