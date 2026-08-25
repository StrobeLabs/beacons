// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {BeaconRegistry} from "../src/BeaconRegistry.sol";
import {IBeacon} from "../src/interfaces/IBeacon.sol";
import {IBeaconRegistry} from "../src/interfaces/IBeaconRegistry.sol";
import {Ownable} from "@solady/src/auth/Ownable.sol";
import {Test} from "forge-std/Test.sol";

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
        vm.prank(owner);
        registry.registerBeacon(IBeacon(address(beacon)));
        assertTrue(registry.isBeaconRegistered(IBeacon(address(beacon))));

        // a well-behaved beacon emits its real index at unregistration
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

    /// @dev A beacon registered while healthy can later start reverting `indexWithoutTimestamp()`.
    ///      Revocation must still succeed -- otherwise a hostile/broken beacon stays registered forever.
    ///      Pre-fix (unregister called the index read directly) this reverted and left the beacon registered.
    function test_Unregister_SucceedsWhenBeaconIndexReverts() public {
        vm.prank(owner);
        registry.registerBeacon(IBeacon(address(beacon)));

        beacon.arm(); // indexWithoutTimestamp() now reverts

        // the reverting indexWithoutTimestamp() must not block de-registration; metadata falls back to 0
        vm.expectEmit(true, true, true, true, address(registry));
        emit IBeaconRegistry.BeaconUnregistered(IBeacon(address(beacon)), 0);

        vm.prank(owner);
        registry.unregisterBeacon(IBeacon(address(beacon)));

        assertFalse(registry.isBeaconRegistered(IBeacon(address(beacon))));
    }
}

/// @dev IBeacon whose index reads can be armed to revert, simulating a beacon that turns hostile/broken after
///      registration.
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

    function indexWithoutTimestamp() external view override returns (uint256) {
        require(!_reverts, "index reverts");
        return _index;
    }

    function twAvg(uint32) external view override returns (uint256) {
        require(!_reverts, "twAvg reverts");
        return _index;
    }

    function increaseCardinalityCap(uint16) external override {}
}
