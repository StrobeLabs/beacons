// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { CGBM } from "../CGBM.sol";

/// @title CGBMFactory
/// @notice Deploys base functions for continuous predictions.
contract CGBMFactory {
    /// @notice Deploys a CGBM base function with the caller as binder.
    /// @param sigmaBase Base volatility per report, in WAD.
    /// @param scalingFactor Multiplier for base volatility, in WAD.
    /// @param alpha Exponent applied to the prediction magnitude, in WAD.
    /// @param decay Fraction of prior state retained per signal, in WAD.
    /// @param initialSigmaRatio Initial negative-to-positive magnitude ratio, in WAD.
    /// @param minVariance Minimum variance factor, in WAD.
    /// @return baseFn The deployed CGBM base function.
    /// @dev The caller must bind the base function to its parent.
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
