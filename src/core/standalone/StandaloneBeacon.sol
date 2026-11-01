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
/// @notice Updates an index from verified measurements using a preprocessor, base function, and transform.
contract StandaloneBeacon is IStandaloneBeacon {
    using TwAvg for TwAvg.State;
    using FixedPointMathLib for int256;

    /// @dev Authenticates the measurements in each report.
    IVerifier private immutable _VERIFIER;
    /// @dev Converts verified measurements into scalar predictions.
    IPreprocessor private immutable _PREPROCESSOR;
    /// @dev Calculates the change in z and the drift correction for each prediction.
    IBaseFn private immutable _BASE_FN;
    /// @dev Converts between z and the published index.
    ITransform private immutable _TRANSFORM;
    /// @dev Whether the transform requires the base function's drift correction.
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

    /// @notice Sets the components and seeds the index and its observation history.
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
        // A seed near a sigmoid boundary can map outside zBounds even when the index itself is valid.
        (int256 minZ, int256 maxZ) = transform_.zBounds();
        _zSpaceIndex = FixedPointMathLib.clamp(transform_.toZSpace(initialIndex), minZ, maxZ);
        _index = initialIndex;
        _updatedAt = block.timestamp;

        _twAvgState.initialize(uint32(block.timestamp));
        // Caller-bound verifiers and base functions each require their binder to bind them to this beacon
        // before the first update.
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

        // The previous index applies to the interval that just ended.
        _twAvgState.write(uint32(block.timestamp), _index);

        // Clamp z to keep Unbounded.toIndex within range and let a reversal move Bounded off its limit on the
        // next report.
        (int256 minZ, int256 maxZ) = _TRANSFORM.zBounds();
        // Unbounded uses the correction from this call to zDelta. Bounded uses the raw delta.
        int256 dz = _BASE_FN.zDelta(prediction);
        if (_CORRECTS_DRIFT) dz -= _BASE_FN.driftCorrection();
        _zSpaceIndex = (_zSpaceIndex + dz).clamp(minZ, maxZ);
        _index = _TRANSFORM.toIndex(_zSpaceIndex);
        _updatedAt = block.timestamp;

        emit IndexUpdated(_index);
    }
}
