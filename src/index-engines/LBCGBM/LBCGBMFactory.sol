// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {LBCGBM} from "./LBCGBM.sol";

/// @title LBCGBMFactory
/// @notice A factory for creating LBCGBM index engines.
contract LBCGBMFactory {
    /// @notice Creates a new LBCGBM index engine.
    /// @param sigmaBase The base volatility. Scaled by 1e18.
    /// @param quadraticPowerLaw Whether to use a quadratic or linear power law.
    /// @param initialSigmaRatio The initial sigma ratio (M_down/M_up). Scaled by 1e18.
    /// @param varianceScaling Whether to apply variance scaling to normalize total volatility.
    /// @param decay The EMA decay factor. Scaled by 1e18 (cumulative when set to 1).
    /// @param scalingFactor The scaling factor for z steps. Scaled by 1e18.
    /// @param steepness The steepness of the sigmoid function used to convert between z & index values. Scaled by 1e18.
    /// @param lower The lower bound of the index value.
    /// @param upper The upper bound of the index value.
    /// @param initialIndex The initial index value.
    /// @return lbcgbm The newly created LBCGBM index engine.
    function createIndexEngine(
        uint256 sigmaBase,
        bool quadraticPowerLaw,
        uint256 initialSigmaRatio,
        bool varianceScaling,
        uint256 decay,
        uint256 scalingFactor,
        uint256 steepness,
        uint256 lower,
        uint256 upper,
        uint256 initialIndex
    ) external returns (LBCGBM) {
        return new LBCGBM(
            sigmaBase,
            quadraticPowerLaw,
            initialSigmaRatio,
            varianceScaling,
            decay,
            scalingFactor,
            steepness,
            lower,
            upper,
            initialIndex
        );
    }
}
