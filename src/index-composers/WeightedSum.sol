// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "../interfaces/IBeacon.sol";
import {IIndexComposer} from "../interfaces/IIndexComposer.sol";
import {Ownable} from "@solady/src/auth/Ownable.sol";
import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";

/// @title WeightedSum
/// @notice A weighted sum index composer.
contract WeightedSum is IIndexComposer, Ownable {
    using FixedPointMathLib for uint256;

    /// @notice Thrown when the lengths of the beacons and weights do not match.
    error MismatchedLengths();

    /// @notice The weights of the components. Scaled by 1e18.
    mapping(IBeacon => uint256) public weights;

    /// @notice Whether the beacon is configured for use with this composer.
    mapping(IBeacon => bool) private _configured;

    constructor(address owner, IBeacon[] memory _beacons, uint256[] memory _weights) {
        _initializeOwner(owner);

        uint256 len = _beacons.length;
        if (len != _weights.length) revert MismatchedLengths();

        for (uint256 i = 0; i < len; i++) {
            weights[_beacons[i]] = _weights[i];
            _configured[_beacons[i]] = true;
        }
    }

    /// @inheritdoc IIndexComposer
    /// @dev This function will use zero weights for unconfigured beacons.
    function compose(IBeacon[] memory beacons, uint256[] memory indices) external view returns (uint256 index) {
        uint256 len = beacons.length;
        if (len != indices.length) revert MismatchedLengths();
        for (uint256 i = 0; i < len; i++) {
            index += weights[beacons[i]].mulWad(indices[i]);
        }
    }

    /// @inheritdoc IIndexComposer
    function configured(IBeacon beacon) external view returns (bool) {
        return _configured[beacon];
    }

    /// @inheritdoc IIndexComposer
    function configured(IBeacon[] memory beacons) external view returns (bool) {
        uint256 len = beacons.length;
        for (uint256 i = 0; i < len; i++) {
            if (!_configured[beacons[i]]) return false;
        }
        return true;
    }

    /// @notice Edits the weight of a beacon.
    /// @param beacon The beacon to edit the weight of.
    /// @param weight The new weight of the beacon. Scaled by 1e18.
    function editWeight(IBeacon beacon, uint256 weight) external onlyOwner {
        weights[beacon] = weight;
        _configured[beacon] = true;
    }
}
