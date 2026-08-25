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
import {SafeCastLib} from "solady/utils/SafeCastLib.sol";

contract StandaloneBeaconTest is Test {
    function test_BoundedInitialization_DoesNotSnapToMidpointOnFirstUpdate() public {
        uint256 initialIndex = 25 * Q96;
        StandaloneBeacon beacon = new StandaloneBeacon(
            new MockVerifier(), new MockPreprocessor(), new MockBaseFn(0), new Bounded(0, 100 * Q96, WAD), initialIndex
        );

        beacon.update("", abi.encode(_singleValueArray(0)));

        assertApproxEqAbs(beacon.indexWithoutTimestamp(), initialIndex, initialIndex / 1e9 + 1);
    }

    function test_Index_TracksLastAcceptedUpdate() public {
        uint256 t0 = 1_000_000;
        vm.warp(t0);
        uint256 initialIndex = 25 * Q96;
        StandaloneBeacon beacon = new StandaloneBeacon(
            new MockVerifier(), new MockPreprocessor(), new MockBaseFn(0), new Bounded(0, 100 * Q96, WAD), initialIndex
        );

        (uint256 index, uint256 updatedAt) = beacon.index();
        assertEq(index, initialIndex);
        assertEq(updatedAt, t0);

        vm.warp(t0 + 1 days);
        beacon.update("", abi.encode(_singleValueArray(0)));

        (, updatedAt) = beacon.index();
        assertEq(updatedAt, t0 + 1 days);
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
        assertEq(beacon.indexWithoutTimestamp(), transform.toIndex(EXP_OVERFLOW), "index saturates at the domain edge");

        baseFn.setDelta(-5e18);
        beacon.update("", abi.encode(_singleValueArray(0))); // z = 15e18
        assertLt(
            beacon.indexWithoutTimestamp(), transform.toIndex(EXP_OVERFLOW), "first opposite report moves the index"
        );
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
        uint256 saturated = beacon.indexWithoutTimestamp();
        assertEq(saturated, transform.toIndex(20e18), "published index saturates at the sigmoid edge");

        baseFn.setDelta(-15e18);
        beacon.update("", abi.encode(_singleValueArray(0))); // post-fix: z = 5e18 -> sigmoid(5) ~ 0.9933
        assertLt(beacon.indexWithoutTimestamp(), 99.5e18, "one opposite report must pull the index off the boundary");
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
        assertLt(
            beacon.indexWithoutTimestamp(), transform.toIndex(20e18), "first opposite report moves off the boundary"
        );
    }

    /// @dev Regression: a neutral update must never snap the published index past uint128 (perp accrual
    ///      narrows the beacon index to uint128). A wide Bounded range whose reachable maximum exceeds
    ///      uint128 is now rejected at construction, so the bricking config below cannot be built...
    function test_BoundedReachableMax_RejectedAtConstruction() public {
        // maxIndex = 2e56 is constructor-valid under MaxIndexTooLarge (< type(uint256).max / WAD) but its
        // reachable maximum is ~2e56, far above uint128.max. Pre-fix, a beacon seeded below the reachable
        // floor snapped to ~4e47 on the first neutral update and bricked every uint128-narrowing consumer.
        vm.expectRevert(Bounded.ReachableIndexOutOfRange.selector);
        new Bounded(0, 2e56, WAD);
    }

    /// @dev ...and for the largest reachable-safe range, a neutral update keeps the published index within
    ///      uint128, so indexWithoutTimestamp().toUint128() (the perp-accrual narrowing) never reverts.
    function test_BoundedNeutralUpdate_StaysWithinUint128() public {
        Bounded transform = new Bounded(0, uint256(type(uint128).max), WAD);
        uint256 initialIndex = 2e38; // < uint128.max and a valid toZSpace input
        StandaloneBeacon beacon = new StandaloneBeacon(
            new MockVerifier(), new MockPreprocessor(), new MockBaseFn(0), transform, initialIndex
        );

        beacon.update("", abi.encode(_singleValueArray(0))); // neutral report, dz == 0

        assertLe(beacon.indexWithoutTimestamp(), uint256(type(uint128).max), "reachable output fits uint128");
        SafeCastLib.toUint128(beacon.indexWithoutTimestamp()); // mirrors perp accrual's narrowing; must not revert
    }

    /// @dev The unbounded pairing (correctsDrift == true) must subtract the base function's per-update
    ///      driftCorrection before accumulating z, so the exponentiated index is a martingale.
    function test_Unbounded_SubtractsDriftCorrection() public {
        MockBaseFn baseFn = new MockBaseFn(5e18);
        baseFn.setDriftCorrection(2e18);
        Unbounded transform = new Unbounded(WAD);
        StandaloneBeacon beacon =
            new StandaloneBeacon(new MockVerifier(), new MockPreprocessor(), baseFn, transform, WAD);

        beacon.update("", abi.encode(_singleValueArray(0)));

        // z = dz - c = 5e18 - 2e18 = 3e18
        assertEq(
            beacon.indexWithoutTimestamp(), transform.toIndex(3e18), "unbounded index must reflect the corrected z"
        );
    }

    /// @dev The bounded pairing (correctsDrift == false) keeps the raw increment; its sigmoid curvature is
    ///      the intended mean-reversion, so the driftCorrection is ignored.
    function test_Bounded_KeepsRawIncrement() public {
        MockBaseFn baseFn = new MockBaseFn(5e18);
        baseFn.setDriftCorrection(2e18);
        Bounded transform = new Bounded(0, 100e18, WAD);
        StandaloneBeacon beacon =
            new StandaloneBeacon(new MockVerifier(), new MockPreprocessor(), baseFn, transform, 50e18);

        beacon.update("", abi.encode(_singleValueArray(0)));

        // z = dz = 5e18 (correction not applied)
        assertEq(beacon.indexWithoutTimestamp(), transform.toIndex(5e18), "bounded index must reflect the raw z");
    }

    function test_TransformDriftFlags() public {
        assertTrue(new Unbounded(WAD).correctsDrift(), "Unbounded opts into the Ito correction");
        assertFalse(new Bounded(0, 100e18, WAD).correctsDrift(), "Bounded keeps the raw increment");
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
    int256 private _driftCorrection;

    constructor(int256 delta) {
        _delta = delta;
    }

    function setDelta(int256 delta) external {
        _delta = delta;
    }

    function setDriftCorrection(int256 correction) external {
        _driftCorrection = correction;
    }

    function zDelta(uint256) external view returns (int256) {
        return _delta;
    }

    function driftCorrection() external view returns (int256) {
        return _driftCorrection;
    }
}
