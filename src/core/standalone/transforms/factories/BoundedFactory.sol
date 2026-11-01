// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Bounded } from "../Bounded.sol";

/// @title BoundedFactory
/// @notice Deploys bounded sigmoid transforms.
contract BoundedFactory {
    /// @notice Creates a transform with the supplied boundaries and steepness.
    /// @param minIndex The minimum index value.
    /// @param maxIndex The maximum index value.
    /// @param steepness The sigmoid steepness, in WAD.
    /// @return transform The newly created Bounded instance.
    function createTransform(uint256 minIndex, uint256 maxIndex, uint256 steepness) external returns (Bounded) {
        return new Bounded(minIndex, maxIndex, steepness);
    }
}
