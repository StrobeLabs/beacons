// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {DGBM} from "./DGBM.sol";

/// @title DGBMFactory
/// @notice A factory for creating DGBM index engines.
contract DGBMFactory {
    /// @notice Creates a new DGBM index engine.
    /// @param threshold The threshold determining whether a measurement is positive or negative. Scaled by 1e18.
    /// @param sigmaBase Base log step size per update. Scaled by 1e18.
    /// @param initialPositiveRate The initial positive rate for EMA tracking. Must be in (0,1). Scaled by 1e18.
    /// @param decay The EMA decay factor. Scaled by 1e18 (cumulative when set to 1).
    /// @param scalingFactor A pure multiplier applied to log steps. Scaled by 1e18.
    /// @return dgbm The newly created DGBM index engine.
    function createIndexEngine(
        uint256 threshold,
        uint256 sigmaBase,
        uint256 initialPositiveRate,
        uint256 decay,
        uint256 scalingFactor
    ) external returns (DGBM) {
        return new DGBM(threshold, sigmaBase, initialPositiveRate, decay, scalingFactor);
    }
}
