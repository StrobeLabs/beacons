// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {Passthrough} from "../../../index-engines/Passthrough/Passthrough.sol";
import {IGroupCoordinator} from "../../../interfaces/IGroupCoordinator.sol";
import {IGroupIndexEngine} from "../../../interfaces/IGroupIndexEngine.sol";
import {IGroupVerifierAdapter} from "../../../interfaces/IGroupVerifierAdapter.sol";
import {IVerifiableBeacon} from "../../../interfaces/IVerifiableBeacon.sol";
import {IVerifierAdapter} from "../../../interfaces/IVerifierAdapter.sol";
import {VerifiableBeacon} from "../../standalone/verifiable/VerifiableBeacon.sol";
import {GroupCoordinator} from "./GroupCoordinator.sol";
import {GroupMemberAdapter} from "./GroupMemberAdapter.sol";

/// @title GroupCoordinatorFactory
/// @notice Factory for creating GroupCoordinator instances with their member beacons
/// @dev Uses CREATE with nonce tracking for deterministic address prediction
contract GroupCoordinatorFactory {
    /// @notice Emitted when a new group coordinator is created
    /// @param coordinator The newly created group coordinator
    /// @param members The member beacons of the group
    event GroupCreated(IGroupCoordinator coordinator, IVerifiableBeacon[] members);

    /// @notice A shared passthrough engine for all member beacons
    Passthrough public immutable PASSTHROUGH;

    /// @notice Tracks the number of contracts deployed by this factory (acts as nonce tracker)
    /// @dev Starts at 2 because constructor deploys PASSTHROUGH (nonce goes 1->2)
    uint256 private _deploymentCount;

    constructor() {
        PASSTHROUGH = new Passthrough();
        _deploymentCount = 2; // After deploying PASSTHROUGH, nonce is 2
    }

    /// @notice Creates a new group with coordinator and member beacons
    /// @param owner The owner of the coordinator
    /// @param groupAdapter The group verifier adapter
    /// @param groupEngine The group index engine
    /// @return coordinator The newly created group coordinator
    /// @return memberBeacons The array of member VerifiableBeacon instances
    function createGroup(address owner, IGroupVerifierAdapter groupAdapter, IGroupIndexEngine groupEngine)
        external
        returns (IGroupCoordinator coordinator, IVerifiableBeacon[] memory memberBeacons)
    {
        uint256 numClasses = groupEngine.classCount();
        uint256[] memory initialIndices = groupEngine.indices();

        memberBeacons = new IVerifiableBeacon[](numClasses);
        address[] memory adapterAddrs = new address[](numClasses);

        // Current nonce is _deploymentCount
        // We'll deploy: adapters (numClasses), beacons (numClasses), then coordinator
        // Coordinator will be deployed at nonce = _deploymentCount + 2*numClasses
        uint256 coordinatorNonce = _deploymentCount + 2 * numClasses;
        address coordinatorAddr = _computeCreateAddress(address(this), coordinatorNonce);

        // Deploy adapters with predicted coordinator address
        for (uint256 i = 0; i < numClasses; i++) {
            GroupMemberAdapter adapter = new GroupMemberAdapter(IGroupCoordinator(coordinatorAddr), i);
            adapterAddrs[i] = address(adapter);
        }

        // Deploy beacons with predicted coordinator as owner
        for (uint256 i = 0; i < numClasses; i++) {
            VerifiableBeacon beacon = new VerifiableBeacon(
                coordinatorAddr, IVerifierAdapter(adapterAddrs[i]), PASSTHROUGH, initialIndices[i]
            );
            memberBeacons[i] = IVerifiableBeacon(beacon);
        }

        // Deploy coordinator - should be at predicted address
        coordinator = new GroupCoordinator(owner, groupAdapter, groupEngine, memberBeacons);
        require(address(coordinator) == coordinatorAddr, "Coordinator address mismatch");

        // Update deployment count: adapters + beacons + coordinator
        _deploymentCount += 2 * numClasses + 1;

        emit GroupCreated(coordinator, memberBeacons);
    }

    /// @dev Computes the address of a contract deployed via CREATE
    /// @param deployer The address deploying the contract
    /// @param nonce The deployer's nonce at deployment time
    function _computeCreateAddress(address deployer, uint256 nonce) internal pure returns (address) {
        bytes memory data;
        if (nonce == 0x00) {
            data = abi.encodePacked(bytes1(0xd6), bytes1(0x94), deployer, bytes1(0x80));
        } else if (nonce <= 0x7f) {
            data = abi.encodePacked(bytes1(0xd6), bytes1(0x94), deployer, uint8(nonce));
        } else if (nonce <= 0xff) {
            data = abi.encodePacked(bytes1(0xd7), bytes1(0x94), deployer, bytes1(0x81), uint8(nonce));
        } else if (nonce <= 0xffff) {
            data = abi.encodePacked(bytes1(0xd8), bytes1(0x94), deployer, bytes1(0x82), uint16(nonce));
        } else if (nonce <= 0xffffff) {
            data = abi.encodePacked(bytes1(0xd9), bytes1(0x94), deployer, bytes1(0x83), uint24(nonce));
        } else {
            data = abi.encodePacked(bytes1(0xda), bytes1(0x94), deployer, bytes1(0x84), uint32(nonce));
        }
        return address(uint160(uint256(keccak256(data))));
    }
}
