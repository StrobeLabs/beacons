// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {CallerBound} from "../../core/base/CallerBound.sol";
import {IVerifier} from "../../interfaces/IVerifier.sol";
import {ECDSA} from "@solady/src/utils/ECDSA.sol";
import {EIP712} from "@solady/src/utils/EIP712.sol";
import {EfficientHashLib} from "@solady/src/utils/EfficientHashLib.sol";

/// @title ECDSAVerifier
/// @notice A verifier that checks if a measurement was signed by a designated signer.
contract ECDSAVerifier is CallerBound, EIP712, IVerifier {
    /// @notice Thrown when the recovered signer does not match the designated signer.
    error InvalidSigner();

    /// @notice Thrown when a proof has already been used to update the index.
    error ProofReplay();

    /// @notice The EIP-712 typehash for data that is signed by the signer.
    bytes32 public constant MEASUREMENT_TYPEHASH = keccak256("Measurement(uint256[] measurement, uint256 nonce)");

    /// @notice The address authorized to sign measurements.
    address public immutable SIGNER;

    /// @notice A mapping of used proofs to prevent replay attacks.
    mapping(bytes32 => bool) public usedProofs;

    /// @dev `binder` is the only address allowed to call bind().
    constructor(address _signer, address binder) CallerBound(binder) {
        SIGNER = _signer;
    }

    /// @inheritdoc EIP712
    function _domainNameAndVersion() internal pure override returns (string memory name, string memory version) {
        name = "ECDSAVerifierAdapter";
        version = "1";
    }

    /// @inheritdoc IVerifier
    /// @dev The proof is the ECDSA signature
    function verify(bytes calldata proof, bytes calldata inputs) external returns (uint256[] memory measurement) {
        _checkAuthorizedCaller();

        bytes32 proofHash = ECDSA.canonicalHashCalldata(proof);
        if (usedProofs[proofHash]) revert ProofReplay();
        usedProofs[proofHash] = true;

        uint256 nonce;
        (measurement, nonce) = abi.decode(inputs, (uint256[], uint256));
        bytes32 _digest = _hashTypedData(EfficientHashLib.hash(abi.encode(MEASUREMENT_TYPEHASH, measurement, nonce)));

        // this will revert if the signature is invalid
        address recoveredSigner = ECDSA.recoverCalldata(_digest, proof);
        if (recoveredSigner != SIGNER) revert InvalidSigner();
    }

    /// @notice Returns the EIP-712 domain separator.
    /// @return The EIP-712 domain separator.
    function domainSeparator() external view returns (bytes32) {
        return _domainSeparator();
    }

    /// @notice Returns the EIP-712 digest for a given measurement.
    /// @param measurement The measurement to generate the digest for.
    /// @return The EIP-712 digest.
    function digest(uint256[] calldata measurement, uint256 nonce) external view returns (bytes32) {
        return _hashTypedData(EfficientHashLib.hash(abi.encode(MEASUREMENT_TYPEHASH, measurement, nonce)));
    }
}
