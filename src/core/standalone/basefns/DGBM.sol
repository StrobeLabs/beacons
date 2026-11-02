// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";

import { IBaseFn } from "../../../interfaces/IBaseFn.sol";

import { WAD } from "../../../libraries/Constants.sol";

import { CallerBound } from "../../base/CallerBound.sol";

/// @title DGBM
/// @notice Converts a binary classification into a log return.
contract DGBM is CallerBound, IBaseFn {
    using FixedPointMathLib for *;
    using SafeCastLib for uint256;

    /// @notice The base volatility is zero.
    error InvalidSigmaBase();
    /// @notice Thrown when scalingFactor == 0.
    error InvalidScalingFactor();
    /// @notice Thrown when decay == 0 || decay > WAD.
    error InvalidDecay();
    /// @notice The initial positive rate is zero or at least WAD.
    error InvalidPositiveRate();
    /// @notice The product of base volatility and its multiplier rounds to zero.
    error InvalidScaledSigmaBase();

    /// @notice Base volatility after applying the scaling factor, in WAD.
    uint256 public immutable SCALED_SIGMA_BASE;
    /// @notice Fraction of each class count retained per report, in WAD. WAD keeps the full count.
    uint256 public immutable DECAY;

    /// @notice Decay-adjusted positive classification count. Scaled by WAD.
    uint256 public nUp;
    /// @notice Decay-adjusted negative classification count. Scaled by WAD.
    uint256 public nDown;
    /// @notice Log of the expected price multiplier for the last update, in signed WAD. The unbounded beacon
    /// subtracts this correction from the log return.
    int256 public override driftCorrection;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Sets the volatility parameters and seeds both class counts.
    /// @dev Only the binder can bind the base function to its caller.
    /// @param sigmaBase The base per-report volatility parameter, scaled by 1e18.
    /// @param scalingFactor The multiplier applied to base volatility, scaled by 1e18.
    /// @param decay The fraction of prior state retained per accepted report, scaled by 1e18.
    /// @param initialPositiveRate The initial positive-class rate, strictly between zero and 1e18.
    /// @param binder The address permitted to bind this component to its parent.
    constructor(
        uint256 sigmaBase,
        uint256 scalingFactor,
        uint256 decay,
        uint256 initialPositiveRate,
        address binder
    )
        CallerBound(binder)
    {
        require(sigmaBase != 0, InvalidSigmaBase());
        require(scalingFactor != 0, InvalidScalingFactor());
        require(decay != 0 && decay <= WAD, InvalidDecay());
        require(initialPositiveRate != 0 && initialPositiveRate < WAD, InvalidPositiveRate());

        SCALED_SIGMA_BASE = sigmaBase.mulWad(scalingFactor);
        require(SCALED_SIGMA_BASE != 0, InvalidScaledSigmaBase());
        DECAY = decay;

        // The initial class counts sum to one observation.
        nUp = initialPositiveRate;
        nDown = WAD - initialPositiveRate;
    }

    /*//////////////////////////////////////////////////////////////////////////
                               COMPONENT INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IBaseFn
    function zDelta(uint256 prediction) external override returns (int256) {
        _checkAuthorizedCaller();

        require(prediction == 0 || prediction == WAD, InvalidPrediction());
        bool pos = prediction == WAD;

        // Use the decayed counts to calculate the correction before adding the new observation.
        uint256 aUp = DECAY.mulWad(nUp);
        uint256 aDown = DECAY.mulWad(nDown);

        driftCorrection = _driftCorrection(aUp, aDown);

        nUp = aUp;
        nDown = aDown;
        pos ? nUp += WAD : nDown += WAD;

        uint256 posRate = nUp.divWad(nUp + nDown);

        return pos ? SCALED_SIGMA_BASE.mulWad(WAD - posRate).toInt256() : -SCALED_SIGMA_BASE.mulWad(posRate).toInt256();
    }

    /// @notice Calculates ln E[exp(dz)] from the two possible returns and their probabilities before the
    /// report. The binary distribution gives a closed-form correction.
    function _driftCorrection(uint256 aUp, uint256 aDown) private view returns (int256) {
        uint256 n = aUp + aDown;
        // If both counts round to zero, either outcome produces a zero return.
        if (n == 0) return 0;
        // Each possible return uses its own post-update class rate. The probability weights use the
        // pre-update counts.
        int256 upRet = SCALED_SIGMA_BASE.mulWad(aDown.divWad(n + WAD)).toInt256();
        int256 downRet = -SCALED_SIGMA_BASE.mulWad(aUp.divWad(n + WAD)).toInt256();
        uint256 p = aUp.divWad(n);
        uint256 mgf = p.mulWad(uint256(upRet.expWad())) + (WAD - p).mulWad(uint256(downRet.expWad()));
        return mgf.toInt256().lnWad();
    }
}
