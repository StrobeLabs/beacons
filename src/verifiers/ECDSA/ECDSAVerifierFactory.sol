// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {ECDSAVerifier} from "./ECDSAVerifier.sol";

/// @title ECDSAVerifierFactory
/// @notice A factory for creating ECDSAVerifier instances.
contract ECDSAVerifierFactory {
    /// @notice Creates a new ECDSAVerifier instance.
    /// @param signer The address of the signer.
    /// @return ecdsaVerifier The newly created ECDSAVerifier instance.
    function createVerifier(address signer) external returns (ECDSAVerifier) {
        return new ECDSAVerifier(signer);
    }
}
