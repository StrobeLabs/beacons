// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IGroupIndexEngine} from "./IGroupIndexEngine.sol";
import {IGroupVerifierAdapter} from "./IGroupVerifierAdapter.sol";
import {IVerifiableBeacon} from "./IVerifiableBeacon.sol";

/// @title IGroupCoordinator
/// @notice Interface for coordinators that orchestrate group beacon updates
/// @dev Manages multiple VerifiableBeacon members that share state and maintain mathematical invariants
interface IGroupCoordinator {
    /// @notice Emitted when the group indices are updated
    /// @param indices The new index values for all classes
    event GroupUpdated(uint256[] indices);

    /// @notice Emitted when the group verifier adapter is changed
    /// @param newAdapter The new group verifier adapter
    event GroupVerifierAdapterUpdated(IGroupVerifierAdapter newAdapter);

    /// @notice Emitted when the group index engine is changed
    /// @param newEngine The new group index engine
    event GroupIndexEngineUpdated(IGroupIndexEngine newEngine);

    /// @notice Thrown when arrays have mismatched lengths
    error LengthMismatch();

    /// @notice Thrown when caller is not a member adapter
    error UnauthorizedCaller();

    /// @notice Updates all group members atomically using a single proof
    /// @param proof The proof data (e.g., ECDSA signature)
    /// @param inputs The encoded inputs containing measurement values
    function updateGroup(bytes calldata proof, bytes calldata inputs) external;

    /// @notice Returns the latest computed index for a specific class
    /// @param classIndex The index of the class (0-based)
    /// @return index The latest index value for that class (WAD scale)
    function latestIndex(uint256 classIndex) external view returns (uint256 index);

    /// @notice Returns all member beacons
    /// @return memberBeacons Array of VerifiableBeacon member instances
    function members() external view returns (IVerifiableBeacon[] memory memberBeacons);

    /// @notice Returns the number of classes in this group
    /// @return count The number of classes
    function classCount() external view returns (uint256 count);

    /// @notice Returns the group verifier adapter
    /// @return adapter The group verifier adapter
    function groupVerifierAdapter() external view returns (IGroupVerifierAdapter adapter);

    /// @notice Returns the group index engine
    /// @return engine The group index engine
    function groupIndexEngine() external view returns (IGroupIndexEngine engine);
}
