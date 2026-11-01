// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IComposer } from "../../../interfaces/IComposer.sol";

import { WAD } from "../../../libraries/Constants.sol";

/// @title WeightedSum
/// @notice Computes the weighted sum of the reference indices.
contract WeightedSum is IComposer {
    /// @notice Each weight needs one index.
    error InvalidIndexLength();

    /// @notice The number of weights.
    uint256 public immutable WEIGHT_COUNT;

    /// @notice The weights of the reference beacons. Scaled by WAD.
    uint256[] public weights;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Sets the weight of each constituent for the lifetime of the composer.
    /// @param weights_ One weight per constituent, scaled by 1e18. Their sum may differ from 1e18.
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

        // Divide once to round down by less than one index unit. Each product and the sum must fit in uint256.
        uint256 numerator;
        for (uint256 i = 0; i < WEIGHT_COUNT; i++) {
            numerator += weights[i] * indices[i];
        }
        index = numerator / WAD;
    }
}
