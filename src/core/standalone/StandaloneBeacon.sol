// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";

import { IBaseFn } from "../../interfaces/IBaseFn.sol";
import { IBeacon } from "../../interfaces/IBeacon.sol";
import { IPreprocessor } from "../../interfaces/IPreprocessor.sol";
import { IProofUpdatable } from "../../interfaces/IProofUpdatable.sol";
import { IStandaloneBeacon } from "../../interfaces/IStandaloneBeacon.sol";
import { ITransform } from "../../interfaces/ITransform.sol";
import { ITwAvg } from "../../interfaces/ITwAvg.sol";
import { IVerifier } from "../../interfaces/IVerifier.sol";

import { TwAvg } from "../../libraries/TwAvg.sol";

/// @title StandaloneBeacon
/// @notice See the documentation in {IStandaloneBeacon}.
contract StandaloneBeacon is IStandaloneBeacon {
    using TwAvg for TwAvg.State;
    using FixedPointMathLib for int256;

    /// @dev Authenticates reports accepted by this parent.
    IVerifier private immutable _VERIFIER;
    /// @dev Converts verified measurements into scalar predictions.
    IPreprocessor private immutable _PREPROCESSOR;
    /// @dev Calculates per-report latent movement and drift correction.
    IBaseFn private immutable _BASE_FN;
    /// @dev Maps between latent state and published scalar indices.
    ITransform private immutable _TRANSFORM;
    /// @dev Cached _TRANSFORM.correctsDrift(): whether to subtract the base function's per-update Itô
    /// correction before accumulating z, making the published index a martingale.
    bool private immutable _CORRECTS_DRIFT;

    /// @dev The last published index in the configured index scale.
    uint256 private _index;
    /// @dev Timestamp of the last accepted update, initialized at deployment.
    uint256 private _updatedAt;
    /// @dev The accumulated scalar latent index, scaled by 1e18.
    int256 private _zSpaceIndex;
    /// @dev Circular observation buffer and cumulative time-weighted values.
    TwAvg.State private _twAvgState;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Initializes StandaloneBeacon configuration.
    /// @param verifier_ The verifier that authenticates measurements for this beacon.
    /// @param preprocessor_ The preprocessor that converts measurements into predictions.
    /// @param baseFn_ The stateful base function that calculates latent index movements.
    /// @param transform_ The transform that maps between latent state and published index values.
    /// @param initialIndex The creator-supplied initial index, using the consumer's index scale.
    constructor(
        IVerifier verifier_,
        IPreprocessor preprocessor_,
        IBaseFn baseFn_,
        ITransform transform_,
        uint256 initialIndex
    ) {
        _VERIFIER = verifier_;
        _PREPROCESSOR = preprocessor_;
        _BASE_FN = baseFn_;
        _TRANSFORM = transform_;
        _CORRECTS_DRIFT = transform_.correctsDrift();
        // Clamp the seed too: toZSpace of a valid near-edge index can land outside the transform's
        // meaningful domain, which would recreate hidden latent state at bootstrap (see update()).
        (int256 minZ, int256 maxZ) = transform_.zBounds();
        _zSpaceIndex = FixedPointMathLib.clamp(transform_.toZSpace(initialIndex), minZ, maxZ);
        _index = initialIndex;
        _updatedAt = block.timestamp;

        _twAvgState.initialize(uint32(block.timestamp));
        // the verifier and base function are CallerBound; the deployer (their binder) must bind them to
        // this beacon after construction before update() can be called.
    }

    /*//////////////////////////////////////////////////////////////////////////
                                 BEACON INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IProofUpdatable
    function verifier() external view override returns (IVerifier) {
        return _VERIFIER;
    }

    /// @inheritdoc IStandaloneBeacon
    function preprocessor() external view override returns (IPreprocessor) {
        return _PREPROCESSOR;
    }

    /// @inheritdoc IStandaloneBeacon
    function baseFn() external view override returns (IBaseFn) {
        return _BASE_FN;
    }

    /// @inheritdoc IStandaloneBeacon
    function transform() external view override returns (ITransform) {
        return _TRANSFORM;
    }

    /// @inheritdoc IBeacon
    function index() external view override returns (uint256 index_, uint256 updatedAt) {
        return (_index, _updatedAt);
    }

    /// @inheritdoc ITwAvg
    function twAvg(uint32 secondsAgo) external view override returns (uint256) {
        return _twAvgState.timeWeightedAvg(secondsAgo, uint32(block.timestamp), _index);
    }

    /// @inheritdoc ITwAvg
    function increaseCardinalityCap(uint16 newCap) external override {
        _twAvgState.increaseCardinalityCap(newCap);
    }

    /// @inheritdoc IProofUpdatable
    function update(bytes calldata proof, bytes calldata inputs) external override {
        uint256[] memory measurement = _VERIFIER.verify(proof, inputs);
        uint256 prediction = _PREPROCESSOR.calcPrediction(measurement);

        // record the previous index over the elapsed interval before overwriting it
        _twAvgState.write(uint32(block.timestamp), _index);

        // Clamp the stored z into the transform's meaningful domain. Without the clamp, latent movement
        // accumulated outside that domain either reverts toIndex -- and a reverting update rolls back the
        // verifier's nonce, so the feed freezes at a stale price -- or silently saturates the published
        // index while invisible latent state builds up that a genuine reversal must first unwind before
        // the price responds.
        (int256 minZ, int256 maxZ) = _TRANSFORM.zBounds();
        // Price-neutral (Itô) correction: for a drift-correcting transform (Unbounded), subtract the base
        // function's per-update c_t so the exponentiated index is a martingale, E[exp(dz - c_t) | F] == 1.
        // Bounded keeps the raw increment (its curvature is the intended mean-reversion).
        int256 dz = _BASE_FN.zDelta(prediction);
        if (_CORRECTS_DRIFT) dz -= _BASE_FN.driftCorrection();
        _zSpaceIndex = (_zSpaceIndex + dz).clamp(minZ, maxZ);
        _index = _TRANSFORM.toIndex(_zSpaceIndex);
        _updatedAt = block.timestamp;

        emit IndexUpdated(_index);
    }
}
