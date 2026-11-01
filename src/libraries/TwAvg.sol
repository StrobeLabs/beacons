// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";

// Based on Uniswap's observation library.

// With at most 2^16 - 1 slots, binary search takes at most 16 iterations.
uint256 constant MAX_CARDINALITY_CAP = 65_535;

// Across the uint32 timestamp range, the sum of value * elapsed seconds is at most
// MAX_TRACKED_VAL * type(uint32).max, which fits in uint216.
uint256 constant MAX_TRACKED_VAL = uint256(type(uint216).max) / type(uint32).max;

/// @title TwAvg
/// @notice Tracks a value over time and computes its time-weighted average.
/// @dev The observation buffer starts with one slot. Anyone can pay to expand it. Once full, it overwrites
/// the oldest observation on each write.
library TwAvg {
    using SafeCastLib for uint256;

    /// @notice A write would record an interval with a value above MAX_TRACKED_VAL.
    error TrackedValTooLarge();

    /// @notice A caller's observation buffer and its current position.
    /// @param index The index of the most recent observation.
    /// @param cardinality The number of usable slots in the observations array.
    /// @param cardinalityCap The number of slots reserved for use, up to MAX_CARDINALITY_CAP.
    /// @param observations The array of observations.
    struct State {
        uint16 index;
        uint16 cardinality;
        uint16 cardinalityCap;
        Observation[MAX_CARDINALITY_CAP] observations;
    }

    /// @notice A timestamped total for calculating averages between observations.
    /// @param timestamp The observation time in seconds.
    /// @param cumulativeVal The sum of each tracked value times the seconds it was active since initialization.
    /// @param initialized Whether the slot contains an observation.
    struct Observation {
        uint32 timestamp;
        uint216 cumulativeVal;
        bool initialized;
    }

    /// @notice Records the first observation with a cumulative value of zero.
    /// @dev Call once per buffer. A beacon's average includes the creator's initial index for the time it held
    /// before the first verified update. A Perp market created during that interval uses the initial index
    /// to set its pool's starting price.
    /// @param state The caller's observation buffer.
    /// @param blockTimestamp The initialization time in seconds, truncated to uint32.
    function initialize(State storage state, uint32 blockTimestamp) internal {
        state.observations[0] = Observation({ timestamp: blockTimestamp, cumulativeVal: 0, initialized: true });
        state.cardinality = state.cardinalityCap = 1;
    }

    /// @notice Reserves more observation slots. Writes start using them at the end of the current buffer.
    /// @param state The caller's observation buffer.
    /// @param newCap The requested capacity in slots.
    function increaseCardinalityCap(State storage state, uint16 newCap) internal {
        if (newCap <= state.cardinalityCap) return;

        // Pay the initial storage cost here. Reads skip these slots until a write initializes them.
        for (uint16 i = state.cardinalityCap; i < newCap; i++) {
            state.observations[i].timestamp = 1;
        }
        state.cardinalityCap = newCap;
    }

    /// @notice Extends the cumulative total to the new timestamp.
    /// @param recentObservation The previous observation.
    /// @param blockTimestamp The new timestamp, at or after the previous observation.
    /// @param currentVal The value active between the two timestamps.
    /// @return newObservation The observation at the new timestamp.
    function _calcObservation(
        Observation memory recentObservation,
        uint32 blockTimestamp,
        uint256 currentVal
    )
        private
        pure
        returns (Observation memory newObservation)
    {
        uint32 timePassed = blockTimestamp - recentObservation.timestamp;
        return Observation({
            timestamp: blockTimestamp,
            cumulativeVal: (recentObservation.cumulativeVal + currentVal * timePassed).toUint216(),
            initialized: true
        });
    }

    /// @notice Records the value that was active since the previous observation.
    /// @dev Writes at most one observation per timestamp.
    /// @param state The caller's observation buffer.
    /// @param blockTimestamp The timestamp of the new observation.
    /// @param currentVal The value active over the elapsed interval.
    function write(State storage state, uint32 blockTimestamp, uint256 currentVal) internal {
        uint16 cardinality = state.cardinality;
        uint16 cardinalityCap = state.cardinalityCap;
        Observation memory recentObservation = state.observations[state.index];

        if (recentObservation.timestamp == blockTimestamp) return;

        require(currentVal <= MAX_TRACKED_VAL, TrackedValTooLarge());

        // Grow at the last usable slot to preserve chronological order across wraps.
        if (cardinalityCap > cardinality && state.index == (cardinality - 1)) state.cardinality = cardinalityCap;

        state.index = (state.index + 1) % state.cardinality;
        state.observations[state.index] = _calcObservation(recentObservation, blockTimestamp, currentVal);
    }

    /// @notice Finds consecutive observations that bracket the target timestamp.
    /// @dev The target must be at or after the oldest observation and before the newest.
    /// @param state The caller's observation buffer.
    /// @param oldestObservationIndex The slot holding the oldest observation.
    /// @param targetTimestamp The time to look up.
    /// @return beforeOrAt The observation at or before the target.
    /// @return atOrAfter The observation at or after the target.
    function _binarySearch(
        State storage state,
        uint16 oldestObservationIndex,
        uint32 targetTimestamp
    )
        private
        view
        returns (Observation memory beforeOrAt, Observation memory atOrAfter)
    {
        uint256 cardinality = state.cardinality;
        Observation[MAX_CARDINALITY_CAP] storage observations = state.observations;

        uint256 l = oldestObservationIndex;
        // Keep search bounds in chronological order even when the newest slot precedes the oldest.
        uint256 r = l == 0 ? state.index : l + cardinality - 1;
        uint256 i;

        while (true) {
            i = (l + r) / 2;

            beforeOrAt = observations[i % cardinality];
            atOrAfter = observations[(i + 1) % cardinality];

            if (beforeOrAt.timestamp <= targetTimestamp) {
                if (targetTimestamp <= atOrAfter.timestamp) break;
                l = i + 1;
            } else {
                r = i - 1;
            }
        }
    }

    /// @notice Finds observations on either side of the target timestamp.
    /// @dev Uses the oldest observation for earlier targets and the current value to extrapolate past the newest.
    /// @param state The caller's observation buffer.
    /// @param targetTimestamp The time to look up, at or before the current block timestamp.
    /// @param currentVal The value active since the newest observation.
    /// @return beforeOrAt The observation at or before the target, or the oldest available.
    /// @return atOrAfter The observation at or after the target.
    function _surrounding(
        State storage state,
        uint32 targetTimestamp,
        uint256 currentVal
    )
        private
        view
        returns (Observation memory beforeOrAt, Observation memory atOrAfter)
    {
        Observation[MAX_CARDINALITY_CAP] storage observations = state.observations;

        uint16 oldestObservationIndex = (state.index + 1) % state.cardinality;
        Observation memory oldest = observations[oldestObservationIndex];
        // After the buffer grows, the next slot can be empty. Slot zero still holds the oldest observation.
        if (!oldest.initialized) oldest = observations[oldestObservationIndex = 0];
        if (targetTimestamp <= oldest.timestamp) return (oldest, oldest);

        Observation memory newest = state.observations[state.index];

        if (targetTimestamp == newest.timestamp) return (newest, newest);
        if (targetTimestamp > newest.timestamp) return (newest, _calcObservation(newest, targetTimestamp, currentVal));

        return _binarySearch(state, oldestObservationIndex, targetTimestamp);
    }

    /// @notice Returns the cumulative value at the requested timestamp within retained history.
    /// @dev Interpolates between observations and uses the oldest observation for earlier requests.
    /// @param state The caller's observation buffer.
    /// @param blockTimestamp The current block timestamp.
    /// @param targetTimestamp The time to look up, at or before blockTimestamp.
    /// @param currentVal The value active since the newest observation.
    /// @return cumulativeVal The cumulative value at targetUsed.
    /// @return targetUsed The later of the requested timestamp and the oldest observation's timestamp.
    function cumulativeValAtTimestamp(
        State storage state,
        uint32 blockTimestamp,
        uint32 targetTimestamp,
        uint256 currentVal
    )
        internal
        view
        returns (uint216 cumulativeVal, uint32 targetUsed)
    {
        if (targetTimestamp == blockTimestamp) {
            Observation memory newest = state.observations[state.index];
            if (newest.timestamp != blockTimestamp) newest = _calcObservation(newest, blockTimestamp, currentVal);
            return (newest.cumulativeVal, targetTimestamp);
        }

        (Observation memory beforeOrAt, Observation memory atOrAfter) = _surrounding(state, targetTimestamp, currentVal);

        if (targetTimestamp <= beforeOrAt.timestamp) {
            return (beforeOrAt.cumulativeVal, beforeOrAt.timestamp);
        } else if (targetTimestamp == atOrAfter.timestamp) {
            return (atOrAfter.cumulativeVal, atOrAfter.timestamp);
        } else {
            uint216 totalSpan = atOrAfter.timestamp - beforeOrAt.timestamp;
            uint216 spanToTarget = targetTimestamp - beforeOrAt.timestamp;
            uint216 cvDelta = atOrAfter.cumulativeVal - beforeOrAt.cumulativeVal;

            // Interpolate the cumulative value between adjacent observations.
            return (beforeOrAt.cumulativeVal + (cvDelta * spanToTarget / totalSpan), targetTimestamp);
        }
    }

    /// @notice Averages the tracked value over the portion of the lookback window still in the buffer.
    /// @dev Returns the current value if the retained window has zero duration.
    /// @param state The caller's observation buffer.
    /// @param lookbackWindow The requested lookback in seconds.
    /// @param blockTimestamp The current block timestamp truncated to uint32.
    /// @param currentVal The value active since the newest observation.
    /// @return twAvg The time-weighted average.
    function timeWeightedAvg(
        State storage state,
        uint32 lookbackWindow,
        uint32 blockTimestamp,
        uint256 currentVal
    )
        internal
        view
        returns (uint256 twAvg)
    {
        if (lookbackWindow == 0) return currentVal;
        if (lookbackWindow > blockTimestamp) lookbackWindow = blockTimestamp;

        uint32 targetTimestamp = blockTimestamp - lookbackWindow;
        (uint256 cumulativeValStart, uint256 startTimestamp) =
            cumulativeValAtTimestamp(state, blockTimestamp, targetTimestamp, currentVal);
        (uint256 cumulativeValEnd, uint256 endTimestamp) =
            cumulativeValAtTimestamp(state, blockTimestamp, blockTimestamp, currentVal);

        uint256 delta = cumulativeValEnd - cumulativeValStart;
        return startTimestamp == endTimestamp ? currentVal : delta / (endTimestamp - startTimestamp);
    }
}
