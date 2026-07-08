// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {CGBM} from "../../../src/core/standalone/basefns/CGBM.sol";
import {DGBM} from "../../../src/core/standalone/basefns/DGBM.sol";
import {HALF_WAD, WAD} from "../../../src/libraries/Constants.sol";
import {Test} from "forge-std/Test.sol";

/// @notice The per-update price-neutral (Itô) correction c_t exposed by DGBM/CGBM. c_t = ln E[e^dz | F_{t-1}]
///         is F_{t-1}-measurable (depends only on the pre-observation snapshot, not the observed direction)
///         and strictly positive on a signal (Jensen). CGBM returns 0 on a no-signal sample.
contract DriftCorrectionTest is Test {
    function _dgbm() internal returns (DGBM d) {
        d = new DGBM(0.1e18, WAD, WAD, HALF_WAD, address(this));
        d.bind(address(this));
    }

    function _cgbm() internal returns (CGBM c) {
        c = new CGBM(0.1e18, WAD, WAD / 2, WAD, WAD, 1e14, address(this));
        c.bind(address(this));
    }

    function test_DGBM_DriftCorrection_PositiveAndDirectionIndependent() public {
        DGBM up = _dgbm();
        DGBM down = _dgbm();
        up.zDelta(WAD); // positive observation
        down.zDelta(0); // negative observation, identical pre-observation state
        assertGt(up.driftCorrection(), 0, "Jensen: c_t > 0");
        assertEq(up.driftCorrection(), down.driftCorrection(), "c_t depends only on F_{t-1}, not the observation");
    }

    function test_DGBM_DriftCorrection_NearMemorylessDecayDoesNotRevert() public {
        // A near-memoryless decay rounds both post-decay masses to zero (n == 0 in the correction). The update
        // is then a no-op; the correction must be zero rather than reverting on a divide-by-zero prior.
        DGBM d = new DGBM(0.1e18, WAD, 1, HALF_WAD, address(this));
        d.bind(address(this));
        assertEq(d.zDelta(WAD), int256(0), "no directional history -> zero update");
        assertEq(d.driftCorrection(), int256(0), "and zero correction, no revert");
    }

    function test_CGBM_DriftCorrection_SignalPositive_NoSignalZero() public {
        CGBM c = _cgbm();
        c.zDelta(WAD); // full-confidence signal
        assertGt(c.driftCorrection(), 0, "signal: c_t > 0");
        c.zDelta(HALF_WAD); // neutral prediction -> no-signal sample
        assertEq(c.driftCorrection(), 0, "no-signal: c_t == 0");
    }

    function test_CGBM_DriftCorrection_DirectionIndependent() public {
        CGBM up = _cgbm();
        CGBM down = _cgbm();
        up.zDelta(WAD); // x > 0, |x| = 1
        down.zDelta(0); // x < 0, |x| = 1, identical pre-observation state
        assertEq(up.driftCorrection(), down.driftCorrection(), "c_t depends only on F_{t-1}");
    }
}
