// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";

import { IGroupFn } from "../../../interfaces/IGroupFn.sol";

import { WAD } from "../../../libraries/Constants.sol";

import { CallerBound } from "../../base/CallerBound.sol";

/// @title Dominance
/// @notice Computes the log of each relevant class's decayed score plus its prior mass.
/// @dev Predictions contain at least two WAD-scaled scores. The first score belongs to the irrelevant class.
contract Dominance is CallerBound, IGroupFn {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice The prediction needs at least two classes.
    error InvalidNumClasses();
    /// @notice alpha must be nonzero.
    error InvalidAlpha();
    /// @notice Decay must be at most WAD.
    error InvalidDecay();
    /// @notice Each relevant class needs one initial accumulator.
    error InvalidInitialEMA();

    /// @notice The number of classes in predictions.
    uint256 public immutable NUM_CLASSES;
    /// @notice The class count excluding the irrelevant class.
    uint256 public immutable NUM_RELEVANT_CLASSES;
    /// @notice Prior mass per relevant class, scaled by WAD.
    uint256 public immutable ALPHA;
    /// @notice Decay factor, scaled by WAD.
    uint256 public immutable DECAY;

    /// @notice EMA state for each relevant class, scaled by WAD.
    uint256[] public ema;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Seeds the accumulator for each relevant class.
    /// @param numClasses The total number of classes, including the irrelevant class at index zero.
    /// @param alpha The nonzero prior mass added to each class, scaled by 1e18.
    /// @param decay The fraction of prior state to retain per accepted report, scaled by 1e18.
    /// @param initialEma The initial relevant-class accumulator values, scaled by 1e18.
    /// @param binder The address permitted to bind this component to its parent.
    constructor(
        uint256 numClasses,
        uint256 alpha,
        uint256 decay,
        uint256[] memory initialEma,
        address binder
    )
        CallerBound(binder)
    {
        require(numClasses >= 2, InvalidNumClasses());
        require(alpha != 0, InvalidAlpha());
        require(decay <= WAD, InvalidDecay());

        NUM_CLASSES = numClasses;
        NUM_RELEVANT_CLASSES = numClasses - 1;
        ALPHA = alpha;
        DECAY = decay;

        ema = initialEma;
        require(ema.length == NUM_RELEVANT_CLASSES, InvalidInitialEMA());
    }

    /*//////////////////////////////////////////////////////////////////////////
                               COMPONENT INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IGroupFn
    function zSpaceIndices(
        int256[] memory oldZSpaceIndices,
        uint256[] memory prediction
    )
        external
        override
        returns (int256[] memory)
    {
        _checkAuthorizedCaller();

        require(prediction.length == NUM_CLASSES, InvalidPredictionLength());

        for (uint256 i = 0; i < NUM_RELEVANT_CLASSES; i++) {
            // Each class score already includes its share of the total prediction.
            uint256 observation = prediction[i + 1];

            uint256 newEma = DECAY.mulWad(ema[i]) + observation;
            ema[i] = newEma;

            oldZSpaceIndices[i] = (newEma + ALPHA).toInt256().lnWad();
        }
        return oldZSpaceIndices;
    }
}
