// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";

import { IGroupTransform } from "../../../interfaces/IGroupTransform.sol";

import { EXP_OVERFLOW, INT_WAD, WAD } from "../../../libraries/Constants.sol";

import { BaseGroupTransform } from "./base/BaseGroupTransform.sol";

/// @title GMNormalize
/// @notice A group transform that converts a set of z-space indices into a set of index values where the geometric mean
/// of the outputs equals 1.
contract GMNormalize is BaseGroupTransform {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice Thrown when any index is zero.
    error InvalidIndex();

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Initializes GMNormalize configuration.
    /// @param indexScale The scale of published group indices.
    constructor(uint256 indexScale) BaseGroupTransform(indexScale) { }

    /*//////////////////////////////////////////////////////////////////////////
                               COMPONENT INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IGroupTransform
    function toIndices(int256[] memory zSpaceIndices) external view override returns (uint256[] memory) {
        uint256 n = zSpaceIndices.length;
        require(n != 0, EmptyZSpaceArray());
        uint256[] memory indices = new uint256[](n);

        if (n == 1) {
            indices[0] = _INDEX_SCALE;
            return indices;
        }

        int256 zSum;
        for (uint256 i = 0; i < n; i++) {
            zSum += zSpaceIndices[i];
        }
        int256 zMean = zSum / n.toInt256();

        // center each value around the mean and track the largest magnitude
        int256 maxAbs;
        int256[] memory centered = new int256[](n);
        for (uint256 i = 0; i < n; i++) {
            int256 c = zSpaceIndices[i] - zMean;
            centered[i] = c;
            int256 a = c >= 0 ? c : -c;
            if (a > maxAbs) maxAbs = a;
        }

        // if dispersion exceeds the exp-safe range, scale ALL centered values down proportionally.
        // scaling preserves the zero-sum of the centered vector, so the geometric mean of the outputs
        // stays _INDEX_SCALE; clamping each value independently would break that invariant.
        int256 scale = maxAbs > EXP_OVERFLOW ? EXP_OVERFLOW.sDivWad(maxAbs) : INT_WAD;

        for (uint256 i = 0; i < n; i++) {
            // index = e^(scale * centered)
            indices[i] = centered[i].sMulWad(scale).expWad().toUint256().mulDiv(_INDEX_SCALE, WAD);
        }

        return indices;
    }

    /// @inheritdoc IGroupTransform
    function toZSpaceIndices(uint256[] memory indices) external view override returns (int256[] memory zSpaceIndices) {
        uint256 n = indices.length;
        require(n != 0, EmptyZSpaceArray());

        zSpaceIndices = new int256[](n);

        if (n == 1) {
            require(indices[0] != 0, InvalidIndex());
            return zSpaceIndices;
        }

        int256 zSum;
        for (uint256 i = 0; i < n; i++) {
            uint256 index = indices[i];
            require(index != 0, InvalidIndex());
            int256 z = index.divWad(_INDEX_SCALE).toInt256().lnWad();
            zSpaceIndices[i] = z;
            zSum += z;
        }

        int256 zMean = zSum / n.toInt256();
        for (uint256 i = 0; i < n; i++) {
            zSpaceIndices[i] -= zMean;
        }
    }
}
