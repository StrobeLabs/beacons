// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IdentityBeacon } from "../../src/core/identity/IdentityBeacon.sol";
import { IVerifier } from "../../src/interfaces/IVerifier.sol";
import { Test } from "forge-std/Test.sol";

contract IdentityBeaconTwapTest is Test {
    function _singleValue(uint256 value) internal pure returns (uint256[] memory arr) {
        arr = new uint256[](1);
        arr[0] = value;
    }

    function test_Index_TracksLastAcceptedUpdate() public {
        uint256 t0 = 1_000_000;
        vm.warp(t0);
        IdentityBeacon beacon = new IdentityBeacon(new MockIdentityVerifier(), 100);

        (uint256 index, uint256 updatedAt) = beacon.index();
        assertEq(index, 100);
        assertEq(updatedAt, t0);

        vm.warp(t0 + 1 days);
        beacon.update("", abi.encode(_singleValue(200)));

        (index, updatedAt) = beacon.index();
        assertEq(index, 200);
        assertEq(updatedAt, t0 + 1 days);
    }

    function test_Twap_WeightsPreviousIndexOverElapsedInterval() public {
        uint256 t0 = 1_000_000;
        vm.warp(t0);
        IdentityBeacon beacon = new IdentityBeacon(new MockIdentityVerifier(), 100);
        beacon.increaseCardinalityCap(10);

        vm.warp(t0 + 1 days);
        beacon.update("", abi.encode(_singleValue(200)));

        vm.warp(t0 + 2 days);

        // The index held at 100 for the first day and 200 for the second.
        assertEq(beacon.twAvg(2 days), 150);
    }
}

/// @dev Decodes measurements without checking a signature.
contract MockIdentityVerifier is IVerifier {
    function verify(bytes calldata, bytes calldata inputs) external pure returns (uint256[] memory) {
        return abi.decode(inputs, (uint256[]));
    }
}
