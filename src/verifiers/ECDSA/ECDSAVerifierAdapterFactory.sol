// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {ECDSAVerifierAdapter} from "./ECDSAVerifierAdapter.sol";

/// @title ECDSAVerifierAdapterFactory
/// @notice A factory for creating ECDSAVerifierAdapter instances.
contract ECDSAVerifierAdapterFactory {
    /// @notice Creates a new ECDSAVerifierAdapter instance.
    /// @param signer The address of the signer.
    /// @return ecdsaVerifierAdapter The newly created ECDSAVerifierAdapter instance.
    function createVerifierAdapter(address signer) external returns (ECDSAVerifierAdapter) {
        return new ECDSAVerifierAdapter(signer);
    }
}
