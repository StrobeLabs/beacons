// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IVerifier } from "../../interfaces/IVerifier.sol";

import { IdentityBeacon } from "./IdentityBeacon.sol";

/// @title IdentityBeaconFactory
/// @notice A factory for creating IdentityBeacon instances with a generic verifier.
contract IdentityBeaconFactory {
    /// @notice Creates a new IdentityBeacon.
    /// @param verifier The verifier instance.
    /// @param initialIndex The initial index for the beacon.
    /// @return beacon The newly created IdentityBeacon instance.
    function createBeacon(IVerifier verifier, uint256 initialIndex) external returns (IdentityBeacon) {
        return new IdentityBeacon(verifier, initialIndex);
    }
}
