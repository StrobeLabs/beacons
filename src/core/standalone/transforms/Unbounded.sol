// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";

import { ITransform } from "../../../interfaces/ITransform.sol";

import { EXP_OVERFLOW, EXP_UNDERFLOW } from "../../../libraries/Constants.sol";

/// @title Unbounded
/// @notice Returns initialIndex multiplied by exp(z).
/// @dev Exponentiation gives a varying zero-mean log return a positive expected price drift. The beacon
/// subtracts the base function's correction before accumulating z. DGBM evaluates the binary log moment, and
/// CGBM approximates it to second order.
contract Unbounded is ITransform {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @inheritdoc ITransform
    bool public constant override correctsDrift = true;

    /// @notice The initial index is zero, the smallest reachable index rounds to zero, or the largest exceeds
    /// uint128.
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

    /// @notice Sets the index at z = 0.
    /// @dev Use the same initial index when deploying the beacon.
    /// @param initialIndex The creator-supplied initial index, using the consumer's index scale.
    constructor(uint256 initialIndex) {
        require(initialIndex != 0, InvalidInitialIndex());
        // A zero index has no logarithmic inverse. Perp accrual requires the largest index to fit uint128.
        require(initialIndex.mulWad(EXP_UNDERFLOW.expWad().toUint256()) != 0, InvalidInitialIndex());
        require(initialIndex.mulWad(EXP_OVERFLOW.expWad().toUint256()) <= type(uint128).max, InvalidInitialIndex());
        INITIAL_INDEX = initialIndex;
    }

    /*//////////////////////////////////////////////////////////////////////////
                               COMPONENT INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc ITransform
    function toIndex(int256 zSpaceIndex) external view override returns (uint256) {
        require(zSpaceIndex >= EXP_UNDERFLOW && zSpaceIndex <= EXP_OVERFLOW, ZSpaceOutOfRange());
        return INITIAL_INDEX.mulWad(zSpaceIndex.expWad().toUint256());
    }

    /// @inheritdoc ITransform
    function toZSpace(uint256 index) external view override returns (int256) {
        require(index != 0, InvalidIndex());
        return index.divWad(INITIAL_INDEX).toInt256().lnWad();
    }

    /// @inheritdoc ITransform
    /// @dev Both exponent bounds are inclusive.
    function zBounds() external pure override returns (int256 minZ, int256 maxZ) {
        return (EXP_UNDERFLOW, EXP_OVERFLOW);
    }
}
