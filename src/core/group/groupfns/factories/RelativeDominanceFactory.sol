// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { RelativeDominance } from "../RelativeDominance.sol";

/// @title RelativeDominanceFactory
/// @notice Deploys RelativeDominance contracts.
contract RelativeDominanceFactory {
    /// @notice Deploys a RelativeDominance.
    /// @param numClasses The class count, including the irrelevant class at index zero.
    /// @param alpha The prior mass for each relevant class, scaled by 1e18.
    /// @param decayFast The fraction of the fast accumulator to retain per report, scaled by 1e18.
    /// @param decaySlow The fraction of the slow accumulator to retain per report, scaled by 1e18.
    /// @param initialMFast The initial fast accumulator for each relevant class, scaled by 1e18.
    /// @param initialMSlow The initial slow accumulator for each relevant class, scaled by 1e18.
    /// @return groupFn The deployed RelativeDominance.
    /// @dev The caller must bind the group function to its parent after deployment.
    function createGroupFn(
        uint256 numClasses,
        uint256 alpha,
        uint256 decayFast,
        uint256 decaySlow,
        uint256[] memory initialMFast,
        uint256[] memory initialMSlow
    )
        external
        returns (RelativeDominance)
    {
        return new RelativeDominance(numClasses, alpha, decayFast, decaySlow, initialMFast, initialMSlow, msg.sender);
    }
}
