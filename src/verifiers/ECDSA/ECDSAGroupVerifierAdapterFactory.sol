// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {ECDSAGroupVerifierAdapter} from "./ECDSAGroupVerifierAdapter.sol";

/// @title ECDSAGroupVerifierAdapterFactory
/// @notice A factory for creating ECDSAGroupVerifierAdapter instances.
contract ECDSAGroupVerifierAdapterFactory {
    /// @notice Creates a new ECDSAGroupVerifierAdapter instance.
    /// @param signer The address of the signer.
    /// @return ecdsaGroupVerifierAdapter The newly created ECDSAGroupVerifierAdapter instance.
    function createVerifierAdapter(address signer) external returns (ECDSAGroupVerifierAdapter) {
        return new ECDSAGroupVerifierAdapter(signer);
    }
}
