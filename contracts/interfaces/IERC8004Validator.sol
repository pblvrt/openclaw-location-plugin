// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title IERC8004Validator
/// @notice Minimal interface for an ERC-8004 validator.
/// @dev Real ERC-8004 validators implement this hook so the protocol can
///      dispatch task results to pluggable validation logic.
interface IERC8004Validator {
    /// @notice Validate a completed task result.
    /// @param taskId  The ERC-8004 task identifier.
    /// @param agent   Address of the agent that executed the task.
    /// @param result  ABI-encoded task result payload.
    /// @param metadata ABI-encoded supplementary data (e.g. location proof).
    /// @return valid  True if the result passes all validation checks.
    function validate(
        uint256 taskId,
        address agent,
        bytes calldata result,
        bytes calldata metadata
    ) external returns (bool valid);
}
