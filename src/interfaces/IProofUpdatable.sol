// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IVerifier} from "./IVerifier.sol";

/// @title IProofUpdatable
/// @notice Interface for contracts whose state can be updated based on a verifiable proof and inputs pair.
interface IProofUpdatable {
    /// @notice Updates the implementation's state based on a proof and inputs pair.
    /// @param proof The proof of valid inputs.
    /// @param inputs The corresponding inputs, usually containing data to help calculate new state.
    /// @dev The format to pass proof and inputs is determined by the implementation's verifier logic.
    function update(bytes calldata proof, bytes calldata inputs) external;

    /// @notice Returns the implementation's verifier.
    /// @return verifier The verifier.
    function verifier() external view returns (IVerifier);
}
