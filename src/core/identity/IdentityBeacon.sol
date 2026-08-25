// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "../../interfaces/IBeacon.sol";
import {IProofUpdatable} from "../../interfaces/IProofUpdatable.sol";
import {ITwAvg} from "../../interfaces/ITwAvg.sol";
import {IVerifier} from "../../interfaces/IVerifier.sol";
import {TwAvg} from "../../libraries/TwAvg.sol";

/// @title IdentityBeacon
/// @notice A beacon that directly stores verified data as its index.
contract IdentityBeacon is IBeacon, IProofUpdatable {
    using TwAvg for TwAvg.State;

    /// @notice Thrown when the length of the data array returned by the verifier is not 1.
    error InvalidDataLength();

    IVerifier private immutable VERIFIER;

    uint256 private _index;
    uint256 private _updatedAt;
    TwAvg.State private _twAvgState;

    constructor(IVerifier _verifier, uint256 _initialIndex) {
        VERIFIER = _verifier;
        _index = _initialIndex;
        _updatedAt = block.timestamp;
        _twAvgState.initialize(uint32(block.timestamp));
        // the verifier is CallerBound; the deployer (its binder) must bind it to this beacon after
        // construction before update() can be called.
    }

    /// @inheritdoc IBeacon
    function index() external view returns (uint256, uint256) {
        return (_index, _updatedAt);
    }

    /// @inheritdoc IBeacon
    function indexWithoutTimestamp() external view returns (uint256) {
        return _index;
    }

    /// @inheritdoc IProofUpdatable
    function verifier() external view returns (IVerifier) {
        return VERIFIER;
    }

    /// @inheritdoc IProofUpdatable
    function update(bytes calldata proof, bytes calldata inputs) external {
        uint256[] memory data = VERIFIER.verify(proof, inputs);
        if (data.length != 1) revert InvalidDataLength();
        uint256 newIndex = data[0];

        // record the previous index over the elapsed interval before overwriting it
        _twAvgState.write(uint32(block.timestamp), _index);

        _index = newIndex;
        _updatedAt = block.timestamp;

        emit IndexUpdated(newIndex);
    }

    /// @inheritdoc ITwAvg
    function twAvg(uint32 secondsAgo) external view returns (uint256) {
        return _twAvgState.timeWeightedAvg(secondsAgo, uint32(block.timestamp), _index);
    }

    /// @inheritdoc ITwAvg
    function increaseCardinalityCap(uint16 newCap) external {
        _twAvgState.increaseCardinalityCap(newCap);
    }
}
