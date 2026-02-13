// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {SimplexCGBM} from "./SimplexCGBM.sol";

/// @title SimplexCGBMFactory
/// @notice A factory for creating SimplexCGBM index engines.
contract SimplexCGBMFactory {
    /// @notice Creates a new SimplexCGBM index engine.
    /// @param classCount Number of classes
    /// @param sigmaBase Base volatility. Scaled by 1e18.
    /// @param scaleFactor Scaling factor for z steps. Scaled by 1e18.
    /// @param steepness Steepness of softmax output. Scaled by 1e18.
    /// @param classProbs Baseline class probabilities. Scaled by 1e18, must sum to WAD.
    /// @param irrelevantClass Index of irrelevant class (type(uint256).max if none)
    /// @return simplexCGBM The newly created SimplexCGBM index engine.
    function createIndexEngine(
        uint256 classCount,
        uint256 sigmaBase,
        uint256 scaleFactor,
        uint256 steepness,
        uint256[] memory classProbs,
        uint256 irrelevantClass
    ) external returns (SimplexCGBM) {
        return new SimplexCGBM(classCount, sigmaBase, scaleFactor, steepness, classProbs, irrelevantClass);
    }
}
