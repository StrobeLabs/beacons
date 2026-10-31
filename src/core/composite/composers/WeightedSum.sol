// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IComposer } from "../../../interfaces/IComposer.sol";

import { WAD } from "../../../libraries/Constants.sol";

/// @title WeightedSum
/// @notice A composer that computes the weighted sum of a set of reference beacon indices.
contract WeightedSum is IComposer {
    /// @notice Thrown when the length of the weights array is not equal to the length of the indices array.
    error InvalidIndexLength();

    /// @notice The number of weights.
    uint256 public immutable WEIGHT_COUNT;

    /// @notice The weights of the reference beacons. Scaled by WAD.
    uint256[] public weights;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Initializes WeightedSum configuration.
    /// @dev All weights are scaled by WAD.
    /// @param weights_ The constituent weights, scaled by 1e18; they need not sum to 1e18.
    constructor(uint256[] memory weights_) {
        weights = weights_;
        WEIGHT_COUNT = weights_.length;
    }

    /*//////////////////////////////////////////////////////////////////////////
                               COMPONENT INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IComposer
    function compose(uint256[] memory indices) external view override returns (uint256 index) {
        require(indices.length == WEIGHT_COUNT, InvalidIndexLength());

        // accumulate the unscaled numerator and divide once, bounding rounding error to <= 1 wei.
        // dividing per term (mulWad) would truncate each iteration, accumulating up to WEIGHT_COUNT - 1 wei.
        // overflow-safe: weights and indices fit in uint256 and Solidity 0.8 reverts on overflow.
        uint256 numerator;
        for (uint256 i = 0; i < WEIGHT_COUNT; i++) {
            numerator += weights[i] * indices[i];
        }
        index = numerator / WAD;
    }
}
