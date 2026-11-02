// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Test } from "forge-std/Test.sol";
import { CGBM } from "src/core/standalone/basefns/CGBM.sol";
import { WAD } from "src/libraries/Constants.sol";

abstract contract CGBMFixture is Test {
    uint256 internal constant _SIGMA_BASE = 0.1e18;
    uint256 internal constant _SCALING_FACTOR = WAD;
    uint256 internal constant _ALPHA = WAD / 2;
    uint256 internal constant _INITIAL_SIGMA_RATIO = WAD;
    // The maximum sigma is 10 at the variance floor of 0.0001.
    uint256 internal constant _MIN_VARIANCE = 1e14;

    function _newBound(uint256 decay) internal returns (CGBM cgbm) {
        cgbm = new CGBM(_SIGMA_BASE, _SCALING_FACTOR, _ALPHA, decay, _INITIAL_SIGMA_RATIO, _MIN_VARIANCE, address(this));
        cgbm.bind(address(this));
    }
}
