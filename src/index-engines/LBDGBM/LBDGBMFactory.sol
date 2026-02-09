// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {LBDGBM} from "./LBDGBM.sol";

/// @title LBDGBMFactory
/// @notice A factory for creating LBDGBM index engines.
contract LBDGBMFactory {
    /// @notice Creates a new LBDGBM index engine.
    /// @param threshold The threshold determining whether a measurement is positive or negative. Scaled by 1e18.
    /// @param sigmaBase Base z step size per update. Scaled by 1e18.
    /// @param initialPositiveRate The initial positive rate for EMA tracking. Must be in (0,1). Scaled by 1e18.
    /// @param decay The EMA decay factor. Scaled by 1e18 (cumulative when set to 1).
    /// @param scalingFactor A pure multiplier applied to z steps. Scaled by 1e18.
    /// @param steepness The steepness of the sigmoid function used to convert between z & index values. Scaled by 1e18.
    /// @param lower The lower bound of the index value.
    /// @param upper The upper bound of the index value.
    /// @param initialIndex The initial index value.
    /// @return lbdgbm The newly created LBDGBM index engine.
    function createIndexEngine(
        uint256 threshold,
        uint256 sigmaBase,
        uint256 initialPositiveRate,
        uint256 decay,
        uint256 scalingFactor,
        uint256 steepness,
        uint256 lower,
        uint256 upper,
        uint256 initialIndex
    ) external returns (LBDGBM) {
        return new LBDGBM(
            threshold, sigmaBase, initialPositiveRate, decay, scalingFactor, steepness, lower, upper, initialIndex
        );
    }
}
