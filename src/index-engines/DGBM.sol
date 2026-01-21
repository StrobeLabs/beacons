// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IIndexEngine} from "../interfaces/IIndexEngine.sol";
import {UINT_Q96, WAD} from "../libraries/Constants.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "solady/utils/SafeCastLib.sol";

// @title DGBM
/// @notice An index engine that updates the index according to a DGBM model.
contract DGBM is IIndexEngine {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice Thrown when the threshold is outside [0-1]
    error InvalidThreshold();

    /// @notice Thrown when the sigmaBase == 0
    error InvalidSigmaBase();

    /// @notice Thrown when the positiveRate is outside [0-1]
    error InvalidPositiveRate();

    /// @notice Thrown when the scalingFactor == 0
    error InvalidScalingFactor();

    /// @notice Thrown when a measurement is outside [0-1]
    error InvalidMeasurement();

    /// @notice The threshold determining whether a measurement is positive or negative.
    /// @dev Scaled by 2^96.
    uint256 public immutable THRESHOLD;

    /// @notice The factor index is multiplied by on a positive measurement
    /// @dev Scaled by 1e18.
    uint256 public immutable FACTOR_UP;

    /// @notice The factor index is multiplied by on a negative measurement
    /// @dev Scaled by 1e18.
    uint256 public immutable FACTOR_DOWN;

    /// @param threshold The threshold determining whether a measurement is positive or negative. Scaled by 2^96.
    /// @param sigmaBase Base log step size per update. Scaled by 1e18.
    /// @param positiveRate The assumed probability of a positive measurement. Used to rebalance up/down step sizes so
    /// the expected log step is ~0 when the observed positive rate matches this value. Scaled by 1e18.
    /// @param scalingFactor A pure multiplier applied to log steps. Does not impact class imbalance. Scaled by 1e18.
    constructor(uint256 threshold, uint256 sigmaBase, uint256 positiveRate, uint256 scalingFactor) {
        if (threshold > UINT_Q96) revert InvalidThreshold();
        if (sigmaBase == 0) revert InvalidSigmaBase();
        if (positiveRate > WAD) revert InvalidPositiveRate();
        if (scalingFactor == 0) revert InvalidScalingFactor();

        THRESHOLD = threshold;

        // scaledSigmaBase = sigmaBase * scalingFactor
        uint256 scaledSigmaBase = sigmaBase.mulWad(scalingFactor);

        // FACTOR_UP = e^[scaledSigmaBase * (1 - positiveRate) / positiveRate]
        FACTOR_UP = scaledSigmaBase.fullMulDiv(WAD - positiveRate, positiveRate).toInt256().expWad().toUint256();

        // FACTOR_DOWN = e^[-scaledSigmaBase]
        FACTOR_DOWN = (-scaledSigmaBase.toInt256()).expWad().toUint256();
    }

    /// @inheritdoc IIndexEngine
    function nextIndex(uint256 index, uint256 measurement) external view returns (uint256) {
        if (measurement > UINT_Q96) revert InvalidMeasurement();

        // nextIndex = index * factor
        // factor = FACTOR_UP   | measurement > THRESHOLD
        //        = FACTOR_DOWN | measurement <= THRESHOLD
        return index.mulWad(measurement > THRESHOLD ? FACTOR_UP : FACTOR_DOWN);
    }
}
