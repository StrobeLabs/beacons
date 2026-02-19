// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {ITransform} from "../../../interfaces/ITransform.sol";
import {EXP_OVERFLOW, EXP_UNDERFLOW, INT_WAD, WAD} from "../../../libraries/Constants.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "solady/utils/SafeCastLib.sol";

/// @title Bounded
/// @notice A transform that converts a z-space index into a bounded index value.
contract Bounded is ITransform {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice Thrown when maxIndex is too large.
    error MaxIndexTooLarge();
    /// @notice Thrown when minIndex >= maxIndex.
    error MinGreaterThanMax();
    /// @notice Thrown when steepness is 0.
    error InvalidSteepness();

    /// @notice The minimum index value.
    uint256 public immutable MIN_INDEX;
    /// @notice The range of index values.
    uint256 public immutable INDEX_RANGE;
    /// @notice The steepness of the transform. Scaled by WAD.
    int256 public immutable STEEPNESS;

    /// @dev expects minIndex <= initialIndex <= maxIndex && minIndex < maxIndex.
    /// @dev steepness is scaled by WAD.
    constructor(uint256 minIndex, uint256 maxIndex, uint256 steepness) {
        if (maxIndex > type(uint256).max / WAD) revert MaxIndexTooLarge();
        if (minIndex >= maxIndex) revert MinGreaterThanMax();
        if (steepness == 0) revert InvalidSteepness();

        MIN_INDEX = minIndex;
        INDEX_RANGE = maxIndex - minIndex;
        STEEPNESS = steepness.toInt256();
    }

    /// @inheritdoc ITransform
    function toIndex(int256 zSpaceIndex) external view returns (uint256) {
        // adjZ = z * steepness
        int256 adjZ = zSpaceIndex.sMulWad(STEEPNESS).clamp(EXP_UNDERFLOW, EXP_OVERFLOW);
        // sigmoid = 1 / (1 + e^(-adjZ))
        uint256 sigmoid = INT_WAD.sDivWad(INT_WAD + (-adjZ).expWad()).toUint256();
        // index = minIndex + (maxIndex - minIndex) * sigmoid
        return MIN_INDEX + INDEX_RANGE.mulWad(sigmoid);
    }
}
