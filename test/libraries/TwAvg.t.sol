// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { MAX_TRACKED_VAL, TwAvg } from "../../src/libraries/TwAvg.sol";
import { Test } from "forge-std/Test.sol";

contract TwAvgTest is Test {
    TwAvgHarness internal h;

    function setUp() public {
        h = new TwAvgHarness();
    }

    function test_TimeWeightedAvg_ZeroValueOverWindow_ReturnsZeroNotSpot() public {
        h.initialize(0);
        h.increaseCardinalityCap(2); // Keep the initial observation.
        h.write(1 days, 0);

        // The spot value just rose to 500 after a full day at zero.
        assertEq(h.twAvg(1 days, 1 days, 500), 0);
    }

    function test_TimeWeightedAvg_WeightsHistoricalValuesCorrectly() public {
        h.initialize(0);
        h.increaseCardinalityCap(10);

        h.write(1 days, 100);
        h.write(2 days, 200);

        assertEq(h.twAvg(2 days, 2 days, 300), 150);
    }

    function test_TimeWeightedAvg_TrailingExtrapolationUsesCurrentValue() public {
        h.initialize(0);
        h.increaseCardinalityCap(10);

        h.write(1 days, 100);
        h.write(2 days, 200);

        // The window covers one day at 200 and one day at the current value of 300.
        assertEq(h.twAvg(2 days, 3 days, 300), 250);
    }

    function test_TimeWeightedAvg_ZeroWindow_ReturnsCurrentValue() public {
        h.initialize(0);
        assertEq(h.twAvg(0, 1 days, 777), 777);
    }

    function test_TimeWeightedAvg_SingleObservation_ExtrapolatesCurrentValue() public {
        h.initialize(0);
        assertEq(h.twAvg(1 days, 1 days, 500), 500);
    }

    function test_Write_RejectsValueAboveMaxTracked() public {
        h.initialize(0);
        vm.expectRevert(TwAvg.TrackedValTooLarge.selector);
        h.write(1 days, MAX_TRACKED_VAL + 1);
    }

    function test_Write_AcceptsMaxTrackedValue() public {
        h.initialize(0);
        h.increaseCardinalityCap(2); // Keep the initial observation.
        h.write(1 days, MAX_TRACKED_VAL);
        assertEq(h.twAvg(1 days, 1 days, 0), MAX_TRACKED_VAL);
        assertLe(MAX_TRACKED_VAL * type(uint32).max, type(uint216).max, "invariant: no overflow over any horizon");
    }
}

contract TwAvgHarness {
    using TwAvg for TwAvg.State;

    TwAvg.State internal state;

    function initialize(uint32 timestamp) external {
        state.initialize(timestamp);
    }

    function write(uint32 timestamp, uint256 value) external {
        state.write(timestamp, value);
    }

    function increaseCardinalityCap(uint16 newCap) external {
        state.increaseCardinalityCap(newCap);
    }

    function twAvg(uint32 lookbackWindow, uint32 blockTimestamp, uint256 currentVal) external view returns (uint256) {
        return state.timeWeightedAvg(lookbackWindow, blockTimestamp, currentVal);
    }
}
