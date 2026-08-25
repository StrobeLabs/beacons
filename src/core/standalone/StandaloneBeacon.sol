// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBaseFn} from "../../interfaces/IBaseFn.sol";
import {IBeacon} from "../../interfaces/IBeacon.sol";
import {IPreprocessor} from "../../interfaces/IPreprocessor.sol";
import {IProofUpdatable} from "../../interfaces/IProofUpdatable.sol";
import {IStandaloneBeacon} from "../../interfaces/IStandaloneBeacon.sol";
import {ITransform} from "../../interfaces/ITransform.sol";
import {ITwAvg} from "../../interfaces/ITwAvg.sol";
import {IVerifier} from "../../interfaces/IVerifier.sol";
import {TwAvg} from "../../libraries/TwAvg.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";

/// @title StandaloneBeacon
/// @notice A beacon whose index is incrementally updated using verifiable measurement data.
contract StandaloneBeacon is IStandaloneBeacon {
    using TwAvg for TwAvg.State;
    using FixedPointMathLib for int256;

    IVerifier private immutable VERIFIER;
    IPreprocessor private immutable PREPROCESSOR;
    IBaseFn private immutable BASE_FN;
    ITransform private immutable TRANSFORM;
    /// @dev Cached TRANSFORM.correctsDrift(): whether to subtract the base function's per-update Itô
    ///      correction before accumulating z, making the published index a martingale.
    bool private immutable CORRECTS_DRIFT;

    uint256 private _index;
    uint256 private _updatedAt;
    int256 private _zSpaceIndex;
    TwAvg.State private _twAvgState;

    constructor(
        IVerifier _verifier,
        IPreprocessor _preprocessor,
        IBaseFn _baseFn,
        ITransform _transform,
        uint256 _initialIndex
    ) {
        VERIFIER = _verifier;
        PREPROCESSOR = _preprocessor;
        BASE_FN = _baseFn;
        TRANSFORM = _transform;
        CORRECTS_DRIFT = _transform.correctsDrift();
        // Clamp the seed too: toZSpace of a valid near-edge index can land outside the transform's
        // meaningful domain, which would recreate hidden latent state at bootstrap (see update()).
        (int256 minZ, int256 maxZ) = _transform.zBounds();
        _zSpaceIndex = FixedPointMathLib.clamp(_transform.toZSpace(_initialIndex), minZ, maxZ);
        _index = _initialIndex;
        _updatedAt = block.timestamp;

        _twAvgState.initialize(uint32(block.timestamp));
        // the verifier and base function are CallerBound; the deployer (their binder) must bind them to
        // this beacon after construction before update() can be called.
    }

    /// @inheritdoc IProofUpdatable
    function verifier() external view returns (IVerifier) {
        return VERIFIER;
    }

    /// @inheritdoc IStandaloneBeacon
    function preprocessor() external view returns (IPreprocessor) {
        return PREPROCESSOR;
    }

    /// @inheritdoc IStandaloneBeacon
    function baseFn() external view returns (IBaseFn) {
        return BASE_FN;
    }

    /// @inheritdoc IStandaloneBeacon
    function transform() external view returns (ITransform) {
        return TRANSFORM;
    }

    /// @inheritdoc IBeacon
    function index() external view returns (uint256, uint256) {
        return (_index, _updatedAt);
    }

    /// @inheritdoc IBeacon
    function indexWithoutTimestamp() external view returns (uint256) {
        return _index;
    }

    /// @inheritdoc ITwAvg
    function twAvg(uint32 secondsAgo) external view returns (uint256) {
        return _twAvgState.timeWeightedAvg(secondsAgo, uint32(block.timestamp), _index);
    }

    /// @inheritdoc ITwAvg
    function increaseCardinalityCap(uint16 newCap) external {
        _twAvgState.increaseCardinalityCap(newCap);
    }

    /// @inheritdoc IProofUpdatable
    function update(bytes calldata proof, bytes calldata inputs) external {
        uint256[] memory measurement = VERIFIER.verify(proof, inputs);
        uint256 prediction = PREPROCESSOR.calcPrediction(measurement);

        // record the previous index over the elapsed interval before overwriting it
        _twAvgState.write(uint32(block.timestamp), _index);

        // Clamp the stored z into the transform's meaningful domain. Without the clamp, latent movement
        // accumulated outside that domain either reverts toIndex -- and a reverting update rolls back the
        // verifier's nonce, so the feed freezes at a stale price -- or silently saturates the published
        // index while invisible latent state builds up that a genuine reversal must first unwind before
        // the price responds.
        (int256 minZ, int256 maxZ) = TRANSFORM.zBounds();
        // Price-neutral (Itô) correction: for a drift-correcting transform (Unbounded), subtract the base
        // function's per-update c_t so the exponentiated index is a martingale, E[exp(dz - c_t) | F] == 1.
        // Bounded keeps the raw increment (its curvature is the intended mean-reversion).
        int256 dz = BASE_FN.zDelta(prediction);
        if (CORRECTS_DRIFT) dz -= BASE_FN.driftCorrection();
        _zSpaceIndex = (_zSpaceIndex + dz).clamp(minZ, maxZ);
        _index = TRANSFORM.toIndex(_zSpaceIndex);
        _updatedAt = block.timestamp;

        emit IndexUpdated(_index);
    }
}
