// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "./IBeacon.sol";
import {IIndexFn} from "./IIndexFn.sol";
import {IPostprocessor} from "./IPostprocessor.sol";
import {IPreprocessor} from "./IPreprocessor.sol";
import {IProofUpdatable} from "./IProofUpdatable.sol";

/// @title IStandaloneBeacon
/// @notice Interface for beacons whose index updates are derived from verifiable measurements.
interface IStandaloneBeacon is IBeacon, IProofUpdatable {
    /// @notice Returns the beacon's preprocessor.
    /// @return preprocessor The preprocessor.
    function preprocessor() external view returns (IPreprocessor);

    /// @notice Returns the beacon's index function.
    /// @return indexFn The index function.
    function indexFn() external view returns (IIndexFn);

    /// @notice Returns the beacon's postprocessor.
    /// @return postprocessor The postprocessor.
    function postprocessor() external view returns (IPostprocessor);
}
