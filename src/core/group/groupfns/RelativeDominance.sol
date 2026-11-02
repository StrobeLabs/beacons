// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";

import { IGroupFn } from "../../../interfaces/IGroupFn.sol";

import { WAD } from "../../../libraries/Constants.sol";

import { CallerBound } from "../../base/CallerBound.sol";

/// @title RelativeDominance
/// @notice Compares fast and slow decayed scores for each relevant class.
/// @dev Predictions contain at least two WAD-scaled scores. The first score belongs to the irrelevant class.
contract RelativeDominance is CallerBound, IGroupFn {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice The prediction needs at least two classes.
    error InvalidNumClasses();
    /// @notice alpha must be nonzero.
    error InvalidAlpha();
    /// @notice Fast decay must be at most WAD.
    error InvalidDecayFast();
    /// @notice Slow decay must be below WAD so the slow accumulator has a finite horizon.
    error InvalidDecaySlow();
    /// @notice Fast decay must be lower than slow decay.
    error InvalidDecayOrder();
    /// @notice Each relevant class needs one initial fast accumulator.
    error InvalidInitialMFastLength();
    /// @notice Each relevant class needs one initial slow accumulator.
    error InvalidInitialMSlowLength();

    /// @notice The number of classes in predictions.
    uint256 public immutable NUM_CLASSES;
    /// @notice The class count excluding the irrelevant class.
    uint256 public immutable NUM_RELEVANT_CLASSES;
    /// @notice Prior mass per relevant class, scaled by WAD.
    uint256 public immutable ALPHA;
    /// @notice Fast EMA decay factor, scaled by WAD.
    uint256 public immutable DECAY_FAST;
    /// @notice Slow EMA decay factor, scaled by WAD.
    uint256 public immutable DECAY_SLOW;

    /// @notice Fast EMA state for each relevant class, scaled by WAD.
    uint256[] public mFast;
    /// @notice Slow EMA state for each relevant class, scaled by WAD.
    uint256[] public mSlow;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Seeds the fast and slow accumulators for each relevant class.
    /// @param numClasses The total number of classes, including the irrelevant class at index zero.
    /// @param alpha The nonzero prior mass added to each class, scaled by 1e18.
    /// @param decayFast The fraction retained by the fast accumulator per report, scaled by 1e18.
    /// @param decaySlow The fraction retained by the slow accumulator per report, scaled by 1e18.
    /// @param initialMFast The initial fast accumulators for relevant classes, scaled by 1e18.
    /// @param initialMSlow The initial slow accumulators for relevant classes, scaled by 1e18.
    /// @param binder The address permitted to bind this component to its parent.
    constructor(
        uint256 numClasses,
        uint256 alpha,
        uint256 decayFast,
        uint256 decaySlow,
        uint256[] memory initialMFast,
        uint256[] memory initialMSlow,
        address binder
    )
        CallerBound(binder)
    {
        require(numClasses >= 2, InvalidNumClasses());
        require(alpha != 0, InvalidAlpha());
        require(decayFast <= WAD, InvalidDecayFast());
        require(decaySlow < WAD, InvalidDecaySlow());
        require(decayFast < decaySlow, InvalidDecayOrder());

        NUM_CLASSES = numClasses;
        NUM_RELEVANT_CLASSES = numClasses - 1;
        ALPHA = alpha;
        DECAY_FAST = decayFast;
        DECAY_SLOW = decaySlow;

        mFast = initialMFast;
        mSlow = initialMSlow;

        require(mFast.length == NUM_RELEVANT_CLASSES, InvalidInitialMFastLength());
        require(mSlow.length == NUM_RELEVANT_CLASSES, InvalidInitialMSlowLength());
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

        uint256 slowSum;

        for (uint256 i = 0; i < NUM_RELEVANT_CLASSES; i++) {
            // Each class score already includes its share of the total prediction.
            uint256 observation = prediction[i + 1];

            uint256 newMFast = DECAY_FAST.mulWad(mFast[i]) + observation;
            uint256 newMSlow = DECAY_SLOW.mulWad(mSlow[i]) + observation;

            mFast[i] = newMFast;
            mSlow[i] = newMSlow;

            // At steady state the accumulator equals mean / (1 - decay). Multiplying by (1 - decay) puts both
            // accumulators on the same scale before adding the common prior.
            uint256 normFast = (WAD - DECAY_FAST).mulWad(newMFast) + ALPHA;
            uint256 normSlow = (WAD - DECAY_SLOW).mulWad(newMSlow) + ALPHA;

            oldZSpaceIndices[i] = normFast.divWad(normSlow).toInt256();

            slowSum += normSlow;
        }

        for (uint256 i; i < NUM_RELEVANT_CLASSES; i++) {
            // z-space index = ln[normFast * slowSum / normSlow]
            oldZSpaceIndices[i] = oldZSpaceIndices[i].sMulWad(slowSum.toInt256()).lnWad();
        }
        return oldZSpaceIndices;
    }
}
