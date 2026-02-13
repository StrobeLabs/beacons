// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IGroupVerifierAdapter} from "../../interfaces/IGroupVerifierAdapter.sol";
import {WAD} from "../../libraries/Constants.sol";
import {ECDSA} from "@solady/src/utils/ECDSA.sol";
import {EIP712} from "@solady/src/utils/EIP712.sol";

/// @title ECDSAGroupVerifierAdapter
/// @notice A verifier that checks if group measurements were signed by a designated signer.
/// @dev Similar to ECDSAVerifierAdapter but returns uint256[] (class probabilities)
contract ECDSAGroupVerifierAdapter is EIP712, IGroupVerifierAdapter {
    /// @notice Thrown when the recovered signer does not match the designated signer.
    error InvalidSigner();

    /// @notice Thrown when measurements don't sum to WAD
    error InvalidMeasurementsSum();

    /// @notice Thrown when measurements array is empty
    error EmptyMeasurements();

    /// @notice The EIP-712 typehash for data that is signed by the signer.
    /// @dev Uses keccak256 of values array for efficiency with variable-length data
    bytes32 public constant GROUP_MEASUREMENT_TYPEHASH =
        keccak256("GroupMeasurement(bytes32 valuesHash,uint256 nonce)");

    /// @notice The address authorized to sign measurements.
    address public immutable SIGNER;

    /// @notice A mapping of used proofs to prevent replay attacks.
    mapping(bytes32 => bool) public usedProofs;

    constructor(address _signer) {
        SIGNER = _signer;
    }

    /// @inheritdoc EIP712
    function _domainNameAndVersion() internal pure override returns (string memory name, string memory version) {
        name = "ECDSAGroupVerifierAdapter";
        version = "1";
    }

    /// @inheritdoc IGroupVerifierAdapter
    /// @dev The proof is the ECDSA signature
    function verifyGroup(bytes calldata proof, bytes calldata inputs) external returns (uint256[] memory measurements) {
        bytes32 proofHash = ECDSA.canonicalHashCalldata(proof);
        if (usedProofs[proofHash]) revert ProofReuse();
        usedProofs[proofHash] = true;

        uint256 nonce;
        (measurements, nonce) = abi.decode(inputs, (uint256[], uint256));

        if (measurements.length == 0) revert EmptyMeasurements();

        // Validate sum of measurements equals WAD
        uint256 sum = 0;
        for (uint256 i = 0; i < measurements.length; i++) {
            sum += measurements[i];
        }
        if (sum != WAD) revert InvalidMeasurementsSum();

        // Hash the measurements array for the typed data
        bytes32 valuesHash = keccak256(abi.encodePacked(measurements));
        bytes32 structHash = keccak256(abi.encode(GROUP_MEASUREMENT_TYPEHASH, valuesHash, nonce));
        bytes32 _digest = _hashTypedData(structHash);

        // Verify signature
        address recoveredSigner = ECDSA.recoverCalldata(_digest, proof);
        if (recoveredSigner != SIGNER) revert InvalidSigner();
    }

    /// @inheritdoc IGroupVerifierAdapter
    function verifier() external view returns (address) {
        return address(this);
    }

    /// @notice Returns the EIP-712 domain separator.
    /// @return The EIP-712 domain separator.
    function domainSeparator() external view returns (bytes32) {
        return _domainSeparator();
    }

    /// @notice Returns the EIP-712 digest for given measurements and nonce.
    /// @param measurements The measurements array to generate the digest for.
    /// @param nonce The nonce value.
    /// @return The EIP-712 digest.
    function digest(uint256[] calldata measurements, uint256 nonce) external view returns (bytes32) {
        bytes32 valuesHash = keccak256(abi.encodePacked(measurements));
        bytes32 structHash = keccak256(abi.encode(GROUP_MEASUREMENT_TYPEHASH, valuesHash, nonce));
        return _hashTypedData(structHash);
    }
}
