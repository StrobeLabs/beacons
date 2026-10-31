// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ECDSAVerifier } from "./ECDSAVerifier.sol";

/// @title ECDSAVerifierFactory
/// @notice A factory for creating ECDSAVerifier instances.
contract ECDSAVerifierFactory {
    /// @notice Creates a new ECDSAVerifier instance, bindable by the caller.
    /// @param signer The address of the signer.
    /// @return ecdsaVerifier The newly created ECDSAVerifier instance.
    /// @dev The caller (msg.sender) becomes the verifier's binder and must bind it to its parent.
    function createVerifier(address signer) external returns (ECDSAVerifier) {
        return new ECDSAVerifier(signer, msg.sender);
    }
}
