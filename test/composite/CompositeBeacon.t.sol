// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {CompositeBeacon} from "../../src/core/composite/CompositeBeacon.sol";
import {CompositeBeaconFactory} from "../../src/core/composite/CompositeBeaconFactory.sol";
import {WeightedSum} from "../../src/core/composite/composers/WeightedSum.sol";
import {WeightedSumCompositeFactory} from "../../src/core/factories/WeightedSumCompositeFactory.sol";
import {IBeacon} from "../../src/interfaces/IBeacon.sol";
import {IComposer} from "../../src/interfaces/IComposer.sol";
import {ICompositeBeacon} from "../../src/interfaces/ICompositeBeacon.sol";
import {WAD} from "../../src/libraries/Constants.sol";
import {Test} from "forge-std/Test.sol";

contract CompositeBeaconTest is Test {
    address internal keeper = makeAddr("keeper");
    address internal attacker = makeAddr("attacker");

    IBeacon[] internal referenceBeacons;
    IComposer internal composer;

    function setUp() public {
        // two reference beacons composed with equal WAD weights => index is their sum
        referenceBeacons.push(new MockBeacon(100));
        referenceBeacons.push(new MockBeacon(250));

        uint256[] memory weights = new uint256[](2);
        weights[0] = WAD;
        weights[1] = WAD;
        composer = new WeightedSum(weights);
    }

    function _newBeacon(address keeper_) internal returns (CompositeBeacon) {
        return new CompositeBeacon(referenceBeacons, composer, keeper_);
    }

    function test_Constructor_RevertsOnZeroKeeper() public {
        vm.expectRevert(ICompositeBeacon.InvalidKeeper.selector);
        _newBeacon(address(0));
    }

    function test_Keeper_ReturnsConfiguredKeeper() public {
        CompositeBeacon beacon = _newBeacon(keeper);
        assertEq(beacon.keeper(), keeper);
    }

    function test_Index_StillComposesReferenceBeacons() public {
        CompositeBeacon beacon = _newBeacon(keeper);
        assertEq(beacon.index(), 350);
    }

    function test_Update_RevertsWhenCallerIsNotKeeper() public {
        CompositeBeacon beacon = _newBeacon(keeper);

        vm.prank(attacker);
        vm.expectRevert(ICompositeBeacon.UnauthorizedUpdate.selector);
        beacon.update();
    }

    function test_Update_SucceedsForKeeper() public {
        CompositeBeacon beacon = _newBeacon(keeper);

        vm.expectEmit(true, true, true, true, address(beacon));
        emit IBeacon.IndexUpdated(350);

        vm.prank(keeper);
        beacon.update();
    }

    function test_Update_NonKeeperCannotCompressTwapWindow() public {
        CompositeBeacon beacon = _newBeacon(keeper);
        beacon.increaseCardinalityCap(10);

        // an attacker calling every block would otherwise overwrite the circular buffer (H-02);
        // the keeper gate blocks every such call regardless of how many blocks elapse
        for (uint256 i = 0; i < 20; i++) {
            vm.warp(block.timestamp + 12);
            vm.prank(attacker);
            vm.expectRevert(ICompositeBeacon.UnauthorizedUpdate.selector);
            beacon.update();
        }
    }

    function test_Factory_WiresKeeper() public {
        CompositeBeaconFactory factory = new CompositeBeaconFactory();
        CompositeBeacon beacon = factory.createBeacon(referenceBeacons, composer, keeper);

        assertEq(beacon.keeper(), keeper);

        vm.prank(attacker);
        vm.expectRevert(ICompositeBeacon.UnauthorizedUpdate.selector);
        beacon.update();
    }

    function test_WeightedSumFactory_WiresKeeper() public {
        WeightedSumCompositeFactory factory = new WeightedSumCompositeFactory();

        uint256[] memory weights = new uint256[](2);
        weights[0] = WAD;
        weights[1] = WAD;
        CompositeBeacon beacon = factory.createBeacon(referenceBeacons, weights, keeper);

        assertEq(beacon.keeper(), keeper);

        vm.prank(attacker);
        vm.expectRevert(ICompositeBeacon.UnauthorizedUpdate.selector);
        beacon.update();
    }
}

/// @dev Minimal IBeacon returning a fixed index; the TwAvg surface is unused by CompositeBeacon.
contract MockBeacon is IBeacon {
    uint256 private immutable INDEX;

    constructor(uint256 index_) {
        INDEX = index_;
    }

    function index() external view returns (uint256) {
        return INDEX;
    }

    function twAvg(uint32) external view returns (uint256) {
        return INDEX;
    }

    function increaseCardinalityCap(uint16) external {}
}
