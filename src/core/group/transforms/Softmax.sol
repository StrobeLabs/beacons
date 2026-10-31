// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";

import { IGroupTransform } from "../../../interfaces/IGroupTransform.sol";

import { EXP_OVERFLOW, EXP_UNDERFLOW, WAD } from "../../../libraries/Constants.sol";

import { BaseGroupTransform } from "./base/BaseGroupTransform.sol";

/// @title Softmax
/// @notice A group transform that applies a softmax function to convert a set of z-space indices beacon indices.
/// @dev NEUTRALITY CAVEAT: softmax is nonlinear, so equal EXPECTED z-space inputs do not produce equal expected
/// outputs (E[softmax(z + dz)] != softmax(z + E[dz])). A group function whose updates are balanced only in
/// z-space (e.g. DiscreteAllocation's inverse-probability weighting) drifts in allocation space under this
/// transform. This cannot be cancelled by forcing a martingale: a bounded index driven to zero drift
/// degenerates to a simplex corner, and the second-order drift is the stabilizing curvature reversion toward
/// uniform (the intended, favor-no-class behavior). The residual is bounded instead by keeping the paired
/// group function's per-update magnitude small (see DiscreteAllocation's _MAX_UPDATE_MAGNITUDE cap).
contract Softmax is BaseGroupTransform {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice Thrown when steepness == 0.
    error InvalidSteepness();
    /// @notice Thrown when any index is zero.
    error InvalidIndex();

    /// @notice The steepness parameter for the softmax function. Scaled by WAD.
    int256 public immutable STEEPNESS;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Initializes Softmax configuration.
    /// @dev steepness is scaled by WAD.
    /// @param steepness The positive transform steepness, scaled by 1e18.
    /// @param indexScale The scale of published group indices.
    constructor(uint256 steepness, uint256 indexScale) BaseGroupTransform(indexScale) {
        require(steepness != 0, InvalidSteepness());
        STEEPNESS = steepness.toInt256();
    }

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

        int256 maxZ = zSpaceIndices[0];
        for (uint256 i = 1; i < n; i++) {
            int256 z = zSpaceIndices[i];
            if (z > maxZ) maxZ = z;
        }

        // Compute exp of shifted values (all values <= 0 after shift)
        uint256 expSum;
        for (uint256 i = 0; i < n; i++) {
            // shifted = (z - maxZ) * steepness
            int256 shifted = (zSpaceIndices[i] - maxZ).sMulWad(STEEPNESS);
            shifted = shifted.clamp(EXP_UNDERFLOW, EXP_OVERFLOW);
            // add e^shifted to expSum
            expSum += indices[i] = shifted.expWad().toUint256();
        }

        for (uint256 i = 0; i < n; i++) {
            // index = e^shifted / expSum
            indices[i] = indices[i].divWad(expSum).mulDiv(_INDEX_SCALE, WAD);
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
            int256 z = index.toInt256().lnWad();
            zSpaceIndices[i] = z;
            zSum += z;
        }

        int256 zMean = zSum / n.toInt256();
        for (uint256 i = 0; i < n; i++) {
            zSpaceIndices[i] = (zSpaceIndices[i] - zMean).sDivWad(STEEPNESS);
        }
    }
}
