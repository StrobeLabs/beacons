// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {MAX_TRACKED_VAL, TwAvg} from "../../src/libraries/TwAvg.sol";
import {Test} from "forge-std/Test.sol";

/// @notice H-01: time-weighted averages must reflect the value that was active during each interval,
/// and a zero average over a real window must return zero (not the spot value).
contract TwAvgTest is Test {
    TwAvgHarness internal h;

    function setUp() public {
        h = new TwAvgHarness();
    }

    /// @dev Fix B: a zero cumulative delta over a non-empty window means the value was zero over the
    /// window, so the average is zero -- not the (nonzero) spot value.
    function test_TimeWeightedAvg_ZeroValueOverWindow_ReturnsZeroNotSpot() public {
        h.initialize(0);
        h.increaseCardinalityCap(2); // retain the t0 observation alongside the write
        h.write(1 days, 0); // value was 0 over [0, 1 day]

        // spot/current value is 500, but the window saw only 0
        assertEq(h.twAvg(1 days, 1 days, 500), 0);
    }

    /// @dev Fix A: each interval is weighted by the value that was active during it (callers write the
    /// previous value): value 100 over day 1, 200 over day 2 => average 150.
    function test_TimeWeightedAvg_WeightsHistoricalValuesCorrectly() public {
        h.initialize(0);
        h.increaseCardinalityCap(10);

        h.write(1 days, 100); // 100 was active over [0, 1 day]
        h.write(2 days, 200); // 200 was active over [1 day, 2 day]

        assertEq(h.twAvg(2 days, 2 days, 300), 150);
    }

    function test_TimeWeightedAvg_TrailingExtrapolationUsesCurrentValue() public {
        h.initialize(0);
        h.increaseCardinalityCap(10);

        h.write(1 days, 100);
        h.write(2 days, 200);

        // window [1 day, 3 day]: 200 over [1,2], current 300 over [2,3] => 250
        assertEq(h.twAvg(2 days, 3 days, 300), 250);
    }

    function test_TimeWeightedAvg_ZeroWindow_ReturnsCurrentValue() public {
        h.initialize(0);
        assertEq(h.twAvg(0, 1 days, 777), 777);
    }

    function test_TimeWeightedAvg_SingleObservation_ExtrapolatesCurrentValue() public {
        h.initialize(0);
        // no writes; the current value 500 is treated as held since initialization
        assertEq(h.twAvg(1 days, 1 days, 500), 500);
    }

    /// @dev A value above MAX_TRACKED_VAL could be accepted while little time has passed and then
    ///      permanently stick the write path once cumulative + val * dt overflows uint216. It is rejected
    ///      before any state is written.
    function test_Write_RejectsValueAboveMaxTracked() public {
        h.initialize(0);
        vm.expectRevert(TwAvg.TrackedValTooLarge.selector);
        h.write(1 days, MAX_TRACKED_VAL + 1);
    }

    /// @dev The boundary value is safe over any horizon: MAX_TRACKED_VAL * type(uint32).max fits uint216.
    function test_Write_AcceptsMaxTrackedValue() public {
        h.initialize(0);
        h.increaseCardinalityCap(2); // retain the t0 observation alongside the write
        h.write(1 days, MAX_TRACKED_VAL);
        assertEq(h.twAvg(1 days, 1 days, 0), MAX_TRACKED_VAL);
        assertLe(MAX_TRACKED_VAL * type(uint32).max, type(uint216).max, "invariant: no overflow over any horizon");
    }
}

/// @dev Thin wrapper exposing the TwAvg library's internal functions for direct testing.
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
