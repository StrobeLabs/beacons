// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ContinuousAllocation } from "../ContinuousAllocation.sol";

/// @title ContinuousAllocationFactory
/// @notice A factory for creating ContinuousAllocation group function instances.
contract ContinuousAllocationFactory {
    /// @notice Creates a new ContinuousAllocation group function.
    /// @param classProbs The class probabilities (must sum to WAD).
    /// @param sigmaBase The base sigma value.
    /// @param scaleFactor The scale factor.
    /// @param decay The decay parameter.
    /// @return groupFn The newly created ContinuousAllocation instance.
    function createGroupFn(
        uint256[] memory classProbs,
        uint256 sigmaBase,
        uint256 scaleFactor,
        uint256 decay
    )
        external
        returns (ContinuousAllocation)
    {
        return new ContinuousAllocation(classProbs, sigmaBase, scaleFactor, decay);
    }
}
