// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IGroupCoordinator} from "../../../interfaces/IGroupCoordinator.sol";
import {IVerifierAdapter} from "../../../interfaces/IVerifierAdapter.sol";

/// @title GroupMemberAdapter
/// @notice A verifier adapter that reads precomputed indices from a GroupCoordinator
/// @dev Each member beacon uses this adapter to get its index from the coordinator
contract GroupMemberAdapter is IVerifierAdapter {
    /// @notice The group coordinator that computes indices
    IGroupCoordinator public immutable COORDINATOR;
    /// @notice The class index this adapter represents (0-based)
    uint256 public immutable CLASS_INDEX;

    /// @param coordinator The group coordinator that computes indices
    /// @param classIndex The class index this adapter represents
    constructor(IGroupCoordinator coordinator, uint256 classIndex) {
        COORDINATOR = coordinator;
        CLASS_INDEX = classIndex;
    }

    /// @inheritdoc IVerifierAdapter
    /// @dev Returns the precomputed index from the coordinator. Proof and inputs are ignored.
    function verify(bytes calldata, bytes calldata) external view returns (uint256 measurement) {
        return COORDINATOR.latestIndex(CLASS_INDEX);
    }

    /// @inheritdoc IVerifierAdapter
    /// @dev Returns the coordinator address as the verifier
    function verifier() external view returns (address) {
        return address(COORDINATOR);
    }
}
