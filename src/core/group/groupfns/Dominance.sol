// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "@solady/src/utils/SafeCastLib.sol";

import {IGroupFn} from "../../../interfaces/IGroupFn.sol";
import {WAD} from "../../../libraries/Constants.sol";
import {CallerBound} from "../../base/CallerBound.sol";

/// @title Dominance
/// @notice A group function that calculates z-space indices using raw dominance factors.
/// @dev The prediction array should be at least 2 elements long. Each element should be scaled by WAD. The irrelevant
///      class is treated as the 0th index.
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

    /// @dev alpha, decay, initialEMA are scaled by WAD. `binder` is the only address allowed to call bind().
    constructor(uint256 numClasses, uint256 alpha, uint256 decay, uint256[] memory initialEma, address binder)
        CallerBound(binder)
    {
        if (numClasses < 2) revert InvalidNumClasses();
        if (alpha == 0) revert InvalidAlpha();
        if (decay > WAD) revert InvalidDecay();

        NUM_CLASSES = numClasses;
        NUM_RELEVANT_CLASSES = numClasses - 1;
        ALPHA = alpha;
        DECAY = decay;

        ema = initialEma;
        if (ema.length != NUM_RELEVANT_CLASSES) revert InvalidInitialEMA();
    }

    /// @inheritdoc IGroupFn
    function zSpaceIndices(int256[] memory oldZSpaceIndices, uint256[] memory prediction)
        external
        returns (int256[] memory)
    {
        _checkAuthorizedCaller();

        if (prediction.length != NUM_CLASSES) revert InvalidPredictionLength();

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
