// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { CGBM } from "src/core/standalone/basefns/CGBM.sol";
import { HALF_WAD, WAD } from "src/libraries/Constants.sol";
import { CGBMFixture } from "test/utils/CGBMFixture.sol";

contract CGBMFuzzTest is CGBMFixture {
    /// @dev Two instances receive the same history and then different confidences in the same direction. The
    /// larger confidence must produce at least as large an absolute return.
    function testFuzz_SameDirectionMagnitude_MonotonicInConfidence(
        uint256 decay,
        uint256[8] memory history,
        uint256 magWeak,
        uint256 magStrong,
        bool positive
    )
        public
    {
        decay = bound(decay, 1, WAD);
        CGBM weak = _newBound(decay);
        CGBM strong = _newBound(decay);

        for (uint256 i = 0; i < history.length; i++) {
            uint256 p = bound(history[i], 0, WAD);
            weak.zDelta(p);
            strong.zDelta(p);
        }

        // Place both predictions on the same side of HALF_WAD. Integer division rounds odd magnitudes down
        // and preserves their order.
        uint256 nWeak = bound(magWeak, 1, WAD);
        uint256 nStrong = bound(magStrong, nWeak, WAD);
        uint256 predWeak = positive ? HALF_WAD + nWeak / 2 : HALF_WAD - nWeak / 2;
        uint256 predStrong = positive ? HALF_WAD + nStrong / 2 : HALF_WAD - nStrong / 2;

        uint256 moveWeak = _abs(weak.zDelta(predWeak));
        uint256 moveStrong = _abs(strong.zDelta(predStrong));

        assertGe(moveStrong, moveWeak, "stronger same-direction prediction must not move the index less");
    }

    function _abs(int256 x) private pure returns (uint256) {
        return x < 0 ? uint256(-x) : uint256(x);
    }
}
