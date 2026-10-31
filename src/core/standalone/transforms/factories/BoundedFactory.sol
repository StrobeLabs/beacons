// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Bounded } from "../Bounded.sol";

/// @title BoundedFactory
/// @notice A factory for creating Bounded transform instances.
contract BoundedFactory {
    /// @notice Creates a new Bounded transform.
    /// @param minIndex The minimum index value.
    /// @param maxIndex The maximum index value.
    /// @param steepness The steepness of the sigmoid.
    /// @return transform The newly created Bounded instance.
    function createTransform(uint256 minIndex, uint256 maxIndex, uint256 steepness) external returns (Bounded) {
        return new Bounded(minIndex, maxIndex, steepness);
    }
}
