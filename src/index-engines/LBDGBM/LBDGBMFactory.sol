// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {LBDGBM} from "./LBDGBM.sol";

/// @title LBDGBMFactory
/// @notice A factory for creating LBDGBM index engines.
contract LBDGBMFactory {
    /// @notice Creates a new LBDGBM index engine.
    /// @param threshold The threshold determining whether a measurement is positive or negative. Scaled by 1e18.
    /// @param sigmaBase Base z step size per update. Scaled by 1e18.
    /// @param positiveRate The assumed probability of a positive measurement. Used to rebalance up/down step sizes so
    /// the expected step is ~0 when the observed positive rate matches this value. Scaled by 1e18.
    /// @param scalingFactor A pure multiplier applied to steps. Does not impact class imbalance. Scaled by 1e18.
    /// @param steepness The steepness of the sigmoid function used to convert between z & index values. Scaled by 1e18.
    /// @param lower The lower bound of the index value.
    /// @param upper The upper bound of the index value.
    /// @param initialIndex The initial index value.
    /// @return lbdgbm The newly created LBDGBM index engine.
    function createIndexEngine(
        uint256 threshold,
        uint256 sigmaBase,
        uint256 positiveRate,
        uint256 scalingFactor,
        uint256 steepness,
        uint256 lower,
        uint256 upper,
        uint256 initialIndex
    ) external returns (LBDGBM) {
        return new LBDGBM(threshold, sigmaBase, positiveRate, scalingFactor, steepness, lower, upper, initialIndex);
    }
}
