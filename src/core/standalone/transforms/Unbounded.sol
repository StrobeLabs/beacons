// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {ITransform} from "../../../interfaces/ITransform.sol";
import {EXP_OVERFLOW, EXP_UNDERFLOW} from "../../../libraries/Constants.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "solady/utils/SafeCastLib.sol";

/// @title Unbounded
/// @notice A transform that calculates an unbounded index value from a z-space index.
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

    /// @inheritdoc ITransform
    /// @dev The safe exponentiation range; `toIndex` reverts outside it.
    function zBounds() external pure returns (int256 minZ, int256 maxZ) {
        return (EXP_UNDERFLOW, EXP_OVERFLOW);
    }
}
