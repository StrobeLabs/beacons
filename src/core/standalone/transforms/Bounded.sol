// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";

import { ITransform } from "../../../interfaces/ITransform.sol";

import { EXP_OVERFLOW, EXP_UNDERFLOW, INT_WAD, WAD } from "../../../libraries/Constants.sol";

/// @title Bounded
/// @notice Maps z to a bounded index with a sigmoid.
/// @dev Integer division in the sigmoid and its inverse loses precision for narrow index ranges or extreme
/// steepness. A seed can therefore produce a different index on the first neutral update. Check the maximum
/// absolute and relative round-trip error across the intended operating range before deployment.
contract Bounded is ITransform {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @inheritdoc ITransform
    /// @dev The beacon uses the raw log return to preserve the sigmoid's mean reversion.
    bool public constant override correctsDrift = false;

    /// @notice The maximum index exceeds type(uint256).max / WAD.
    error MaxIndexTooLarge();
    /// @notice Thrown when minIndex >= maxIndex.
    error MinGreaterThanMax();
    /// @notice Thrown when steepness is 0.
    error InvalidSteepness();
    /// @notice Thrown when index is outside the finite invertible range.
    error InvalidIndex();
    /// @notice The maximum reachable index exceeds the uint128 limit used in Perp accrual.
    error ReachableIndexOutOfRange();

    /// @notice The minimum index value.
    uint256 public immutable MIN_INDEX;
    /// @notice The range of index values.
    uint256 public immutable INDEX_RANGE;
    /// @notice The steepness of the transform. Scaled by WAD.
    int256 public immutable STEEPNESS;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Sets the sigmoid bounds and steepness.
    /// @dev The beacon's initial index must lie strictly between the two boundaries and yield a nonzero
    /// normalized value.
    /// @param minIndex The lower sigmoid boundary, using the consumer's index scale.
    /// @param maxIndex The upper sigmoid boundary, using the consumer's index scale.
    /// @param steepness The positive transform steepness, scaled by 1e18.
    constructor(uint256 minIndex, uint256 maxIndex, uint256 steepness) {
        require(maxIndex <= type(uint256).max / WAD, MaxIndexTooLarge());
        require(minIndex < maxIndex, MinGreaterThanMax());
        require(steepness != 0, InvalidSteepness());

        uint256 range = maxIndex - minIndex;

        // Perp accrual casts the index to uint128. The clamped sigmoid reaches its highest value at
        // EXP_OVERFLOW regardless of steepness.
        require(_indexAt(EXP_OVERFLOW, minIndex, range) <= type(uint128).max, ReachableIndexOutOfRange());

        MIN_INDEX = minIndex;
        INDEX_RANGE = range;
        STEEPNESS = steepness.toInt256();
    }

    /*//////////////////////////////////////////////////////////////////////////
                               COMPONENT INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc ITransform
    function toIndex(int256 zSpaceIndex) external view override returns (uint256) {
        int256 adjZ = zSpaceIndex.sMulWad(STEEPNESS).clamp(EXP_UNDERFLOW, EXP_OVERFLOW);
        return _indexAt(adjZ, MIN_INDEX, INDEX_RANGE);
    }

    /// @inheritdoc ITransform
    function toZSpace(uint256 index) external view override returns (int256) {
        require(index > MIN_INDEX && index < MIN_INDEX + INDEX_RANGE, InvalidIndex());

        uint256 sigmoid = (index - MIN_INDEX).divWad(INDEX_RANGE);
        require(sigmoid != 0, InvalidIndex());

        int256 adjZ = sigmoid.divWad(WAD - sigmoid).toInt256().lnWad();
        return adjZ.sDivWad(STEEPNESS);
    }

    /// @inheritdoc ITransform
    /// @dev Dividing the exponent bounds by steepness gives the interval before the sigmoid saturates.
    function zBounds() external view override returns (int256 minZ, int256 maxZ) {
        return (EXP_UNDERFLOW.sDivWad(STEEPNESS), EXP_OVERFLOW.sDivWad(STEEPNESS));
    }

    /*//////////////////////////////////////////////////////////////////////////
                                     INTERNAL
    //////////////////////////////////////////////////////////////////////////*/

    /// @dev Returns minIndex + range * sigmoid(adjZ). The caller must clamp adjZ to the exponent bounds.
    function _indexAt(int256 adjZ, uint256 minIndex, uint256 range) private pure returns (uint256) {
        uint256 sigmoid = INT_WAD.sDivWad(INT_WAD + (-adjZ).expWad()).toUint256();
        return minIndex + range.mulWad(sigmoid);
    }
}
