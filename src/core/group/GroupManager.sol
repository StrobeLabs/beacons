// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IGroupFn} from "../../interfaces/IGroupFn.sol";
import {IGroupManager} from "../../interfaces/IGroupManager.sol";
import {IGroupTransform} from "../../interfaces/IGroupTransform.sol";
import {IMemberBeacon} from "../../interfaces/IMemberBeacon.sol";
import {IVerifier} from "../../interfaces/IVerifier.sol";
import {BindingLib} from "../../libraries/BindingLib.sol";
import {MemberBeacon} from "./MemberBeacon.sol";

/// @title GroupManager
/// @notice A manager for a group of beacons.
contract GroupManager is IGroupManager {
    IVerifier private immutable VERIFIER;
    IGroupFn private immutable GROUP_FN;
    IGroupTransform private immutable GROUP_TRANSFORM;
    uint256 private immutable BEACON_COUNT;

    IMemberBeacon[] private _memberBeacons;
    uint256[] private _indices;
    int256[] private _zSpaceIndices;

    /// @notice Thrown when the initial z-space indices length does not match the beacon count.
    error InvalidInitialZSpaceIndicesLength();

    constructor(
        uint256[] memory _initialIndices,
        int256[] memory _initialZSpaceIndices,
        IVerifier _verifier,
        IGroupFn _groupFn,
        IGroupTransform _groupTransform
    ) {
        VERIFIER = _verifier;
        GROUP_FN = _groupFn;
        GROUP_TRANSFORM = _groupTransform;

        BEACON_COUNT = _initialIndices.length;
        if (_initialZSpaceIndices.length != BEACON_COUNT) revert InvalidInitialZSpaceIndicesLength();

        _memberBeacons = new IMemberBeacon[](BEACON_COUNT);
        for (uint256 i = 0; i < BEACON_COUNT; i++) {
            _memberBeacons[i] = new MemberBeacon(this, _initialIndices[i]);
        }

        _indices = new uint256[](BEACON_COUNT);
        _zSpaceIndices = _initialZSpaceIndices;

        BindingLib.bindComponent(address(_verifier));
        BindingLib.bindComponent(address(_groupFn));
    }

    function verifier() external view returns (IVerifier) {
        return VERIFIER;
    }

    function groupFn() external view returns (IGroupFn) {
        return GROUP_FN;
    }

    function groupTransform() external view returns (IGroupTransform) {
        return GROUP_TRANSFORM;
    }

    function memberBeacons() external view returns (IMemberBeacon[] memory) {
        return _memberBeacons;
    }

    function update(bytes calldata proof, bytes calldata inputs) external {
        uint256[] memory prediction = VERIFIER.verify(proof, inputs);
        _zSpaceIndices = GROUP_FN.zSpaceIndices(_zSpaceIndices, prediction);
        if (_zSpaceIndices.length != BEACON_COUNT) revert InvalidZSpaceIndicesLength();

        _indices = GROUP_TRANSFORM.toIndices(_zSpaceIndices);
        if (_indices.length != BEACON_COUNT) revert InvalidIndicesLength();

        for (uint256 i = 0; i < BEACON_COUNT; i++) {
            _memberBeacons[i].update(_indices[i]);
        }
    }
}
