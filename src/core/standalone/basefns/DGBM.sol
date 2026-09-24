// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "@solady/src/utils/SafeCastLib.sol";

import {IBaseFn} from "../../../interfaces/IBaseFn.sol";
import {WAD} from "../../../libraries/Constants.sol";
import {CallerBound} from "../../base/CallerBound.sol";

/// @title DGBM
/// @notice A base function that transforms a binary classification into a log return.
contract DGBM is CallerBound, IBaseFn {
    using FixedPointMathLib for *;
    using SafeCastLib for uint256;

    /// @notice Thrown when the sigmaBase == 0.
    error InvalidSigmaBase();
    /// @notice Thrown when scalingFactor == 0.
    error InvalidScalingFactor();
    /// @notice Thrown when decay == 0 || decay > WAD.
    error InvalidDecay();
    /// @notice Thrown when positiveRate == 0 || positiveRate >= WAD.
    error InvalidPositiveRate();
    /// @notice Thrown when the derived SCALED_SIGMA_BASE rounds to zero (dust sigmaBase * scalingFactor),
    ///         which would make every update return a zero z-space delta.
    error InvalidScaledSigmaBase();

    /// @notice The base volatility scaled by scalingFactor. Scaled by WAD.
    uint256 public immutable SCALED_SIGMA_BASE;
    /// @notice EMA decay factor. Scaled by WAD (cumulative when set to 1).
    uint256 public immutable DECAY;

    /// @notice Decay-adjusted positive classification count. Scaled by WAD.
    uint256 public nUp;
    /// @notice Decay-adjusted negative classification count. Scaled by WAD.
    uint256 public nDown;
    /// @notice Per-update price-neutral (Itô) correction c_t from the last zDelta, for the unbounded
    ///         pairing. The beacon subtracts it so E[exp(dz - c_t) | F] = 1. Scaled by WAD (signed).
    int256 public driftCorrection;

    /// @dev All scalar parameters are scaled by WAD. `binder` is the only address allowed to call bind().
    constructor(uint256 sigmaBase, uint256 scalingFactor, uint256 decay, uint256 initialPositiveRate, address binder)
        CallerBound(binder)
    {
        if (sigmaBase == 0) revert InvalidSigmaBase();
        if (scalingFactor == 0) revert InvalidScalingFactor();
        // decay == 0 clears prior counts on every update, making the base function inert
        if (decay == 0 || decay > WAD) revert InvalidDecay();
        if (initialPositiveRate == 0 || initialPositiveRate >= WAD) revert InvalidPositiveRate();

        SCALED_SIGMA_BASE = sigmaBase.mulWad(scalingFactor);
        // reject derived dust: a zero SCALED_SIGMA_BASE silently never moves the index
        if (SCALED_SIGMA_BASE == 0) revert InvalidScaledSigmaBase();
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

        // decay nUp and nDown to the pre-observation snapshot (F_{t-1}-measurable)
        uint256 aUp = DECAY.mulWad(nUp);
        uint256 aDown = DECAY.mulWad(nDown);

        // exact price-neutral (Itô) correction, priced off the snapshot before the sample is folded in
        driftCorrection = _driftCorrection(aUp, aDown);

        // fold the observation into the appropriate classification count
        nUp = aUp;
        nDown = aDown;
        pos ? nUp += WAD : nDown += WAD;

        // positiveRate = nUp / (nUp + nDown)
        uint256 posRate = nUp.divWad(nUp + nDown);

        // symmetric return formula: linear in posRate, eliminates Jensen drift
        // positive: sigmaBase * scalingFactor * (1 - positiveRate)
        // negative: -sigmaBase * scalingFactor * positiveRate
        return pos ? SCALED_SIGMA_BASE.mulWad(WAD - posRate).toInt256() : -SCALED_SIGMA_BASE.mulWad(posRate).toInt256();
    }

    /// @notice Exact price-neutral (Itô) correction c_t = ln E[exp(dz) | F_{t-1}] from the pre-observation
    ///         masses. Both counterfactual branch returns are F_{t-1}-measurable, so the two-point log-MGF is
    ///         closed form (the discrete -σ²/2). DGBM applies no variance scaling, so this is exact.
    function _driftCorrection(uint256 aUp, uint256 aDown) private view returns (int256) {
        uint256 n = aUp + aDown;
        // A near-memoryless DECAY can round both post-decay masses to zero, leaving no directional history to
        // price from. Both branch returns are then zero (their numerators aUp, aDown are zero), so the update
        // is a no-op and its correction is zero; return early to avoid dividing by n == 0 in the prior below.
        if (n == 0) return 0;
        // counterfactual branch returns: up = SCALED_SIGMA_BASE * aDown/(n+WAD), down = -SCALED_SIGMA_BASE * aUp/(n+WAD)
        int256 upRet = SCALED_SIGMA_BASE.mulWad(aDown.divWad(n + WAD)).toInt256();
        int256 downRet = -SCALED_SIGMA_BASE.mulWad(aUp.divWad(n + WAD)).toInt256();
        uint256 p = aUp.divWad(n);
        // c = ln( p * e^up + (1 - p) * e^down )
        uint256 mgf = p.mulWad(uint256(upRet.expWad())) + (WAD - p).mulWad(uint256(downRet.expWad()));
        return mgf.toInt256().lnWad();
    }
}
