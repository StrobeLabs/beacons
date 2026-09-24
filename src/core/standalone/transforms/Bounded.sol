// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "@solady/src/utils/SafeCastLib.sol";

import {ITransform} from "../../../interfaces/ITransform.sol";
import {EXP_OVERFLOW, EXP_UNDERFLOW, INT_WAD, WAD} from "../../../libraries/Constants.sol";

/// @title Bounded
/// @notice A transform that converts a z-space index into a bounded index value.
/// @dev ROUND-TRIP PRECISION: for small index ranges or extreme steepness values, toZSpace(toIndex(z))
///      can lose a large fraction of the value -- integer division in the normalized sigmoid and its
///      logarithmic inverse discards information the forward transform cannot recover. Beacon
///      initialization and transform replacement go through toZSpace, so a lossy configuration can move
///      the published value materially with no economic update. Deployment tooling must validate the
///      maximum absolute and relative round-trip error over the intended operating range before
///      accepting a configuration.
contract Bounded is ITransform {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @inheritdoc ITransform
    /// @dev The sigmoid's curvature is the intended mean-reversion, so Bounded keeps the raw (z-neutral)
    ///      increment rather than the price-neutral (Itô) correction.
    bool public constant correctsDrift = false;

    /// @notice Thrown when maxIndex is too large.
    error MaxIndexTooLarge();
    /// @notice Thrown when minIndex >= maxIndex.
    error MinGreaterThanMax();
    /// @notice Thrown when steepness is 0.
    error InvalidSteepness();
    /// @notice Thrown when index is outside the finite invertible range.
    error InvalidIndex();
    /// @notice Thrown when the reachable index over the safe z domain would exceed uint128 -- the domain
    ///         perp accrual narrows the beacon index to.
    error ReachableIndexOutOfRange();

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

        uint256 range = maxIndex - minIndex;

        // Bound the reachable output. toIndex clamps z * steepness to [EXP_UNDERFLOW, EXP_OVERFLOW], so the
        // published index is confined to the sigmoid image over that range regardless of steepness or the
        // stored seed; the reachable maximum is minIndex + range * sigmoid(EXP_OVERFLOW). Perp accrual
        // narrows the beacon index to uint128, so a config whose reachable maximum exceeds uint128 lets a
        // single neutral update snap the published index past the cast and brick every market action
        // (touch, trade, maker adjustment, liquidation, and the setBeacon recovery path all accrue first).
        // Reject it here -- mirrors Unbounded's reachable-output guard.
        if (_indexAt(EXP_OVERFLOW, minIndex, range) > type(uint128).max) revert ReachableIndexOutOfRange();

        MIN_INDEX = minIndex;
        INDEX_RANGE = range;
        STEEPNESS = steepness.toInt256();
    }

    /// @inheritdoc ITransform
    function toIndex(int256 zSpaceIndex) external view returns (uint256) {
        // adjZ = z * steepness
        int256 adjZ = zSpaceIndex.sMulWad(STEEPNESS).clamp(EXP_UNDERFLOW, EXP_OVERFLOW);
        return _indexAt(adjZ, MIN_INDEX, INDEX_RANGE);
    }

    /// @dev Index at an exponent already clamped to [EXP_UNDERFLOW, EXP_OVERFLOW]:
    ///      minIndex + range * sigmoid(adjZ), with sigmoid = 1 / (1 + e^(-adjZ)). Shared by toIndex and the
    ///      constructor's reachable-output guard so both evaluate the exact same forward math.
    function _indexAt(int256 adjZ, uint256 minIndex, uint256 range) private pure returns (uint256) {
        uint256 sigmoid = INT_WAD.sDivWad(INT_WAD + (-adjZ).expWad()).toUint256();
        return minIndex + range.mulWad(sigmoid);
    }

    /// @inheritdoc ITransform
    function toZSpace(uint256 index) external view returns (int256) {
        if (index <= MIN_INDEX || index >= MIN_INDEX + INDEX_RANGE) revert InvalidIndex();

        uint256 sigmoid = (index - MIN_INDEX).divWad(INDEX_RANGE);
        if (sigmoid == 0) revert InvalidIndex();

        int256 adjZ = sigmoid.divWad(WAD - sigmoid).toInt256().lnWad();
        return adjZ.sDivWad(STEEPNESS);
    }

    /// @inheritdoc ITransform
    /// @dev The sigmoid saturates once |z * steepness| exceeds the safe exponentiation range, so the
    ///      meaningful z domain scales inversely with steepness.
    function zBounds() external view returns (int256 minZ, int256 maxZ) {
        return (EXP_UNDERFLOW.sDivWad(STEEPNESS), EXP_OVERFLOW.sDivWad(STEEPNESS));
    }
}
