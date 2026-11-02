// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ECDSAVerifier } from "../../verifiers/ECDSA/ECDSAVerifier.sol";
import { StandaloneBeacon } from "../standalone/StandaloneBeacon.sol";
import { CGBM } from "../standalone/basefns/CGBM.sol";
import { Identity } from "../standalone/preprocessors/Identity.sol";
import { Bounded } from "../standalone/transforms/Bounded.sol";

/// @title LBCGBMFactory
/// @notice Deploys standalone beacons with an Identity preprocessor, CGBM base function, and Bounded
/// transform.
contract LBCGBMFactory {
    /// @notice Deploys a beacon and binds its ECDSA verifier and CGBM base function.
    /// @param signer The address of the ECDSA signer.
    /// @param measurementScale The measurement scale for the Identity preprocessor.
    /// @param sigmaBase Base volatility per report, in WAD.
    /// @param scalingFactor Base volatility multiplier, in WAD.
    /// @param alpha Exponent applied to the prediction magnitude, in WAD.
    /// @param decay Fraction of prior state retained per signal, in WAD.
    /// @param initialSigmaRatio Initial negative-to-positive magnitude ratio, in WAD.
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
