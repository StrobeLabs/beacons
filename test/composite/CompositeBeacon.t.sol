// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { CompositeBeacon } from "../../src/core/composite/CompositeBeacon.sol";
import { CompositeBeaconFactory } from "../../src/core/composite/CompositeBeaconFactory.sol";
import { WeightedSum } from "../../src/core/composite/composers/WeightedSum.sol";
import { WeightedSumCompositeFactory } from "../../src/core/factories/WeightedSumCompositeFactory.sol";
import { IBeacon } from "../../src/interfaces/IBeacon.sol";
import { IComposer } from "../../src/interfaces/IComposer.sol";
import { ICompositeBeacon } from "../../src/interfaces/ICompositeBeacon.sol";
import { WAD } from "../../src/libraries/Constants.sol";
import { Test } from "forge-std/Test.sol";

contract CompositeBeaconTest is Test {
    address internal keeper = makeAddr("keeper");
    address internal attacker = makeAddr("attacker");

    IBeacon[] internal referenceBeacons;
    IComposer internal composer;

    function setUp() public {
        // Each weight is 1e18, so the basket index is the sum of the two indices.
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
        (uint256 index, uint256 updatedAt) = beacon.index();
        assertEq(index, 350);
        assertEq(updatedAt, block.timestamp);
    }

    function test_Index_UsesOldestConstituentUpdate() public {
        // Use a literal timestamp. The IR optimizer can defer a block.timestamp read until after vm.warp.
        uint256 t0 = 1_000_000;
        vm.warp(t0);
        MockMutableBeacon a = new MockMutableBeacon(100);
        MockMutableBeacon b = new MockMutableBeacon(250);
        IBeacon[] memory refs = new IBeacon[](2);
        refs[0] = a;
        refs[1] = b;
        CompositeBeacon beacon = new CompositeBeacon(refs, composer, keeper);

        (uint256 index, uint256 updatedAt) = beacon.index();
        assertEq(index, 350);
        assertEq(updatedAt, t0);

        uint256 t1 = t0 + 1 hours;
        vm.warp(t1);
        a.setIndex(150);

        (index, updatedAt) = beacon.index();
        assertEq(index, 400);
        assertEq(updatedAt, t0); // b last updated at t0.

        uint256 t2 = t0 + 2 hours;
        vm.warp(t2);
        b.setIndex(250); // a now has the oldest timestamp, t1.

        (index, updatedAt) = beacon.index();
        assertEq(index, 400);
        assertEq(updatedAt, t1);
    }

    function test_Index_ThreeLegs_StaleLegAgesTheBasket() public {
        uint256 t0 = 1_000_000;
        vm.warp(t0);
        MockMutableBeacon a = new MockMutableBeacon(100);
        MockMutableBeacon b = new MockMutableBeacon(100);
        MockMutableBeacon c = new MockMutableBeacon(100);
        IBeacon[] memory refs = new IBeacon[](3);
        refs[0] = a;
        refs[1] = b;
        refs[2] = c;

        uint256[] memory weights = new uint256[](3);
        weights[0] = WAD;
        weights[1] = WAD;
        weights[2] = WAD;
        WeightedSum threeWay = new WeightedSum(weights);
        CompositeBeacon beacon = new CompositeBeacon(refs, threeWay, keeper);

        uint256 t1 = t0 + 1 hours;
        vm.warp(t1);
        a.setIndex(200);
        b.setIndex(200);

        (uint256 index, uint256 updatedAt) = beacon.index();
        assertEq(index, 500); // 200 + 200 + 100
        assertEq(updatedAt, t0); // c last updated at t0.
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

        // Twenty accepted writes would overwrite the ten-slot observation buffer.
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

    /// @dev Both hours use the keeper's sample of 350, even if a constituent changes before the average is read.
    function test_TwAvg_ExtrapolatesFromKeeperSampleNotLiveSpike() public {
        MockMutableBeacon a = new MockMutableBeacon(100);
        MockMutableBeacon b = new MockMutableBeacon(250);
        IBeacon[] memory refs = new IBeacon[](2);
        refs[0] = a;
        refs[1] = b;

        CompositeBeacon beacon = new CompositeBeacon(refs, composer, keeper);
        beacon.increaseCardinalityCap(10); // retain the t0 observation across the keeper update

        // The keeper samples the basket one hour after deployment.
        uint256 t0 = block.timestamp;
        vm.warp(t0 + 1 hours);
        vm.prank(keeper);
        beacon.update();

        // Change a constituent at the end of the second hour without taking a keeper sample.
        vm.warp(t0 + 2 hours);
        a.setIndex(100_000); // The live basket now reads 100,250.

        // Using the live price for the second hour would give an average of 50,300.
        assertEq(beacon.twAvg(2 hours), 350, "twAvg must not backfill the interval with a live constituent spike");
    }
}

/// @dev Returns a fixed index and deployment timestamp.
contract MockBeacon is IBeacon {
    uint256 private immutable _INDEX;
    uint256 private immutable _UPDATED_AT;

    constructor(uint256 index_) {
        _INDEX = index_;
        _UPDATED_AT = block.timestamp;
    }

    function index() external view override returns (uint256, uint256) {
        return (_INDEX, _UPDATED_AT);
    }

    function twAvg(uint32) external view override returns (uint256) {
        return _INDEX;
    }

    function increaseCardinalityCap(uint16) external pure override { }
}

/// @dev Updates the index and timestamp together when a test changes the value.
contract MockMutableBeacon is IBeacon {
    uint256 private _index;
    uint256 private _updatedAt;

    constructor(uint256 index_) {
        _index = index_;
        _updatedAt = block.timestamp;
    }

    function setIndex(uint256 index_) external {
        _index = index_;
        _updatedAt = block.timestamp;
    }

    function index() external view override returns (uint256, uint256) {
        return (_index, _updatedAt);
    }

    function twAvg(uint32) external view override returns (uint256) {
        return _index;
    }

    function increaseCardinalityCap(uint16) external pure override { }
}
