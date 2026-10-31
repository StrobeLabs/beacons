// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IBaseFn } from "./IBaseFn.sol";
import { IBeacon } from "./IBeacon.sol";
import { IPreprocessor } from "./IPreprocessor.sol";
import { IProofUpdatable } from "./IProofUpdatable.sol";
import { ITransform } from "./ITransform.sol";

/// @title IStandaloneBeacon
/// @notice Interface for beacons whose index updates are derived from verifiable measurements.
interface IStandaloneBeacon is IBeacon, IProofUpdatable {
    /// @notice Returns the beacon's preprocessor.
    /// @return preprocessor The preprocessor.
    function preprocessor() external view returns (IPreprocessor);

    /// @notice Returns the beacon's base function.
    /// @return baseFn The base function.
    function baseFn() external view returns (IBaseFn);

    /// @notice Returns the beacon's transform.
    /// @return transform The transform.
    function transform() external view returns (ITransform);
}
