// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {DGBM} from "./DGBM.sol";

/// @title DGBMFactory
/// @notice A factory for creating DGBM index engines.
contract DGBMFactory {
    /// @notice Creates a new DGBM index engine.
    /// @param threshold The threshold determining whether a measurement is positive or negative. Scaled by 1e18.
    /// @param sigmaBase Base log step size per update. Scaled by 1e18.
    /// @param positiveRate The assumed probability of a positive measurement. Used to rebalance up/down step sizes so
    /// the expected log step is ~0 when the observed positive rate matches this value. Scaled by 1e18.
    /// @param scalingFactor A pure multiplier applied to log steps. Does not impact class imbalance. Scaled by 1e18.
    /// @return dgbm The newly created DGBM index engine.
    function createIndexEngine(uint256 threshold, uint256 sigmaBase, uint256 positiveRate, uint256 scalingFactor)
        external
        returns (DGBM)
    {
        return new DGBM(threshold, sigmaBase, positiveRate, scalingFactor);
    }
}
