// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IBaseFn } from "./IBaseFn.sol";
import { IBeacon } from "./IBeacon.sol";
import { IPreprocessor } from "./IPreprocessor.sol";
import { IProofUpdatable } from "./IProofUpdatable.sol";
import { ITransform } from "./ITransform.sol";

/// @title IStandaloneBeacon
/// @notice Calculates an index from verified measurements.
interface IStandaloneBeacon is IBeacon, IProofUpdatable {
    /// @notice Returns the preprocessor that converts measurements into predictions.
    /// @return preprocessor The preprocessor.
    function preprocessor() external view returns (IPreprocessor);

    /// @notice Returns the base function that calculates z-space changes.
    /// @return baseFn The base function.
    function baseFn() external view returns (IBaseFn);

    /// @notice Returns the transform that converts z-space values to index values.
    /// @return transform The transform.
    function transform() external view returns (ITransform);
}
