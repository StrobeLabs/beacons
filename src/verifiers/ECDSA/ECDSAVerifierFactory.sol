// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ECDSAVerifier } from "./ECDSAVerifier.sol";

/// @title ECDSAVerifierFactory
/// @notice Deploys ECDSA verifiers.
contract ECDSAVerifierFactory {
    /// @notice Deploys an ECDSAVerifier with the caller as its binder.
    /// @param signer The address authorized to sign measurements.
    /// @return ecdsaVerifier The new verifier.
    /// @dev The caller must bind the verifier to its parent before the parent can verify a report.
    function createVerifier(address signer) external returns (ECDSAVerifier) {
        return new ECDSAVerifier(signer, msg.sender);
    }
}
