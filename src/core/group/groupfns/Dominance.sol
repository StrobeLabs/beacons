// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";

import { IGroupFn } from "../../../interfaces/IGroupFn.sol";

import { WAD } from "../../../libraries/Constants.sol";

import { CallerBound } from "../../base/CallerBound.sol";

/// @title Dominance
/// @notice A group function that calculates z-space indices using raw dominance factors.
/// @dev The prediction array should be at least 2 elements long. Each element should be scaled by WAD. The irrelevant
/// class is treated as the 0th index.
contract Dominance is CallerBound, IGroupFn {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice Thrown when the number of classes < 2.
    error InvalidNumClasses();
    /// @notice Thrown when alpha == 0.
    error InvalidAlpha();
    /// @notice Thrown when decay > WAD.
    error InvalidDecay();
    /// @notice Thrown when the initial EMA length does not match the number of relevant classes.
    error InvalidInitialEMA();

    /// @notice The number of classes in predictions.
    uint256 public immutable NUM_CLASSES;
    /// @notice The number of relevant classes in the family.
    uint256 public immutable NUM_RELEVANT_CLASSES;
    /// @notice Pseudocount (prior mass). Scaled by WAD.
    uint256 public immutable ALPHA;
    /// @notice Decay factor. Scaled by WAD.
    uint256 public immutable DECAY;

    /// @notice EMA state for each relevant class. Scaled by WAD.
    uint256[] public ema;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Initializes Dominance configuration.
    /// @dev alpha, decay, initialEMA are scaled by WAD. `binder` is the only address allowed to call bind().
    /// @param numClasses The total number of classes, including the irrelevant class at index zero.
    /// @param alpha The nonzero prior mass added to each class, scaled by 1e18.
    /// @param decay The fraction of prior state retained per accepted report, scaled by 1e18.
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
            // observation = unconditional class score (index 0 is the irrelevant class)
            uint256 observation = prediction[i + 1];

            // newM = decay * m + observation
            uint256 newEma = DECAY.mulWad(ema[i]) + observation;
            ema[i] = newEma;

            // z-space index = ln(newEma + ALPHA)
            oldZSpaceIndices[i] = (newEma + ALPHA).toInt256().lnWad();
        }
        return oldZSpaceIndices;
    }
}
