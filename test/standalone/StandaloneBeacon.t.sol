// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {StandaloneBeacon} from "../../src/core/standalone/StandaloneBeacon.sol";
import {Bounded} from "../../src/core/standalone/transforms/Bounded.sol";
import {Unbounded} from "../../src/core/standalone/transforms/Unbounded.sol";
import {IBaseFn} from "../../src/interfaces/IBaseFn.sol";
import {IPreprocessor} from "../../src/interfaces/IPreprocessor.sol";
import {IVerifier} from "../../src/interfaces/IVerifier.sol";
import {EXP_OVERFLOW, Q96, WAD} from "../../src/libraries/Constants.sol";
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

    /// @dev A sequence of individually valid reports must not push the stored z outside the transform's
    ///      domain: pre-clamp, the third update reverts Unbounded.toIndex, and because the revert rolls
    ///      back the verifier nonce the feed freezes at a stale price forever. Post-clamp the update
    ///      saturates at the domain edge and the first opposite report immediately moves the index.
    function test_UnboundedFeed_SurvivesExtremeAccumulation() public {
        MockBaseFn baseFn = new MockBaseFn(15e18);
        Unbounded transform = new Unbounded(WAD);
        StandaloneBeacon beacon =
            new StandaloneBeacon(new MockVerifier(), new MockPreprocessor(), baseFn, transform, WAD);

        beacon.update("", abi.encode(_singleValueArray(0))); // z = 15e18
        beacon.update("", abi.encode(_singleValueArray(0))); // pre-fix: z = 30e18 -> toIndex reverts, feed bricked
        assertEq(beacon.index(), transform.toIndex(EXP_OVERFLOW), "index saturates at the domain edge");

        baseFn.setDelta(-5e18);
        beacon.update("", abi.encode(_singleValueArray(0))); // z = 15e18
        assertLt(beacon.index(), transform.toIndex(EXP_OVERFLOW), "first opposite report moves the index");
    }

    /// @dev Once the published price saturates near a bound, further same-direction reports must not build
    ///      invisible latent movement: after saturation, a single opposite report must move the published
    ///      index away from the boundary. Pre-clamp the hidden z had to be unwound first.
    function test_BoundedReversal_RespondsImmediatelyAfterSaturation() public {
        MockBaseFn baseFn = new MockBaseFn(15e18);
        Bounded transform = new Bounded(0, 100e18, WAD); // zBounds = +-20e18
        StandaloneBeacon beacon =
            new StandaloneBeacon(new MockVerifier(), new MockPreprocessor(), baseFn, transform, 50e18);

        for (uint256 i = 0; i < 3; i++) {
            beacon.update("", abi.encode(_singleValueArray(0))); // pre-fix: z = 45e18; post-fix: clamped to 20e18
        }
        uint256 saturated = beacon.index();
        assertEq(saturated, transform.toIndex(20e18), "published index saturates at the sigmoid edge");

        baseFn.setDelta(-15e18);
        beacon.update("", abi.encode(_singleValueArray(0))); // post-fix: z = 5e18 -> sigmoid(5) ~ 0.9933
        assertLt(beacon.index(), 99.5e18, "one opposite report must pull the index off the boundary");
    }

    /// @dev The constructor seed must be clamped too: Bounded.toZSpace of a valid near-edge index can
    ///      return z outside zBounds, recreating hidden latent state at bootstrap that the first
    ///      opposite report would otherwise have to unwind before the published price responds.
    function test_BoundedNearEdgeSeed_RespondsToFirstOppositeReport() public {
        MockBaseFn baseFn = new MockBaseFn(-5e18);
        Bounded transform = new Bounded(0, 100e18, WAD); // zBounds = +-20e18
        // raw toZSpace(seed) ~ 26.99e18, outside zBounds; the clamp caps the stored seed at 20e18.
        // Unclamped, the first -5e18 report only reaches 21.99e18 (re-clamped to the boundary), so the
        // published index would not move at all.
        uint256 seed = 99999999999810000000;
        StandaloneBeacon beacon =
            new StandaloneBeacon(new MockVerifier(), new MockPreprocessor(), baseFn, transform, seed);

        beacon.update("", abi.encode(_singleValueArray(0))); // z = 20e18 - 5e18 = 15e18
        assertLt(beacon.index(), transform.toIndex(20e18), "first opposite report moves off the boundary");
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
    int256 private _delta;

    constructor(int256 delta) {
        _delta = delta;
    }

    function setDelta(int256 delta) external {
        _delta = delta;
    }

    function zDelta(uint256) external view returns (int256) {
        return _delta;
    }
}
