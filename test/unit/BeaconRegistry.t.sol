// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Ownable } from "solady/src/auth/Ownable.sol";

import { BeaconRegistry } from "src/BeaconRegistry.sol";
import { IBeacon } from "src/interfaces/IBeacon.sol";
import { IBeaconRegistry } from "src/interfaces/IBeaconRegistry.sol";
import { Test } from "forge-std/Test.sol";

contract BeaconRegistryTest is Test {
    address internal owner = makeAddr("owner");
    address internal stranger = makeAddr("stranger");

    BeaconRegistry internal registry;
    ToggleBeacon internal beacon;

    function setUp() public {
        registry = new BeaconRegistry(owner);
        beacon = new ToggleBeacon(1e18);
    }

    function test_RegisterAndUnregister_HappyPath() public {
        vm.expectEmit(true, true, true, true, address(registry));
        emit IBeaconRegistry.BeaconRegistered(IBeacon(address(beacon)), 1e18);

        vm.prank(owner);
        registry.registerBeacon(IBeacon(address(beacon)));
        assertTrue(registry.isBeaconRegistered(IBeacon(address(beacon))));

        vm.expectEmit(true, true, true, true, address(registry));
        emit IBeaconRegistry.BeaconUnregistered(IBeacon(address(beacon)), 1e18);

        vm.prank(owner);
        registry.unregisterBeacon(IBeacon(address(beacon)));
        assertFalse(registry.isBeaconRegistered(IBeacon(address(beacon))));
    }

    function test_Unregister_RevertsWhenCallerIsNotOwner() public {
        vm.prank(owner);
        registry.registerBeacon(IBeacon(address(beacon)));

        vm.prank(stranger);
        vm.expectRevert(Ownable.Unauthorized.selector);
        registry.unregisterBeacon(IBeacon(address(beacon)));
    }

    function test_Unregister_SucceedsWhenBeaconIndexReverts() public {
        vm.prank(owner);
        registry.registerBeacon(IBeacon(address(beacon)));

        beacon.arm(); // index() now reverts

        // The registry emits zero when index() reverts.
        vm.expectEmit(true, true, true, true, address(registry));
        emit IBeaconRegistry.BeaconUnregistered(IBeacon(address(beacon)), 0);

        vm.prank(owner);
        registry.unregisterBeacon(IBeacon(address(beacon)));

        assertFalse(registry.isBeaconRegistered(IBeacon(address(beacon))));
    }
}

/// @dev After arm(), index() and twAvg() revert.
contract ToggleBeacon is IBeacon {
    uint256 private _index;
    bool private _reverts;

    constructor(uint256 index_) {
        _index = index_;
    }

    function arm() external {
        _reverts = true;
    }

    function index() external view override returns (uint256, uint256) {
        require(!_reverts, "index reverts");
        return (_index, block.timestamp);
    }

    function twAvg(uint32) external view override returns (uint256) {
        require(!_reverts, "twAvg reverts");
        return _index;
    }

    function increaseCardinalityCap(uint16) external pure override { }
}
