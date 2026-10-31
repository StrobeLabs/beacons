// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { RelativeDominance } from "../RelativeDominance.sol";

/// @title RelativeDominanceFactory
/// @notice A factory for creating RelativeDominance group function instances.
contract RelativeDominanceFactory {
    /// @notice Creates a new RelativeDominance group function.
    /// @param numClasses The number of classes.
    /// @param alpha The alpha parameter.
    /// @param decayFast The fast decay parameter.
    /// @param decaySlow The slow decay parameter.
    /// @param initialMFast The initial fast EMA values.
    /// @param initialMSlow The initial slow EMA values.
    /// @return groupFn The newly created RelativeDominance instance, bindable by the caller.
    /// @dev The caller (msg.sender) becomes the component's binder and must bind it to its parent.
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
