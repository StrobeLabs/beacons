// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { DiscreteAllocation } from "../DiscreteAllocation.sol";

/// @title DiscreteAllocationFactory
/// @notice A factory for creating DiscreteAllocation group function instances.
contract DiscreteAllocationFactory {
    /// @notice Creates a new DiscreteAllocation group function.
    /// @param classProbs The class probabilities (must sum to WAD).
    /// @param sigmaBase The base sigma value.
    /// @param scaleFactor The scale factor.
    /// @param decay The decay parameter.
    /// @return groupFn The newly created DiscreteAllocation instance.
    function createGroupFn(
        uint256[] memory classProbs,
        uint256 sigmaBase,
        uint256 scaleFactor,
        uint256 decay
    )
        external
        returns (DiscreteAllocation)
    {
        return new DiscreteAllocation(classProbs, sigmaBase, scaleFactor, decay);
    }
}
