// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "@solady/src/utils/SafeCastLib.sol";

import {IGroupFn} from "../../../interfaces/IGroupFn.sol";
import {WAD} from "../../../libraries/Constants.sol";
import {CallerBound} from "../../base/CallerBound.sol";

/// @title RelativeDominance
/// @notice A group function that calculates z-space indices using geometric mean dominance with dual EMAs.
/// @dev The prediction array should be at least 2 elements long. Each element should be scaled by WAD. The irrelevant
///      class is treated as the 0th index.
contract RelativeDominance is CallerBound, IGroupFn {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice Thrown when the number of classes < 2.
    error InvalidNumClasses();
    /// @notice Thrown when alpha == 0.
    error InvalidAlpha();
    /// @notice Thrown when decayFast > WAD.
    error InvalidDecayFast();
    /// @notice Thrown when decaySlow >= WAD (a finite slow-EMA horizon is required to normalize levels).
    error InvalidDecaySlow();
    /// @notice Thrown when decayFast >= decaySlow (fast should decay faster, i.e., smaller value).
    error InvalidDecayOrder();
    /// @notice Thrown when the initial MFast length does not match the number of relevant classes.
    error InvalidInitialMFastLength();
    /// @notice Thrown when the initial MSlow length does not match the number of relevant classes.
    error InvalidInitialMSlowLength();

    /// @notice The number of classes in predictions.
    uint256 public immutable NUM_CLASSES;
    /// @notice The number of relevant classes in the family.
    uint256 public immutable NUM_RELEVANT_CLASSES;
    /// @notice Pseudocount (prior mass). Scaled by WAD.
    uint256 public immutable ALPHA;
    /// @notice Fast EMA decay factor. Scaled by WAD.
    uint256 public immutable DECAY_FAST;
    /// @notice Slow EMA decay factor. Scaled by WAD.
    uint256 public immutable DECAY_SLOW;

    /// @notice Fast EMA state for each relevant class. Scaled by WAD.
    uint256[] public mFast;
    /// @notice Slow EMA state for each relevant class. Scaled by WAD.
    uint256[] public mSlow;

    /// @dev alpha, decayFast, decaySlow, initialMFast, initialMSlow are scaled by WAD. `binder` is the only
    ///      address allowed to call bind().
    constructor(
        uint256 numClasses,
        uint256 alpha,
        uint256 decayFast,
        uint256 decaySlow,
        uint256[] memory initialMFast,
        uint256[] memory initialMSlow,
        address binder
    ) CallerBound(binder) {
        if (numClasses < 2) revert InvalidNumClasses();
        if (alpha == 0) revert InvalidAlpha();
        if (decayFast > WAD) revert InvalidDecayFast();
        if (decaySlow >= WAD) revert InvalidDecaySlow();
        if (decayFast >= decaySlow) revert InvalidDecayOrder();

        NUM_CLASSES = numClasses;
        NUM_RELEVANT_CLASSES = numClasses - 1;
        ALPHA = alpha;
        DECAY_FAST = decayFast;
        DECAY_SLOW = decaySlow;

        mFast = initialMFast;
        mSlow = initialMSlow;

        if (mFast.length != NUM_RELEVANT_CLASSES) revert InvalidInitialMFastLength();
        if (mSlow.length != NUM_RELEVANT_CLASSES) revert InvalidInitialMSlowLength();
    }

    /// @inheritdoc IGroupFn
    function zSpaceIndices(int256[] memory oldZSpaceIndices, uint256[] memory prediction)
        external
        returns (int256[] memory)
    {
        _checkAuthorizedCaller();

        if (prediction.length != NUM_CLASSES) revert InvalidPredictionLength();

        uint256 slowSum;

        for (uint256 i = 0; i < NUM_RELEVANT_CLASSES; i++) {
            // observation = unconditional class score (index 0 is the irrelevant class)
            uint256 observation = prediction[i + 1];

            // newM = decay * m + observation
            uint256 newMFast = DECAY_FAST.mulWad(mFast[i]) + observation;
            uint256 newMSlow = DECAY_SLOW.mulWad(mSlow[i]) + observation;

            mFast[i] = newMFast;
            mSlow[i] = newMSlow;

            // Normalize each EMA by its horizon before comparing: (1 - decay) * m recovers the underlying mean
            // level (a decayed EMA settles at observationMean / (1 - decay)), so ALPHA is the same fraction of
            // the fast and slow terms. Without this, the fast and slow EMAs sit at different absolute levels
            // purely because of their horizons, and a matching stationary distribution yields unequal indices.
            uint256 normFast = (WAD - DECAY_FAST).mulWad(newMFast) + ALPHA;
            uint256 normSlow = (WAD - DECAY_SLOW).mulWad(newMSlow) + ALPHA;

            // intermediate z-space index = normFast / normSlow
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
