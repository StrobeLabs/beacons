// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {GeometricMeanDominance} from "./GeometricMeanDominance.sol";

/// @title GeometricMeanDominanceFactory
/// @notice A factory for creating GeometricMeanDominance index engines.
contract GeometricMeanDominanceFactory {
    /// @notice Creates a new GeometricMeanDominance index engine.
    /// @param classCount Number of classes
    /// @param decayFast Decay factor for fast EMA. Scaled by 1e18.
    /// @param decaySlow Decay factor for slow EMA. Scaled by 1e18.
    /// @param alpha Smoothing constant for baseline calculation. Scaled by 1e18.
    /// @param outsideClass Index of outside/irrelevant class (type(uint256).max if none)
    /// @return geometricMeanDominance The newly created GeometricMeanDominance index engine.
    function createIndexEngine(
        uint256 classCount,
        uint256 decayFast,
        uint256 decaySlow,
        uint256 alpha,
        uint256 outsideClass
    ) external returns (GeometricMeanDominance) {
        return new GeometricMeanDominance(classCount, decayFast, decaySlow, alpha, outsideClass);
    }
}
