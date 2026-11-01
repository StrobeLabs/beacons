// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { DGBM } from "../DGBM.sol";

/// @title DGBMFactory
/// @notice Deploys base functions for binary classifications.
contract DGBMFactory {
    /// @notice Deploys a DGBM base function with the caller as binder.
    /// @param sigmaBase Base volatility per report, in WAD.
    /// @param scalingFactor Multiplier for base volatility, in WAD.
    /// @param decay Fraction of prior state retained per signal, in WAD.
    /// @param initialPositiveRate Initial probability of a positive report, in WAD.
    /// @return baseFn The deployed DGBM base function.
    /// @dev The caller must bind the base function to its parent.
    function createBaseFn(
        uint256 sigmaBase,
        uint256 scalingFactor,
        uint256 decay,
        uint256 initialPositiveRate
    )
        external
        returns (DGBM)
    {
        return new DGBM(sigmaBase, scalingFactor, decay, initialPositiveRate, msg.sender);
    }
}
