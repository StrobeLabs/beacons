// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBaseFn} from "../../../interfaces/IBaseFn.sol";
import {WAD} from "../../../libraries/Constants.sol";
import {CallerBound} from "../../base/CallerBound.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "solady/utils/SafeCastLib.sol";

/// @title DGBM
/// @notice A base function that transforms a binary classification into a log return.
contract DGBM is CallerBound, IBaseFn {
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
    /// @notice EMA decay factor. Scaled by WAD (cumulative when set to 1).
    uint256 public immutable DECAY;

    /// @notice Decay-adjusted positive classification count. Scaled by WAD.
    uint256 public nUp;
    /// @notice Decay-adjusted negative classification count. Scaled by WAD.
    uint256 public nDown;

    /// @dev All scalar parameters are scaled by WAD. `binder` is the only address allowed to call bind().
    constructor(uint256 sigmaBase, uint256 scalingFactor, uint256 decay, uint256 initialPositiveRate, address binder)
        CallerBound(binder)
    {
        if (sigmaBase == 0) revert InvalidSigmaBase();
        if (scalingFactor == 0) revert InvalidScalingFactor();
        if (decay > WAD) revert InvalidDecay();
        if (initialPositiveRate == 0 || initialPositiveRate >= WAD) revert InvalidPositiveRate();

        SCALED_SIGMA_BASE = sigmaBase.mulWad(scalingFactor);
        DECAY = decay;

        // derive nUp & nDown from positiveRate = nUp / (nUp + nDown)
        nUp = initialPositiveRate;
        nDown = WAD - initialPositiveRate;
    }

    /// @inheritdoc IBaseFn
    function zDelta(uint256 prediction) external returns (int256) {
        _checkAuthorizedCaller();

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

        // symmetric return formula: linear in posRate, eliminates Jensen drift
        // positive: sigmaBase * scalingFactor * (1 - positiveRate)
        // negative: -sigmaBase * scalingFactor * positiveRate
        return pos ? SCALED_SIGMA_BASE.mulWad(WAD - posRate).toInt256() : -SCALED_SIGMA_BASE.mulWad(posRate).toInt256();
    }
}
