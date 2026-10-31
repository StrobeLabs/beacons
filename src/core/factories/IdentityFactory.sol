// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ECDSAVerifier } from "../../verifiers/ECDSA/ECDSAVerifier.sol";
import { IdentityBeacon } from "../identity/IdentityBeacon.sol";

/// @title IdentityFactory
/// @notice A factory for creating IdentityBeacon instances with an ECDSA verifier.
contract IdentityFactory {
    /// @notice Creates a new IdentityBeacon with an ECDSAVerifier.
    /// @param signer The address of the ECDSA signer.
    /// @param initialIndex The initial index for the IdentityBeacon.
    /// @return beacon The newly created IdentityBeacon instance.
    function createBeacon(address signer, uint256 initialIndex) external returns (IdentityBeacon) {
        // this factory is the verifier's binder, so it can bind the verifier to the beacon atomically
        ECDSAVerifier verifier = new ECDSAVerifier(signer, address(this));
        IdentityBeacon beacon = new IdentityBeacon(verifier, initialIndex);
        verifier.bind(address(beacon));
        return beacon;
    }
}
