// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IComposer
/// @notice Combines reference beacon indices into one basket index.
interface IComposer {
    /// @notice Calculates the basket index.
    /// @param indices The indices in reference beacon order.
    /// @return index The composite beacon index.
    function compose(uint256[] memory indices) external view returns (uint256);
}
