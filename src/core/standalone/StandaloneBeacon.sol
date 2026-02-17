// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "../../interfaces/IBeacon.sol";
import {IIndexFn} from "../../interfaces/IIndexFn.sol";
import {IPostprocessor} from "../../interfaces/IPostprocessor.sol";
import {IPreprocessor} from "../../interfaces/IPreprocessor.sol";
import {IProofUpdatable} from "../../interfaces/IProofUpdatable.sol";
import {IStandaloneBeacon} from "../../interfaces/IStandaloneBeacon.sol";
import {ITwAvg} from "../../interfaces/ITwAvg.sol";
import {IVerifier} from "../../interfaces/IVerifier.sol";
import {TwAvg} from "../../libraries/TwAvg.sol";

/// @title StandaloneBeacon
/// @notice A beacon whose index is incrementally updated using verifiable measurement data.
contract StandaloneBeacon is IStandaloneBeacon {
    using TwAvg for TwAvg.State;

    IVerifier private _verifier;
    IPreprocessor private _preprocessor;
    IIndexFn private _indexFn;
    IPostprocessor private _postprocessor;
    uint256 private _index;
    int256 private _zSpaceIndex;

    /// @notice The state used to track and calculate a time weighted average of index.
    TwAvg.State public twAvgState;

    constructor(
        IVerifier verifier_,
        IPreprocessor preprocessor_,
        IIndexFn indexFn_,
        IPostprocessor postprocessor_,
        uint256 initialIndex_
    ) {
        _verifier = verifier_;
        _preprocessor = preprocessor_;
        _indexFn = indexFn_;
        _postprocessor = postprocessor_;
        _index = initialIndex_;
    }

    /// @inheritdoc IProofUpdatable
    function verifier() external view returns (IVerifier) {
        return _verifier;
    }

    /// @inheritdoc IStandaloneBeacon
    function preprocessor() external view returns (IPreprocessor) {
        return _preprocessor;
    }

    /// @inheritdoc IStandaloneBeacon
    function indexFn() external view returns (IIndexFn) {
        return _indexFn;
    }

    /// @inheritdoc IStandaloneBeacon
    function postprocessor() external view returns (IPostprocessor) {
        return _postprocessor;
    }

    /// @inheritdoc IBeacon
    function index() external view returns (uint256) {
        return _index;
    }

    /// @inheritdoc ITwAvg
    function twAvg(uint32 secondsAgo) external view returns (uint256) {
        return twAvgState.timeWeightedAvg(secondsAgo, uint32(block.timestamp), _index);
    }

    /// @inheritdoc ITwAvg
    function increaseCardinalityCap(uint16 newCap) external {
        twAvgState.increaseCardinalityCap(newCap);
    }

    /// @inheritdoc IProofUpdatable
    function update(bytes calldata proof, bytes calldata inputs) external {
        uint256[] memory measurement = _verifier.verify(proof, inputs);
        uint256 prediction = _preprocessor.calcPrediction(measurement);

        _zSpaceIndex += _indexFn.zDelta(prediction);
        _index = _postprocessor.transform(_zSpaceIndex);

        twAvgState.write(uint32(block.timestamp), _index);
        emit IndexUpdated(_index);
    }
}
