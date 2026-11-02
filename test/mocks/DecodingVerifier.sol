// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IVerifier } from "src/interfaces/IVerifier.sol";

/// @dev Accepts unsigned, ABI-encoded measurements in beacon tests.
contract DecodingVerifier is IVerifier {
    function verify(bytes calldata, bytes calldata inputs) external pure returns (uint256[] memory) {
        return abi.decode(inputs, (uint256[]));
    }
}
