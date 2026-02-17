// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBaseFn} from "./IBaseFn.sol";
import {IBeacon} from "./IBeacon.sol";
import {IPostprocessor} from "./IPostprocessor.sol";
import {IPreprocessor} from "./IPreprocessor.sol";
import {IProofUpdatable} from "./IProofUpdatable.sol";

/// @title IStandaloneBeacon
/// @notice Interface for beacons whose index updates are derived from verifiable measurements.
interface IStandaloneBeacon is IBeacon, IProofUpdatable {
    /// @notice Returns the beacon's preprocessor.
    /// @return preprocessor The preprocessor.
    function preprocessor() external view returns (IPreprocessor);

    /// @notice Returns the beacon's base function.
    /// @return baseFn The base function.
    function baseFn() external view returns (IBaseFn);

    /// @notice Returns the beacon's postprocessor.
    /// @return postprocessor The postprocessor.
    function postprocessor() external view returns (IPostprocessor);
}
