// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { DiscreteAllocation } from "../DiscreteAllocation.sol";

/// @title DiscreteAllocationFactory
/// @notice Deploys DiscreteAllocation contracts.
contract DiscreteAllocationFactory {
    /// @notice Deploys a DiscreteAllocation.
    /// @param classProbs Baseline probabilities that sum to 1e18. Index zero is the irrelevant class.
    /// @param sigmaBase The per-report base volatility, scaled by 1e18.
    /// @param scaleFactor The multiplier for base volatility, scaled by 1e18.
    /// @param decay The fraction of the previous state to retain per report, scaled by 1e18.
    /// @return groupFn The deployed DiscreteAllocation.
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
