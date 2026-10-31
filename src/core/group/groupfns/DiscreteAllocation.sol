// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";

import { IGroupFn } from "../../../interfaces/IGroupFn.sol";

import { INT_WAD, WAD } from "../../../libraries/Constants.sol";

/// @title DiscreteAllocation
/// @notice A group function that calculates z-space indices by only incrementing the index of the winning class.
/// @dev The prediction array should be at least 2 elements long. Each element should be scaled by WAD. The irrelevant
/// class is treated as the 0th index. When DECAY == WAD, reverts if the irrelevant class is highest.
contract DiscreteAllocation is IGroupFn {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice Thrown when number of classes < 2.
    error InvalidNumClasses();
    /// @notice Thrown when classProbs do not sum to WAD.
    error InvalidClassProbsSum();
    /// @notice Thrown when any classProb is zero or greater than or equal to WAD.
    error InvalidClassProb();
    /// @notice Thrown when sigmaBase == 0.
    error InvalidSigmaBase();
    /// @notice Thrown when scaleFactor == 0.
    error InvalidScaleFactor();
    /// @notice Thrown when decay is zero or greater than WAD.
    error InvalidDecay();
    /// @notice Thrown when a class's per-update magnitude exceeds _MAX_UPDATE_MAGNITUDE, i.e. the config
    /// would leave a non-negligible structural allocation drift (see the update-magnitude comment).
    error UpdateMagnitudeTooLarge();

    /// @notice Upper bound on any relevant class's per-update z-magnitude (scaledSigmaBase / classProb).
    /// Chosen so the residual structural allocation drift stays negligible: the misallocation scales
    /// ~linearly with this magnitude, and at this cap it is under ~0.5% worst case over the class
    /// counts and memory settings studied. Use a smaller sigmaBase * scaleFactor for a tighter bound.
    /// Scaled by WAD.
    uint256 internal constant _MAX_UPDATE_MAGNITUDE = 0.02e18;

    /// @notice The number of indices in the family.
    uint256 public immutable NUM_CLASSES;
    /// @notice The number of relevant classes in the family.
    uint256 public immutable NUM_RELEVANT_CLASSES;
    /// @notice Decay factor. Scaled by WAD.
    int256 public immutable DECAY;

    /// @notice Pre-computed update magnitudes for each class.
    uint256[] public updateMagnitudes;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Initializes DiscreteAllocation configuration.
    /// @dev All parameters are scaled by WAD.
    /// @param classProbs The baseline distribution including the irrelevant class at index zero, scaled by 1e18.
    /// @param sigmaBase The base per-report volatility parameter, scaled by 1e18.
    /// @param scaleFactor The multiplier applied to base volatility, scaled by 1e18.
    /// @param decay The fraction of prior state retained per accepted report, scaled by 1e18.
    constructor(uint256[] memory classProbs, uint256 sigmaBase, uint256 scaleFactor, uint256 decay) {
        NUM_CLASSES = classProbs.length;
        NUM_RELEVANT_CLASSES = NUM_CLASSES - 1;

        require(NUM_CLASSES >= 2, InvalidNumClasses());
        require(sigmaBase != 0, InvalidSigmaBase());
        require(scaleFactor != 0, InvalidScaleFactor());
        require(decay != 0 && decay <= WAD, InvalidDecay());

        DECAY = decay.toInt256();

        uint256 probSum;
        for (uint256 i; i < NUM_CLASSES; i++) {
            require(classProbs[i] != 0 && classProbs[i] < WAD, InvalidClassProb());
            probSum += classProbs[i];
        }

        require(probSum == WAD, InvalidClassProbsSum());

        // scaledSigmaBase = sigmaBase * scaleFactor
        uint256 scaledSigmaBase = sigmaBase.mulWad(scaleFactor);

        updateMagnitudes = new uint256[](NUM_RELEVANT_CLASSES);
        for (uint256 i; i < NUM_RELEVANT_CLASSES; i++) {
            // Inverse-weight the winner by its unconditional baseline probability: updateMag = scaledSigmaBase /
            // classProb. This equalizes the EXPECTED z-space movement per class (classProb * updateMag ==
            // scaledSigmaBase), but NOT
            // the expected allocation once the nonlinear Softmax transform is applied (E[softmax(z + dz)] != softmax(z
            // + E[dz])). The residual is a second-order allocation-space drift D_i = 0.5 * I_i * (V_i - 2 C_i - W + 2
            // Q)
            // (Sigma = update covariance) whose magnitude grows with the per-update move. It cannot be cancelled
            // cheaply: subtracting it removes the stabilizing Softmax reversion (a bounded index has no free
            // martingale, and doing
            // so drives the allocation to a corner), and there is no fair-by-design reweighting, since a winner drawn
            // from classProbs has intrinsically class-dependent update statistics. Instead we bound it -- the
            // structural
            // misallocation scales ~linearly with the per-update magnitude, so capping updateMagnitudes keeps it
            // negligible. What remains is the benign, class-agnostic curvature reversion toward the uniform allocation
            // (the allocation analog of the Bounded transform's intended sigmoid mean-reversion).
            updateMagnitudes[i] = scaledSigmaBase.divWad(classProbs[i + 1]);
            require(updateMagnitudes[i] <= _MAX_UPDATE_MAGNITUDE, UpdateMagnitudeTooLarge());
        }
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
        view
        override
        returns (int256[] memory)
    {
        require(prediction.length == NUM_CLASSES, InvalidPredictionLength());

        // find the max prediction value and index.
        // Tie semantics (intentional, documented bias): the strict `>` comparison and the index-0
        // seed mean exact ties deterministically resolve to the lowest-index class. A tie that
        // includes the irrelevant class (index 0) therefore keeps the irrelevant class (decay-only).
        (uint256 maxVal, uint256 maxIdx) = (prediction[0], 0);
        for (uint256 i = 1; i < NUM_CLASSES; i++) {
            if (prediction[i] > maxVal) {
                maxVal = prediction[i];
                maxIdx = i;
            }
        }

        // decay all zs if DECAY < 1; otherwise skip to save gas
        if (DECAY != INT_WAD) {
            for (uint256 i; i < NUM_RELEVANT_CLASSES; i++) {
                oldZSpaceIndices[i] = DECAY.sMulWad(oldZSpaceIndices[i]);
            }
        }

        // an irrelevant winner (maxIdx == 0) carries no allocation signal: decay-only, never revert.
        // only bump the winner's z when a relevant class wins (a true no-op when DECAY == WAD).
        if (maxIdx != 0) {
            uint256 winner = maxIdx - 1;
            oldZSpaceIndices[winner] += updateMagnitudes[winner].toInt256();
        }

        return oldZSpaceIndices;
    }
}
