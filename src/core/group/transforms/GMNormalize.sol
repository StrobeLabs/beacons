// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IGroupTransform} from "../../../interfaces/IGroupTransform.sol";
import {EXP_OVERFLOW, EXP_UNDERFLOW, WAD} from "../../../libraries/Constants.sol";
import {Base} from "./base/Base.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "solady/utils/SafeCastLib.sol";

/// @title GMNormalize
/// @notice A group transform that converts a set of z-space indices into a set of index values where the geometric mean
///         of the outputs equals 1.
contract GMNormalize is Base {
    using FixedPointMathLib for *;
    using SafeCastLib for int256;

    constructor(uint256 indexScale) Base(indexScale) {}

    /// @inheritdoc IGroupTransform
    function toIndices(int256[] memory zSpaceIndices) external view returns (uint256[] memory) {
        uint256 n = zSpaceIndices.length;
        if (n == 0) revert EmptyZSpaceArray();
        uint256[] memory indices = new uint256[](n);

        if (n == 1) {
            indices[0] = WAD;
            return indices;
        }

        int256 zSum;
        for (uint256 i = 0; i < n; i++) {
            zSum += zSpaceIndices[i];
        }
        int256 zMean = zSum / int256(n);

        for (uint256 i = 0; i < n; i++) {
            // centered = z - zMean
            int256 centered = zSpaceIndices[i] - zMean;
            centered = centered.clamp(EXP_UNDERFLOW, EXP_OVERFLOW);
            // index = e^centered
            indices[i] = centered.expWad().toUint256().mulDiv(INDEX_SCALE, WAD);
        }

        return indices;
    }
}
