// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ECDSAVerifier } from "../../verifiers/ECDSA/ECDSAVerifier.sol";
import { StandaloneBeacon } from "../standalone/StandaloneBeacon.sol";
import { CGBM } from "../standalone/basefns/CGBM.sol";
import { Identity } from "../standalone/preprocessors/Identity.sol";
import { Bounded } from "../standalone/transforms/Bounded.sol";

/// @title LBCGBMFactory
/// @notice A factory for creating StandaloneBeacon instances pre-configured with
/// an Identity preprocessor, CGBM base function, and Bounded transform.
contract LBCGBMFactory {
    /// @notice Creates a new StandaloneBeacon with all sub-components wired together.
    /// @param signer The address of the ECDSA signer.
    /// @param measurementScale The measurement scale for the Identity preprocessor.
    /// @param sigmaBase The base sigma for CGBM.
    /// @param scalingFactor The scaling factor for CGBM.
    /// @param alpha The alpha parameter for CGBM.
    /// @param decay The decay parameter for CGBM.
    /// @param initialSigmaRatio The initial sigma ratio for CGBM.
    /// @param minVariance The lower bound on the variance factor for CGBM.
    /// @param minIndex The minimum index for the Bounded transform.
    /// @param maxIndex The maximum index for the Bounded transform.
    /// @param steepness The steepness for the Bounded transform.
    /// @param initialIndex The initial index for the StandaloneBeacon.
    /// @return beacon The newly created StandaloneBeacon instance.
    function createBeacon(
        address signer,
        uint256 measurementScale,
        uint256 sigmaBase,
        uint256 scalingFactor,
        uint256 alpha,
        uint256 decay,
        uint256 initialSigmaRatio,
        uint256 minVariance,
        uint256 minIndex,
        uint256 maxIndex,
        uint256 steepness,
        uint256 initialIndex
    )
        external
        returns (StandaloneBeacon)
    {
        // this factory is the binder for the CallerBound components, so it binds them to the beacon atomically
        ECDSAVerifier verifier = new ECDSAVerifier(signer, address(this));
        Identity preprocessor = new Identity(measurementScale);
        CGBM baseFn = new CGBM(sigmaBase, scalingFactor, alpha, decay, initialSigmaRatio, minVariance, address(this));
        Bounded transform = new Bounded(minIndex, maxIndex, steepness);
        StandaloneBeacon beacon = new StandaloneBeacon(verifier, preprocessor, baseFn, transform, initialIndex);
        verifier.bind(address(beacon));
        baseFn.bind(address(beacon));
        return beacon;
    }
}
