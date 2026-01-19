// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IIndexComputer} from "../interfaces/IIndexComputer.sol";
import {ITwAvg} from "../interfaces/ITwAvg.sol";
import {IVerifierAdapter} from "../interfaces/IVerifierAdapter.sol";
import {TwAvg} from "../libraries/TwAvg.sol";
import {BaseBeacon} from "./BaseBeacon.sol";
import {SafeCastLib} from "@solady/utils/SafeCastLib.sol";

/// @title TwAvgBeacon
/// @notice A beacon that tracks and exposes a time weighted average of its index.
contract TwAvgBeacon is BaseBeacon, ITwAvg {
    using SafeCastLib for uint256;
    using TwAvg for TwAvg.State;

    /// @notice The state used to track and calculate a time weighted average of index.
    TwAvg.State public twAvgState;

    /// @notice Initializes the beacon and its time weighted average state.
    constructor(
        address owner,
        IVerifierAdapter verifierAdapter,
        IIndexComputer indexComputer,
        uint256 initialIndex,
        uint16 initialCardinalityCap
    ) BaseBeacon(owner, verifierAdapter, indexComputer, initialIndex) {
        twAvgState.initialize(block.timestamp.toUint32());
        twAvgState.increaseCardinalityCap(initialCardinalityCap);
    }

    /// @inheritdoc BaseBeacon
    function updateIndex(bytes calldata encodedProof, bytes calldata encodedInputs) public override {
        super.updateIndex(encodedProof, encodedInputs);
        twAvgState.write(block.timestamp.toUint32(), index());
    }

    /// @inheritdoc ITwAvg
    function twAvg(uint32 secondsAgo) external view returns (uint256) {
        return twAvgState.timeWeightedAvg(secondsAgo, block.timestamp.toUint32(), index());
    }

    /// @inheritdoc ITwAvg
    function increaseCardinalityCap(uint16 newCap) external override {
        twAvgState.increaseCardinalityCap(newCap);
    }
}
