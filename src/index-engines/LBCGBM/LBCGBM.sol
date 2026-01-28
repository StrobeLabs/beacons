// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IIndexEngine} from "../../interfaces/IIndexEngine.sol";
import {HALF_WAD, INT_HALF_WAD, WAD, WEI} from "../../libraries/Constants.sol";
import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "@solady/src/utils/SafeCastLib.sol";

/// @title LBCGBM
/// @notice A Logit-Bounded Continuous GBM index engine.
contract LBCGBM is IIndexEngine {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice Thrown when sigmaBase == 0.
    error InvalidSigmaBase();
    /// @notice Thrown when floor >= 1.
    error InvalidFloor();
    /// @notice Thrown when decay > 1.
    error InvalidDecay();
    /// @notice Thrown when scalingFactor == 0.
    error InvalidScalingFactor();
    /// @notice Thrown when steepness == 0.
    error InvalidSteepness();
    /// @notice Thrown when lower >= upper.
    error InvalidBounds();
    /// @notice Thrown when initialIndex is outside bounds.
    error InvalidInitialIndex();
    /// @notice Thrown when measurement is outside [0,1].
    error InvalidMeasurement();

    /// @notice Difference between WAD and WEI (1e18 - 1). Helps clamp values in [0,1] away from 1 to keep lnWad safe.
    uint256 public constant WAD_MINUS_WEI = WAD - WEI;

    /// @notice Lower clamp for inputs to expWad.
    int256 public constant EXP_UNDERFLOW = -45e18;
    /// @notice Upper clamp for inputs to expWad.
    int256 public constant EXP_OVERFLOW = 45e18;

    /// @notice The base volatility. Scaled by 1e18.
    uint256 public immutable SIGMA_BASE;
    /// @notice Power law exponent. False for linear (|z|^1), true for quadratic (|z|^2).
    bool public immutable QUADRATIC_POWER_LAW;
    /// @notice Minimum magnitude floor. Scaled by 1e18.
    uint256 public immutable FLOOR;
    /// @notice (1 - floor). Scaled by 1e18.
    uint256 public immutable ONE_MINUS_FLOOR;
    /// @notice EMA decay factor. Scaled by 1e18 (cumulative when set to 1).
    uint256 public immutable DECAY;
    /// @notice The scaling factor for z steps. Scaled by 1e18.
    uint256 public immutable SCALING_FACTOR;
    /// @notice Steepness of the sigmoid function used to convert between z and index values. Scaled by 1e18.
    int256 public immutable STEEPNESS;
    /// @notice Lower bound of the index value.
    uint256 public immutable LOWER;
    /// @notice Difference between upper and lower bound of the index value (UPPER - LOWER).
    uint256 public immutable BOUND_RANGE;

    /// @notice Weighted sum of up magnitudes. Scaled by 1e18.
    uint256 public mUpWeighted;
    /// @notice Weighted sum of down magnitudes. Scaled by 1e18.
    uint256 public mDownWeighted;

    /// @notice Internal latent state which is converted to an index value.
    int256 private _z;

    /// @param sigmaBase The base volatility. Scaled by 1e18.
    /// @param quadraticPowerLaw Whether to use a quadratic or linear power law.
    /// @param floor The minimum magnitude floor. Scaled by 1e18.
    /// @param decay The EMA decay factor. Scaled by 1e18 (cumulative when set to 1).
    /// @param scalingFactor The scaling factor for z steps. Scaled by 1e18.
    /// @param steepness The steepness of the sigmoid function used to convert between z & index values. Scaled by 1e18.
    /// @param lower The lower bound of the index value.
    /// @param upper The upper bound of the index value.
    /// @param initialIndex The initial index value.
    constructor(
        uint256 sigmaBase,
        bool quadraticPowerLaw,
        uint256 floor,
        uint256 decay,
        uint256 scalingFactor,
        uint256 steepness,
        uint256 lower,
        uint256 upper,
        uint256 initialIndex
    ) {
        if (sigmaBase == 0) revert InvalidSigmaBase();
        if (floor >= WAD) revert InvalidFloor();
        if (decay > WAD) revert InvalidDecay();
        if (scalingFactor == 0) revert InvalidScalingFactor();
        if (steepness == 0) revert InvalidSteepness();
        if (lower >= upper) revert InvalidBounds();
        if (initialIndex < lower || initialIndex > upper) revert InvalidInitialIndex();

        SIGMA_BASE = sigmaBase;
        QUADRATIC_POWER_LAW = quadraticPowerLaw;
        FLOOR = floor;
        ONE_MINUS_FLOOR = WAD - floor;
        DECAY = decay;
        SCALING_FACTOR = scalingFactor;
        STEEPNESS = steepness.toInt256();
        LOWER = lower;
        BOUND_RANGE = upper - lower;

        _z = indexToZ(initialIndex);
    }

    /// @inheritdoc IIndexEngine
    function nextIndex(uint256, uint256 measurement) external returns (uint256) {
        if (measurement > WAD) revert InvalidMeasurement();
        bool up = measurement > HALF_WAD;

        // Normalize measurement from [0, 1] -> [-1, 1], then take absolute value (|z| = 2 * |measurement - 0.5|)
        uint256 absZ = 2 * (measurement.toInt256() - INT_HALF_WAD).abs();

        // |z|^α = |z|^2 if quadratic; = |z|^1 = |z| if linear
        uint256 zPowAlpha = QUADRATIC_POWER_LAW ? absZ.mulWad(absZ) : absZ;
        // floor + (1 - floor) * |z|^α
        uint256 magnitude = FLOOR + ONE_MINUS_FLOOR.mulWad(zPowAlpha);

        // mUpWeighted = decay * mUpWeighted
        mUpWeighted = DECAY.mulWad(mUpWeighted);
        // mDownWeighted = decay * mDownWeighted
        mDownWeighted = DECAY.mulWad(mDownWeighted);

        // add magnitude to the side that the measurement was classified to (neutral treated as down)
        up ? mUpWeighted += magnitude : mDownWeighted += magnitude;

        // magnitude * sigmaBase
        uint256 baseStep = magnitude.mulWad(SIGMA_BASE);
        int256 zStep;
        if (up) {
            // if either side is empty, sigmaRatio = 1 for symmetry
            // else, sigmaRatio = mDownWeighted / mUpWeighted
            uint256 sigmaRatio;
            if (mUpWeighted == 0 || mDownWeighted == 0) sigmaRatio = WAD;
            else sigmaRatio = mDownWeighted.divWad(mUpWeighted);

            // zStep = baseStep * ratio
            zStep = baseStep.mulWad(sigmaRatio).toInt256();
        } else {
            // zStep = -baseStep
            zStep = -baseStep.toInt256();
        }

        // Apply scaling factor and update z
        _z += zStep.sMulWad(SCALING_FACTOR.toInt256());

        return zToIndex(_z);
    }

    /// @dev Converts an index value to the internal z value.
    /// @param index The index value.
    /// @return z The internal z value.
    function indexToZ(uint256 index) internal view returns (int256) {
        // p = (index - lower) / (upper - lower)
        uint256 p = (index - LOWER).divWad(BOUND_RANGE);
        p = p.clamp(WEI, WAD_MINUS_WEI); // clamp p to keep lnWad safe

        // logit = ln[p / (1 - p)]
        int256 logit = p.divWad(WAD - p).toInt256().lnWad();
        // z = logit / steepness
        return logit.sDivWad(STEEPNESS);
    }

    /// @dev Converts the internal z value to an index value.
    /// @param z The internal z value.
    /// @return index The index value.
    function zToIndex(int256 z) internal view returns (uint256) {
        // x = z * steepness
        int256 x = z.sMulWad(STEEPNESS);
        x = x.clamp(EXP_UNDERFLOW, EXP_OVERFLOW); // clamp x to keep expWad safe

        // s = sigmoid(x) = 1 / (1 + e^(-x))
        uint256 s = WAD.divWad(WAD + (-x).expWad().toUint256());
        // index = lower + (upper - lower) * s
        return LOWER + BOUND_RANGE.mulWad(s);
    }
}
