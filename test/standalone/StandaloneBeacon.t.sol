// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";

import { StandaloneBeacon } from "../../src/core/standalone/StandaloneBeacon.sol";
import { Bounded } from "../../src/core/standalone/transforms/Bounded.sol";
import { Unbounded } from "../../src/core/standalone/transforms/Unbounded.sol";
import { IBaseFn } from "../../src/interfaces/IBaseFn.sol";
import { IPreprocessor } from "../../src/interfaces/IPreprocessor.sol";
import { IVerifier } from "../../src/interfaces/IVerifier.sol";
import { EXP_OVERFLOW, Q96, WAD } from "../../src/libraries/Constants.sol";
import { Test } from "forge-std/Test.sol";

contract StandaloneBeaconTest is Test {
    function test_BoundedInitialization_DoesNotSnapToMidpointOnFirstUpdate() public {
        uint256 initialIndex = 25 * Q96;
        StandaloneBeacon beacon = new StandaloneBeacon(
            new MockVerifier(), new MockPreprocessor(), new MockBaseFn(0), new Bounded(0, 100 * Q96, WAD), initialIndex
        );

        beacon.update("", abi.encode(_singleValueArray(0)));

        assertApproxEqAbs(_index(beacon), initialIndex, initialIndex / 1e9 + 1);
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

    /// @dev Two positive updates would take z past the exponent limit. The beacon caps z there and applies
    /// the next negative update from that limit.
    function test_UnboundedFeed_SurvivesExtremeAccumulation() public {
        MockBaseFn baseFn = new MockBaseFn(15e18);
        Unbounded transform = new Unbounded(WAD);
        StandaloneBeacon beacon =
            new StandaloneBeacon(new MockVerifier(), new MockPreprocessor(), baseFn, transform, WAD);

        beacon.update("", abi.encode(_singleValueArray(0))); // z = 15e18
        beacon.update("", abi.encode(_singleValueArray(0))); // The second update caps z at 20e18.
        assertEq(_index(beacon), transform.toIndex(EXP_OVERFLOW), "index saturates at the domain edge");

        baseFn.setDelta(-5e18);
        beacon.update("", abi.encode(_singleValueArray(0))); // z = 15e18
        assertLt(_index(beacon), transform.toIndex(EXP_OVERFLOW), "first opposite report moves the index");
    }

    /// @dev The first negative report after repeated positive reports must move the index below the sigmoid
    /// limit.
    function test_BoundedReversal_RespondsImmediatelyAfterSaturation() public {
        MockBaseFn baseFn = new MockBaseFn(15e18);
        Bounded transform = new Bounded(0, 100e18, WAD); // zBounds = +-20e18
        StandaloneBeacon beacon =
            new StandaloneBeacon(new MockVerifier(), new MockPreprocessor(), baseFn, transform, 50e18);

        for (uint256 i = 0; i < 3; i++) {
            beacon.update("", abi.encode(_singleValueArray(0)));
        }
        uint256 saturated = _index(beacon);
        assertEq(saturated, transform.toIndex(20e18), "published index saturates at the sigmoid edge");

        baseFn.setDelta(-15e18);
        beacon.update("", abi.encode(_singleValueArray(0))); // At z = 5e18 the sigmoid is about 0.9933.
        assertLt(_index(beacon), 99.5e18, "one opposite report must pull the index off the boundary");
    }

    /// @dev A near-boundary seed can map above maxZ. The first negative report must start at maxZ.
    function test_BoundedNearEdgeSeed_RespondsToFirstOppositeReport() public {
        MockBaseFn baseFn = new MockBaseFn(-5e18);
        Bounded transform = new Bounded(0, 100e18, WAD); // zBounds = +-20e18
        // The seed maps to about 26.99e18 in z. Starting at the 20e18 cap lets the first report reduce z to
        // 15e18.
        uint256 seed = 99_999_999_999_810_000_000;
        StandaloneBeacon beacon =
            new StandaloneBeacon(new MockVerifier(), new MockPreprocessor(), baseFn, transform, seed);

        beacon.update("", abi.encode(_singleValueArray(0))); // z = 20e18 - 5e18 = 15e18
        assertLt(_index(beacon), transform.toIndex(20e18), "first opposite report moves off the boundary");
    }

    /// @dev Perp accrual requires each reachable index to fit uint128.
    function test_BoundedReachableMax_RejectedAtConstruction() public {
        // 2e56 passes the maxIndex arithmetic bound, but the sigmoid can return almost 2e56.
        vm.expectRevert(Bounded.ReachableIndexOutOfRange.selector);
        new Bounded(0, 2e56, WAD);
    }

    /// @dev With maxIndex set to the uint128 limit, Perp can still cast the index after a neutral update.
    function test_BoundedNeutralUpdate_StaysWithinUint128() public {
        Bounded transform = new Bounded(0, uint256(type(uint128).max), WAD);
        uint256 initialIndex = 2e38; // < uint128.max and a valid toZSpace input
        StandaloneBeacon beacon = new StandaloneBeacon(
            new MockVerifier(), new MockPreprocessor(), new MockBaseFn(0), transform, initialIndex
        );

        beacon.update("", abi.encode(_singleValueArray(0))); // neutral report, dz == 0

        uint256 index = _index(beacon);
        assertLe(index, uint256(type(uint128).max), "reachable output fits uint128");
        SafeCastLib.toUint128(index); // Perp accrual uses the same cast.
    }

    /// @dev Unbounded applies the correction for this update before converting z to the published index.
    function test_Unbounded_SubtractsDriftCorrection() public {
        MockBaseFn baseFn = new MockBaseFn(5e18);
        baseFn.setDriftCorrection(2e18);
        Unbounded transform = new Unbounded(WAD);
        StandaloneBeacon beacon =
            new StandaloneBeacon(new MockVerifier(), new MockPreprocessor(), baseFn, transform, WAD);

        beacon.update("", abi.encode(_singleValueArray(0)));

        // z = dz - c = 5e18 - 2e18 = 3e18
        assertEq(_index(beacon), transform.toIndex(3e18), "unbounded index must reflect the corrected z");
    }

    /// @dev Bounded converts the raw z increment to an index even when the base function supplies a
    /// correction.
    function test_Bounded_KeepsRawIncrement() public {
        MockBaseFn baseFn = new MockBaseFn(5e18);
        baseFn.setDriftCorrection(2e18);
        Bounded transform = new Bounded(0, 100e18, WAD);
        StandaloneBeacon beacon =
            new StandaloneBeacon(new MockVerifier(), new MockPreprocessor(), baseFn, transform, 50e18);

        beacon.update("", abi.encode(_singleValueArray(0)));

        // z = dz = 5e18 (correction not applied)
        assertEq(_index(beacon), transform.toIndex(5e18), "bounded index must reflect the raw z");
    }

    function test_TransformDriftFlags() public {
        assertTrue(new Unbounded(WAD).correctsDrift(), "Unbounded opts into the Ito correction");
        assertFalse(new Bounded(0, 100e18, WAD).correctsDrift(), "Bounded keeps the raw increment");
    }

    function _index(StandaloneBeacon beacon) internal view returns (uint256 index) {
        (index,) = beacon.index();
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
