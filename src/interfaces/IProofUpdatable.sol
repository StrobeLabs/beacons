// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IVerifier } from "./IVerifier.sol";

/// @title IProofUpdatable
/// @notice Accepts state updates backed by a proof.
interface IProofUpdatable {
    /// @notice Updates state using the measurements the verifier returns.
    /// @dev The verifier defines both encodings. If the update reverts, changes to the verifier revert with it.
    /// With a sequential verifier, submit a corrected report at the same nonce.
    /// @param proof The proof of valid inputs.
    /// @param inputs The encoded inputs the proof authenticates.
    function update(bytes calldata proof, bytes calldata inputs) external;

    /// @notice Returns the implementation's verifier.
    /// @return verifier The verifier.
    function verifier() external view returns (IVerifier);
}
