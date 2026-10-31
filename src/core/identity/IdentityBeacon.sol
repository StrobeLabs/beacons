// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IBeacon } from "../../interfaces/IBeacon.sol";
import { IProofUpdatable } from "../../interfaces/IProofUpdatable.sol";
import { ITwAvg } from "../../interfaces/ITwAvg.sol";
import { IVerifier } from "../../interfaces/IVerifier.sol";

import { TwAvg } from "../../libraries/TwAvg.sol";

/// @title IdentityBeacon
/// @notice A beacon that directly stores verified data as its index.
contract IdentityBeacon is IBeacon, IProofUpdatable {
    using TwAvg for TwAvg.State;

    /// @notice Thrown when the length of the data array returned by the verifier is not 1.
    error InvalidDataLength();

    /// @dev Authenticates reports accepted by this parent.
    IVerifier private immutable _VERIFIER;

    /// @dev The last published index in the configured index scale.
    uint256 private _index;
    /// @dev Timestamp of the last accepted update, initialized at deployment.
    uint256 private _updatedAt;
    /// @dev Circular observation buffer and cumulative time-weighted values.
    TwAvg.State private _twAvgState;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Initializes IdentityBeacon configuration.
    /// @param verifier_ The verifier that authenticates measurements for this beacon.
    /// @param initialIndex The creator-supplied initial index, using the consumer's index scale.
    constructor(IVerifier verifier_, uint256 initialIndex) {
        _VERIFIER = verifier_;
        _index = initialIndex;
        _updatedAt = block.timestamp;
        _twAvgState.initialize(uint32(block.timestamp));
        // the verifier is CallerBound; the deployer (its binder) must bind it to this beacon after
        // construction before update() can be called.
    }

    /*//////////////////////////////////////////////////////////////////////////
                                 BEACON INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IBeacon
    function index() external view override returns (uint256 index_, uint256 updatedAt) {
        return (_index, _updatedAt);
    }

    /// @inheritdoc IProofUpdatable
    function verifier() external view override returns (IVerifier) {
        return _VERIFIER;
    }

    /// @inheritdoc IProofUpdatable
    function update(bytes calldata proof, bytes calldata inputs) external override {
        uint256[] memory data = _VERIFIER.verify(proof, inputs);
        require(data.length == 1, InvalidDataLength());
        uint256 newIndex = data[0];

        // record the previous index over the elapsed interval before overwriting it
        _twAvgState.write(uint32(block.timestamp), _index);

        _index = newIndex;
        _updatedAt = block.timestamp;

        emit IndexUpdated(newIndex);
    }

    /// @inheritdoc ITwAvg
    function twAvg(uint32 secondsAgo) external view override returns (uint256) {
        return _twAvgState.timeWeightedAvg(secondsAgo, uint32(block.timestamp), _index);
    }

    /// @inheritdoc ITwAvg
    function increaseCardinalityCap(uint16 newCap) external override {
        _twAvgState.increaseCardinalityCap(newCap);
    }
}
