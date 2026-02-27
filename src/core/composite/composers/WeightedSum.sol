// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IComposer} from "../../../interfaces/IComposer.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";

/// @title WeightedSum
/// @notice A composer that computes the weighted sum of a set of reference beacon indices.
contract WeightedSum is IComposer {
    using FixedPointMathLib for *;

    /// @notice Thrown when the length of the weights array is not equal to the length of the indices array.
    error InvalidIndexLength();

    /// @notice The number of weights.
    uint256 public immutable WEIGHT_COUNT;

    /// @notice The weights of the reference beacons. Scaled by WAD.
    uint256[] public weights;

    /// @dev All weights are scaled by WAD.
    constructor(uint256[] memory _weights) {
        weights = _weights;
        WEIGHT_COUNT = _weights.length;
    }

    /// @inheritdoc IComposer
    function compose(uint256[] memory indices) external view returns (uint256 index) {
        if (indices.length != WEIGHT_COUNT) revert InvalidIndexLength();
        for (uint256 i = 0; i < WEIGHT_COUNT; i++) {
            index += weights[i].mulWad(indices[i]);
        }
    }
}
