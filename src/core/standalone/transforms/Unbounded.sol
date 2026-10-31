// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";

import { ITransform } from "../../../interfaces/ITransform.sol";

import { EXP_OVERFLOW, EXP_UNDERFLOW } from "../../../libraries/Constants.sol";

/// @title Unbounded
/// @notice A transform that calculates an unbounded index value from a z-space index.
/// @dev PRICE-NEUTRALITY: index = initialIndex * e^z is not a martingale for a zero-mean z process, since
/// E[e^dz] > 1 for any nonconstant zero-mean dz (Jensen) -- the discrete image of the -σ²/2 Itô term.
/// This transform therefore opts into the price-neutral correction (correctsDrift == true): the beacon
/// subtracts the base function's per-update driftCorrection (c_t = ln E[e^dz | F]) before accumulating
/// z, so the published index is a martingale (E[exp(dz - c_t) | F] == 1). The correction lives in the
/// accumulation path, not here, because toIndex() is a pure function of z while the correction is a
/// per-update, path-dependent term.
contract Unbounded is ITransform {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @inheritdoc ITransform
    bool public constant override correctsDrift = true;

    /// @notice Thrown when the initial index is zero, or when the reachable output range over the safe
    /// z domain (initialIndex * e^z) would round to zero at the low end or exceed the supported
    /// index domain (uint128) at the high end.
    error InvalidInitialIndex();
    /// @notice Thrown when index is zero.
    error InvalidIndex();
    /// @notice Thrown when the z-space index is outside the safe exponentiation range.
    error ZSpaceOutOfRange();

    /// @notice The initial index value.
    uint256 public immutable INITIAL_INDEX;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Initializes Unbounded configuration.
    /// @dev The initial index should be the same as the initial index of the beacon.
    /// @param initialIndex The creator-supplied initial index, using the consumer's index scale.
    constructor(uint256 initialIndex) {
        require(initialIndex != 0, InvalidInitialIndex());
        // Validate the exact reachable output extremes over the safe z domain. A zero output breaks
        // invertibility (toZSpace(0) reverts) and publishes a price downstream systems treat as invalid;
        // an output above uint128 bricks consumers that narrow the index (perp accrual casts the beacon
        // index to uint128), freezing a live market.
        require(initialIndex.mulWad(EXP_UNDERFLOW.expWad().toUint256()) != 0, InvalidInitialIndex());
        require(initialIndex.mulWad(EXP_OVERFLOW.expWad().toUint256()) <= type(uint128).max, InvalidInitialIndex());
        INITIAL_INDEX = initialIndex;
    }

    /*//////////////////////////////////////////////////////////////////////////
                               COMPONENT INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc ITransform
    function toIndex(int256 zSpaceIndex) external view override returns (uint256) {
        // revert rather than silently saturate: an "unbounded" transform must not freeze the
        // market-facing index while the base function keeps accumulating latent z-space movement
        require(zSpaceIndex >= EXP_UNDERFLOW && zSpaceIndex <= EXP_OVERFLOW, ZSpaceOutOfRange());
        // index = initialIndex * e^z
        return INITIAL_INDEX.mulWad(zSpaceIndex.expWad().toUint256());
    }

    /// @inheritdoc ITransform
    function toZSpace(uint256 index) external view override returns (int256) {
        require(index != 0, InvalidIndex());
        return index.divWad(INITIAL_INDEX).toInt256().lnWad();
    }

    /// @inheritdoc ITransform
    /// @dev The safe exponentiation range; `toIndex` reverts outside it.
    function zBounds() external pure override returns (int256 minZ, int256 maxZ) {
        return (EXP_UNDERFLOW, EXP_OVERFLOW);
    }
}
