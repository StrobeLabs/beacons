// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {ITransform} from "../../../interfaces/ITransform.sol";
import {EXP_OVERFLOW, EXP_UNDERFLOW} from "../../../libraries/Constants.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "solady/utils/SafeCastLib.sol";

/// @title Unbounded
/// @notice A transform that calculates an unbounded index value from a z-space index.
/// @dev NEUTRALITY CAVEAT: index = initialIndex * e^z is NOT a martingale for a zero-mean z process --
///      E[e^dz] > 1 for any nonconstant zero-mean dz (Jensen), so a base function balanced only in z-space
///      (e.g. CGBM's E[dz] == 0) produces a systematic upward index drift that grows with the per-update move
///      size. Base functions feeding this transform should be calibrated for price-space neutrality
///      (E[e^dz] == 1) or have their move ranges restricted; otherwise prefer the Bounded transform.
contract Unbounded is ITransform {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice Thrown when the initial index is zero.
    error InvalidInitialIndex();
    /// @notice Thrown when index is zero.
    error InvalidIndex();
    /// @notice Thrown when the z-space index is outside the safe exponentiation range.
    error ZSpaceOutOfRange();

    /// @notice The initial index value.
    uint256 public immutable INITIAL_INDEX;

    /// @dev The initial index should be the same as the initial index of the beacon.
    constructor(uint256 initialIndex) {
        if (initialIndex == 0) revert InvalidInitialIndex();
        INITIAL_INDEX = initialIndex;
    }

    /// @inheritdoc ITransform
    function toIndex(int256 zSpaceIndex) external view returns (uint256) {
        // revert rather than silently saturate: an "unbounded" transform must not freeze the
        // market-facing index while the base function keeps accumulating latent z-space movement
        if (zSpaceIndex < EXP_UNDERFLOW || zSpaceIndex > EXP_OVERFLOW) revert ZSpaceOutOfRange();
        // index = initialIndex * e^z
        return INITIAL_INDEX.mulWad(zSpaceIndex.expWad().toUint256());
    }

    /// @inheritdoc ITransform
    function toZSpace(uint256 index) external view returns (int256) {
        if (index == 0) revert InvalidIndex();
        return index.divWad(INITIAL_INDEX).toInt256().lnWad();
    }
}
