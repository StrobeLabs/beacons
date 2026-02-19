// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBaseFn} from "../../../interfaces/IBaseFn.sol";
import {WAD} from "../../../libraries/Constants.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "solady/utils/SafeCastLib.sol";

/// @title DGBM
/// @notice A base function that transforms a binary classification into a log return.
contract DGBM is IBaseFn {
    using FixedPointMathLib for *;
    using SafeCastLib for uint256;

    /// @notice Thrown when the sigmaBase == 0.
    error InvalidSigmaBase();
    /// @notice Thrown when scalingFactor == 0.
    error InvalidScalingFactor();
    /// @notice Thrown when decay > WAD.
    error InvalidDecay();
    /// @notice Thrown when positiveRate == 0 || positiveRate >= WAD.
    error InvalidPositiveRate();

    /// @notice The base volatility scaled by scalingFactor. Scaled by WAD.
    uint256 public immutable SCALED_SIGMA_BASE;
    /// @notice The base volatility scaled by scalingFactor and negated. Scaled by WAD.
    int256 public immutable NEG_SCALED_SIGMA_BASE;
    /// @notice EMA decay factor. Scaled by WAD (cumulative when set to 1).
    uint256 public immutable DECAY;

    /// @notice Decay-adjusted positive classification count. Scaled by WAD.
    uint256 public nUp;
    /// @notice Decay-adjusted negative classification count. Scaled by WAD.
    uint256 public nDown;

    /// @dev All parameters are scaled by WAD.
    constructor(uint256 sigmaBase, uint256 scalingFactor, uint256 decay, uint256 initialPositiveRate) {
        if (sigmaBase == 0) revert InvalidSigmaBase();
        if (scalingFactor == 0) revert InvalidScalingFactor();
        if (decay > WAD) revert InvalidDecay();
        if (initialPositiveRate == 0 || initialPositiveRate >= WAD) revert InvalidPositiveRate();

        SCALED_SIGMA_BASE = sigmaBase.mulWad(scalingFactor);
        NEG_SCALED_SIGMA_BASE = -SCALED_SIGMA_BASE.toInt256();
        DECAY = decay;

        // derive nUp & nDown from positiveRate = nUp / (nUp + nDown)
        nUp = initialPositiveRate;
        nDown = WAD - initialPositiveRate;
    }

    /// @inheritdoc IBaseFn
    function zDelta(uint256 prediction) external returns (int256) {
        // determine if prediction is negative, positive, or invalid
        bool pos;
        if (prediction == 0) pos = false;
        else if (prediction == WAD) pos = true;
        else revert InvalidPrediction();

        // decay nUp and nDown, then increment the appropriate classification count
        nUp = DECAY.mulWad(nUp);
        nDown = DECAY.mulWad(nDown);
        pos ? nUp += WAD : nDown += WAD;

        // positiveRate = nUp / (nUp + nDown)
        uint256 posRate = nUp.divWad(nUp + nDown);

        // zDelta =
        // positive: sigmaBase * scalingFactor * (1 - positiveRate) / positiveRate
        // negative: -sigmaBase * scalingFactor
        return pos ? SCALED_SIGMA_BASE.mulWad(WAD - posRate).divWad(posRate).toInt256() : NEG_SCALED_SIGMA_BASE;
    }
}
