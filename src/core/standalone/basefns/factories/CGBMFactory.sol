// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { CGBM } from "../CGBM.sol";

/// @title CGBMFactory
/// @notice A factory for creating CGBM base function instances.
contract CGBMFactory {
    /// @notice Creates a new CGBM base function.
    /// @param sigmaBase The base sigma value.
    /// @param scalingFactor The scaling factor.
    /// @param alpha The alpha parameter.
    /// @param decay The decay parameter.
    /// @param initialSigmaRatio The initial sigma ratio.
    /// @param minVariance The lower bound on the variance factor.
    /// @return baseFn The newly created CGBM instance, bindable by the caller.
    /// @dev The caller (msg.sender) becomes the component's binder and must bind it to its parent.
    function createBaseFn(
        uint256 sigmaBase,
        uint256 scalingFactor,
        uint256 alpha,
        uint256 decay,
        uint256 initialSigmaRatio,
        uint256 minVariance
    )
        external
        returns (CGBM)
    {
        return new CGBM(sigmaBase, scalingFactor, alpha, decay, initialSigmaRatio, minVariance, msg.sender);
    }
}
