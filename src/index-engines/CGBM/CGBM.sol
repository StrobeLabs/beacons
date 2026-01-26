// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IIndexEngine} from "../../interfaces/IIndexEngine.sol";
import {HALF_WAD, INT_HALF_WAD, WAD} from "../../libraries/Constants.sol";
import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "@solady/src/utils/SafeCastLib.sol";

/// @title CGBMBeacon
/// @notice A Continuous GBM index engine.
contract CGBM is IIndexEngine {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice The base volatility. Scaled by 1e18.
    uint256 public immutable SIGMA_BASE;
    /// @notice Power law exponent. False for linear (z^1), true for quadratic (z^2).
    bool public immutable QUADRATIC_POWER_LAW;
    /// @notice Minimum magnitude floor. Scaled by 1e18.
    uint256 public immutable FLOOR;
    /// @notice (1 - floor). Scaled by 1e18.
    uint256 public immutable ONE_MINUS_FLOOR;
    /// @notice EMA decay factor. Scaled by 1e18 (cumulative when set to 1).
    uint256 public immutable DECAY;
    /// @notice The scaling factor for log returns. Scaled by 1e18.
    uint256 public immutable SCALING_FACTOR;

    /// @notice Weighted sum of up magnitudes. Scaled by 1e18.
    uint256 public mUpWeighted;
    /// @notice Weighted sum of down magnitudes. Scaled by 1e18.
    uint256 public mDownWeighted;

    /// @notice Thrown when sigmaBase == 0.
    error InvalidSigmaBase();
    /// @notice Thrown when floor >= 1.
    error InvalidFloor();
    /// @notice Thrown when decay > 1.
    error InvalidDecay();
    /// @notice Thrown when scalingFactor == 0.
    error InvalidScalingFactor();
    /// @notice Thrown when the measurement is outside [0,1].
    error InvalidMeasurement();

    /// @param sigmaBase The base volatility. Scaled by 1e18.
    /// @param quadraticPowerLaw Whether to use a quadratic or linear power law.
    /// @param floor The minimum magnitude floor. Scaled by 1e18.
    /// @param decay The EMA decay factor. Scaled by 1e18 (cumulative when set to 1).
    /// @param scalingFactor The scaling factor for log returns. Scaled by 1e18.
    constructor(uint256 sigmaBase, bool quadraticPowerLaw, uint256 floor, uint256 decay, uint256 scalingFactor) {
        if (sigmaBase == 0) revert InvalidSigmaBase();
        if (floor >= WAD) revert InvalidFloor();
        if (decay > WAD) revert InvalidDecay();
        if (scalingFactor == 0) revert InvalidScalingFactor();

        SIGMA_BASE = sigmaBase;
        QUADRATIC_POWER_LAW = quadraticPowerLaw;
        FLOOR = floor;
        ONE_MINUS_FLOOR = WAD - floor;
        DECAY = decay;
        SCALING_FACTOR = scalingFactor;
    }

    /// @inheritdoc IIndexEngine
    function nextIndex(uint256 index, uint256 measurement) external returns (uint256) {
        if (measurement > WAD) revert InvalidMeasurement();
        bool up = measurement > HALF_WAD;

        // Normalize measurement from [0, 1] -> [-1, 1], then take absolute value (|z| = 2 * |measurement - 0.5|)
        uint256 absZ = 2 * (measurement.toInt256() - INT_HALF_WAD).abs();

        // |z|^α = |z|^2 if quadratic; = z^1 = z if linear
        uint256 zPowAlpha = QUADRATIC_POWER_LAW ? absZ.mulWad(absZ) : absZ;
        // floor + (1 - floor) * |z|^α
        uint256 magnitude = FLOOR + ONE_MINUS_FLOOR.mulWad(zPowAlpha);

        // mUpWeighted = decay * mUpWeighted
        mUpWeighted = DECAY.mulWad(mUpWeighted);
        // mDownWeighted = decay * mDownWeighted
        mDownWeighted = DECAY.mulWad(mDownWeighted);

        // add magnitude to the side that the measurement was classified to (neutral treated as down)
        up ? mUpWeighted += magnitude : mDownWeighted += magnitude;

        // magnitude * sigmaBase * scalingFactor
        uint256 baseMove = magnitude.mulWad(SIGMA_BASE).mulWad(SCALING_FACTOR);
        int256 logReturn;
        if (up) {
            // if either side is empty, sigmaRatio = 1 for symmetry
            // else, sigmaRatio = mDownWeighted / mUpWeighted
            uint256 sigmaRatio;
            if (mUpWeighted == 0 || mDownWeighted == 0) sigmaRatio = WAD;
            else sigmaRatio = mDownWeighted.divWad(mUpWeighted);

            // logReturn = baseMove * ratio
            logReturn = baseMove.mulWad(sigmaRatio).toInt256();
        } else {
            // logReturn = -baseMove
            logReturn = -baseMove.toInt256();
        }

        // index * e^logReturn
        return index.mulWad(logReturn.expWad().toUint256());
    }
}
