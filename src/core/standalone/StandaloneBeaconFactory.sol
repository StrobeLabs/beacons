// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IBaseFn } from "../../interfaces/IBaseFn.sol";
import { IPreprocessor } from "../../interfaces/IPreprocessor.sol";
import { ITransform } from "../../interfaces/ITransform.sol";
import { IVerifier } from "../../interfaces/IVerifier.sol";

import { StandaloneBeacon } from "./StandaloneBeacon.sol";

/// @title StandaloneBeaconFactory
/// @notice A factory for creating StandaloneBeacon instances with generic components.
contract StandaloneBeaconFactory {
    /// @notice Creates a new StandaloneBeacon.
    /// @param verifier The verifier instance.
    /// @param preprocessor The preprocessor instance.
    /// @param baseFn The base function instance.
    /// @param transform The transform instance.
    /// @param initialIndex The initial index for the beacon.
    /// @return beacon The newly created StandaloneBeacon instance.
    function createBeacon(
        IVerifier verifier,
        IPreprocessor preprocessor,
        IBaseFn baseFn,
        ITransform transform,
        uint256 initialIndex
    )
        external
        returns (StandaloneBeacon)
    {
        return new StandaloneBeacon(verifier, preprocessor, baseFn, transform, initialIndex);
    }
}
