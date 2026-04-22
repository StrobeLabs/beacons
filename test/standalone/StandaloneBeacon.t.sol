// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {StandaloneBeacon} from "../../src/core/standalone/StandaloneBeacon.sol";
import {Bounded} from "../../src/core/standalone/transforms/Bounded.sol";
import {IBaseFn} from "../../src/interfaces/IBaseFn.sol";
import {IPreprocessor} from "../../src/interfaces/IPreprocessor.sol";
import {IVerifier} from "../../src/interfaces/IVerifier.sol";
import {Q96, WAD} from "../../src/libraries/Constants.sol";
import {Test} from "forge-std/Test.sol";

contract StandaloneBeaconTest is Test {
    function test_BoundedInitialization_DoesNotSnapToMidpointOnFirstUpdate() public {
        uint256 initialIndex = 25 * Q96;
        StandaloneBeacon beacon = new StandaloneBeacon(
            new MockVerifier(), new MockPreprocessor(), new MockBaseFn(0), new Bounded(0, 100 * Q96, WAD), initialIndex
        );

        beacon.update("", abi.encode(_singleValueArray(0)));

        assertApproxEqAbs(beacon.index(), initialIndex, initialIndex / 1e9 + 1);
    }

    function _singleValueArray(uint256 value) internal pure returns (uint256[] memory values) {
        values = new uint256[](1);
        values[0] = value;
    }
}

contract MockVerifier is IVerifier {
    function verify(bytes calldata, bytes calldata inputs) external pure returns (uint256[] memory measurement) {
        measurement = abi.decode(inputs, (uint256[]));
    }
}

contract MockPreprocessor is IPreprocessor {
    function calcPrediction(uint256[] memory measurement) external pure returns (uint256) {
        return measurement[0];
    }

    function measurementScale() external pure returns (uint256) {
        return WAD;
    }

    function measurementLength() external pure returns (uint256) {
        return 1;
    }
}

contract MockBaseFn is IBaseFn {
    int256 private immutable DELTA;

    constructor(int256 delta) {
        DELTA = delta;
    }

    function zDelta(uint256) external view returns (int256) {
        return DELTA;
    }
}
