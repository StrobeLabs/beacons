// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IGroupIndexEngine} from "../../interfaces/IGroupIndexEngine.sol";
import {WAD} from "../../libraries/Constants.sol";
import {Softmax} from "../../libraries/Softmax.sol";
import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "@solady/src/utils/SafeCastLib.sol";

/// @title SimplexDGBM
/// @notice A Simplex Discrete Group Bayesian Model index engine
/// @dev Maintains z-values per class. Winner-take-all updates: winning class gets z-step.
///      Outputs softmax(steepness * z) ensuring sum(indices) = 1.
contract SimplexDGBM is IGroupIndexEngine {
    using FixedPointMathLib for uint256;
    using FixedPointMathLib for int256;
    using SafeCastLib for uint256;
    using SafeCastLib for int256;

    /// @notice Thrown when classCount == 0
    error InvalidClassCount();
    /// @notice Thrown when sigmaBase == 0
    error InvalidSigmaBase();
    /// @notice Thrown when scaleFactor == 0
    error InvalidScaleFactor();
    /// @notice Thrown when steepness == 0
    error InvalidSteepness();
    /// @notice Thrown when classProbs length doesn't match classCount
    error InvalidClassProbsLength();
    /// @notice Thrown when classProbs don't sum to WAD
    error InvalidClassProbsSum();
    /// @notice Thrown when a classProb is 0
    error InvalidClassProb();
    /// @notice Thrown when irrelevantClass >= classCount (and not type(uint256).max)
    error InvalidIrrelevantClass();
    /// @notice Thrown when measurements length doesn't match classCount
    error InvalidMeasurementsLength();

    /// @notice Number of classes
    uint256 public immutable CLASS_COUNT;
    /// @notice Base volatility. Scaled by 1e18.
    uint256 public immutable SIGMA_BASE;
    /// @notice Scaling factor for z steps. Scaled by 1e18.
    uint256 public immutable SCALE_FACTOR;
    /// @notice Steepness of softmax output. Scaled by 1e18.
    int256 public immutable STEEPNESS;
    /// @notice Index of irrelevant class (type(uint256).max if none)
    uint256 public immutable IRRELEVANT_CLASS;

    /// @notice Baseline class probabilities. Scaled by 1e18.
    uint256[] private _classProbs;
    /// @notice Internal latent state per class. Scaled by 1e18.
    int256[] private _z;

    /// @param numClasses Number of classes
    /// @param sigmaBase Base volatility. Scaled by 1e18.
    /// @param scaleFactor Scaling factor for z steps. Scaled by 1e18.
    /// @param steepness Steepness of softmax output. Scaled by 1e18.
    /// @param initialClassProbs Baseline class probabilities. Scaled by 1e18, must sum to WAD.
    /// @param irrelevantClass Index of irrelevant class (type(uint256).max if none)
    constructor(
        uint256 numClasses,
        uint256 sigmaBase,
        uint256 scaleFactor,
        uint256 steepness,
        uint256[] memory initialClassProbs,
        uint256 irrelevantClass
    ) {
        if (numClasses == 0) revert InvalidClassCount();
        if (sigmaBase == 0) revert InvalidSigmaBase();
        if (scaleFactor == 0) revert InvalidScaleFactor();
        if (steepness == 0) revert InvalidSteepness();
        if (initialClassProbs.length != numClasses) revert InvalidClassProbsLength();
        if (irrelevantClass != type(uint256).max && irrelevantClass >= numClasses) revert InvalidIrrelevantClass();

        // Validate initialClassProbs sum to WAD and none are zero
        uint256 sum = 0;
        for (uint256 i = 0; i < numClasses; i++) {
            if (initialClassProbs[i] == 0) revert InvalidClassProb();
            sum += initialClassProbs[i];
        }
        if (sum != WAD) revert InvalidClassProbsSum();

        CLASS_COUNT = numClasses;
        SIGMA_BASE = sigmaBase;
        SCALE_FACTOR = scaleFactor;
        STEEPNESS = steepness.toInt256();
        IRRELEVANT_CLASS = irrelevantClass;
        _classProbs = initialClassProbs;

        // Initialize z-values to 0 (uniform starting point for softmax)
        _z = new int256[](numClasses);
    }

    /// @inheritdoc IGroupIndexEngine
    function nextIndices(uint256[] calldata measurements) external returns (uint256[] memory) {
        if (measurements.length != CLASS_COUNT) revert InvalidMeasurementsLength();

        // Find winning class (argmax of measurements)
        uint256 winningClass = Softmax.argmax(measurements);

        // Only update if winning class is not the irrelevant class
        if (winningClass != IRRELEVANT_CLASS) {
            // z_step = scale_factor * sigma_base / class_prob[winner]
            // Higher z_step for rarer classes (lower prior probability)
            uint256 zStep = SCALE_FACTOR.mulWad(SIGMA_BASE).divWad(_classProbs[winningClass]);
            _z[winningClass] += zStep.toInt256();
        }

        return _computeIndices();
    }

    /// @inheritdoc IGroupIndexEngine
    function indices() external view returns (uint256[] memory) {
        return _computeIndices();
    }

    /// @inheritdoc IGroupIndexEngine
    function classCount() external view returns (uint256) {
        return CLASS_COUNT;
    }

    /// @notice Returns the baseline class probabilities
    /// @return probs Array of class probabilities
    function classProbs() external view returns (uint256[] memory) {
        return _classProbs;
    }

    /// @notice Returns the current z-values
    /// @return zValues Array of z-values per class
    function zValues() external view returns (int256[] memory) {
        return _z;
    }

    /// @dev Computes indices as softmax(steepness * z)
    function _computeIndices() internal view returns (uint256[] memory) {
        int256[] memory scaledZ = new int256[](CLASS_COUNT);
        for (uint256 i = 0; i < CLASS_COUNT; i++) {
            scaledZ[i] = _z[i].sMulWad(STEEPNESS);
        }
        return Softmax.compute(scaledZ);
    }
}
