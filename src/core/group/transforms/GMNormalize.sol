// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IGroupTransform} from "../../../interfaces/IGroupTransform.sol";
import {EXP_OVERFLOW, EXP_UNDERFLOW, WAD} from "../../../libraries/Constants.sol";
import {BaseGroupTransform} from "./base/BaseGroupTransform.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "solady/utils/SafeCastLib.sol";

/// @title GMNormalize
/// @notice A group transform that converts a set of z-space indices into a set of index values where the geometric mean
///         of the outputs equals 1.
contract GMNormalize is BaseGroupTransform {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice Thrown when any index is zero.
    error InvalidIndex();

    constructor(uint256 indexScale) BaseGroupTransform(indexScale) {}

    /// @inheritdoc IGroupTransform
    function toIndices(int256[] memory zSpaceIndices) external view returns (uint256[] memory) {
        uint256 n = zSpaceIndices.length;
        if (n == 0) revert EmptyZSpaceArray();
        uint256[] memory indices = new uint256[](n);

        if (n == 1) {
            indices[0] = INDEX_SCALE;
            return indices;
        }

        int256 zSum;
        for (uint256 i = 0; i < n; i++) {
            zSum += zSpaceIndices[i];
        }
        int256 zMean = zSum / n.toInt256();

        for (uint256 i = 0; i < n; i++) {
            // centered = z - zMean
            int256 centered = zSpaceIndices[i] - zMean;
            centered = centered.clamp(EXP_UNDERFLOW, EXP_OVERFLOW);
            // index = e^centered
            indices[i] = centered.expWad().toUint256().mulDiv(INDEX_SCALE, WAD);
        }

        return indices;
    }

    /// @inheritdoc IGroupTransform
    function toZSpaceIndices(uint256[] memory indices) external view returns (int256[] memory zSpaceIndices) {
        uint256 n = indices.length;
        if (n == 0) revert EmptyZSpaceArray();

        zSpaceIndices = new int256[](n);

        if (n == 1) {
            if (indices[0] == 0) revert InvalidIndex();
            return zSpaceIndices;
        }

        int256 zSum;
        for (uint256 i = 0; i < n; i++) {
            uint256 index = indices[i];
            if (index == 0) revert InvalidIndex();
            int256 z = index.divWad(INDEX_SCALE).toInt256().lnWad();
            zSpaceIndices[i] = z;
            zSum += z;
        }

        int256 zMean = zSum / n.toInt256();
        for (uint256 i = 0; i < n; i++) {
            zSpaceIndices[i] -= zMean;
        }
    }
}
