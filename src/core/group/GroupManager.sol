// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IGroupFn } from "../../interfaces/IGroupFn.sol";
import { IGroupManager } from "../../interfaces/IGroupManager.sol";
import { IGroupTransform } from "../../interfaces/IGroupTransform.sol";
import { IMemberBeacon } from "../../interfaces/IMemberBeacon.sol";
import { IProofUpdatable } from "../../interfaces/IProofUpdatable.sol";
import { IVerifier } from "../../interfaces/IVerifier.sol";

import { MemberBeacon } from "./MemberBeacon.sol";

/// @title GroupManager
/// @notice Updates every member beacon from one verified prediction.
contract GroupManager is IGroupManager {
    /// @dev Verifies each prediction before the manager updates the members.
    IVerifier private immutable _VERIFIER;
    /// @dev Updates the group latent vector from verified class scores.
    IGroupFn private immutable _GROUP_FN;
    /// @dev Maps the latent vector to coordinated member indices.
    IGroupTransform private immutable _GROUP_TRANSFORM;
    /// @dev Number of member indices fixed at construction.
    uint256 private immutable _BEACON_COUNT;

    /// @dev Member feeds deployed and updated by this manager.
    IMemberBeacon[] private _memberBeacons;
    /// @dev The indices from the most recent group update, or the initial indices at deployment.
    uint256[] private _indices;
    /// @dev The stored member latent vector, scaled by 1e18.
    int256[] private _zSpaceIndices;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Deploys a member beacon for each initial index.
    /// @param initialIndices The creator-supplied member indices, using the group transform's index scale.
    /// @param verifier_ The verifier that authenticates measurements for this group.
    /// @param groupFn_ The group function that updates latent state from class predictions.
    /// @param groupTransform_ The transform that maps the latent vector to member indices.
    constructor(
        uint256[] memory initialIndices,
        IVerifier verifier_,
        IGroupFn groupFn_,
        IGroupTransform groupTransform_
    ) {
        _VERIFIER = verifier_;
        _GROUP_FN = groupFn_;
        _GROUP_TRANSFORM = groupTransform_;

        _BEACON_COUNT = initialIndices.length;
        _zSpaceIndices = groupTransform_.toZSpaceIndices(initialIndices);
        require(_zSpaceIndices.length == _BEACON_COUNT, InvalidZSpaceIndicesLength());
        _indices = initialIndices;

        _memberBeacons = new IMemberBeacon[](_BEACON_COUNT);
        for (uint256 i = 0; i < _BEACON_COUNT; i++) {
            _memberBeacons[i] = new MemberBeacon(this, initialIndices[i]);
        }
        // Before the first update, each caller-bound component's binder must bind it to this manager.
    }

    /*//////////////////////////////////////////////////////////////////////////
                                 GROUP INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IProofUpdatable
    function verifier() external view override returns (IVerifier) {
        return _VERIFIER;
    }

    /// @inheritdoc IGroupManager
    function groupFn() external view override returns (IGroupFn) {
        return _GROUP_FN;
    }

    /// @inheritdoc IGroupManager
    function groupTransform() external view override returns (IGroupTransform) {
        return _GROUP_TRANSFORM;
    }

    /// @inheritdoc IGroupManager
    function memberBeacons() external view override returns (IMemberBeacon[] memory) {
        return _memberBeacons;
    }

    /// @inheritdoc IProofUpdatable
    function update(bytes calldata proof, bytes calldata inputs) external override {
        uint256[] memory prediction = _VERIFIER.verify(proof, inputs);
        _zSpaceIndices = _GROUP_FN.zSpaceIndices(_zSpaceIndices, prediction);
        require(_zSpaceIndices.length == _BEACON_COUNT, InvalidZSpaceIndicesLength());

        _indices = _GROUP_TRANSFORM.toIndices(_zSpaceIndices);
        require(_indices.length == _BEACON_COUNT, InvalidIndicesLength());

        for (uint256 i = 0; i < _BEACON_COUNT; i++) {
            _memberBeacons[i].update(_indices[i]);
        }
    }
}
