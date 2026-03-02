// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC8004Validator} from "./interfaces/IERC8004Validator.sol";
import {IOpenClawPlugin} from "./interfaces/IOpenClawPlugin.sol";

/// @title LocationAwareValidator
/// @notice ERC-8004 validator that enforces spatial constraints on task results.
///
/// Validation flow
/// ───────────────
/// 1. Decode `metadata` as a `LocationProof`.
/// 2. Retrieve the `SpatialConstraint` registered for `taskId`.
/// 3. Verify the Astral ECDSA signature is authentic.
/// 4. Verify the proof coordinates satisfy the spatial constraint.
/// 5. Run domain-specific task-result validation.
contract LocationAwareValidator is IERC8004Validator {

    // -------------------------------------------------------------------------
    // State
    // -------------------------------------------------------------------------

    /// @notice The OpenClaw plugin used for location verification.
    IOpenClawPlugin public immutable openClaw;

    /// @notice Owner — may register spatial constraints for tasks.
    address public owner;

    /// @notice Per-task spatial constraints.
    mapping(uint256 => IOpenClawPlugin.SpatialConstraint) private _constraints;

    /// @notice Track which tasks have an explicit constraint registered.
    mapping(uint256 => bool) private _constraintSet;

    // -------------------------------------------------------------------------
    // Events
    // -------------------------------------------------------------------------

    event ConstraintRegistered(uint256 indexed taskId, IOpenClawPlugin.SpatialConstraint constraint);
    event TaskValidated(uint256 indexed taskId, address indexed agent, bool valid);

    // -------------------------------------------------------------------------
    // Constructor
    // -------------------------------------------------------------------------

    constructor(address _openClaw) {
        require(_openClaw != address(0), "Validator: zero plugin");
        openClaw = IOpenClawPlugin(_openClaw);
        owner = msg.sender;
    }

    // -------------------------------------------------------------------------
    // Admin
    // -------------------------------------------------------------------------

    /// @notice Register a spatial constraint for a task.
    function registerConstraint(
        uint256 taskId,
        IOpenClawPlugin.SpatialConstraint calldata constraint
    ) external {
        require(msg.sender == owner, "Validator: not owner");
        _constraints[taskId] = constraint;
        _constraintSet[taskId] = true;
        emit ConstraintRegistered(taskId, constraint);
    }

    // -------------------------------------------------------------------------
    // IERC8004Validator
    // -------------------------------------------------------------------------

    /// @inheritdoc IERC8004Validator
    function validate(
        uint256 taskId,
        address agent,
        bytes calldata result,
        bytes calldata metadata
    ) external override returns (bool valid) {
        // Decode location proof from metadata
        IOpenClawPlugin.LocationProof memory proof = abi.decode(
            metadata,
            (IOpenClawPlugin.LocationProof)
        );

        // Verify Astral signature authenticity
        require(
            openClaw.verifyAstralSignature(proof),
            "Validator: invalid Astral signature"
        );

        // Apply spatial constraint only when one is registered for this task
        if (_constraintSet[taskId]) {
            IOpenClawPlugin.SpatialConstraint memory constraint = _constraints[taskId];
            require(
                openClaw.verifyLocation(proof, constraint),
                "Validator: location constraint not met"
            );
        }

        // Domain task-result validation
        valid = _validateTaskResult(taskId, agent, result);

        emit TaskValidated(taskId, agent, valid);
    }

    // -------------------------------------------------------------------------
    // Internal
    // -------------------------------------------------------------------------

    /// @dev Override in subcontracts to add domain-specific result validation.
    ///      Default implementation accepts any non-empty result.
    function _validateTaskResult(
        uint256, /*taskId*/
        address, /*agent*/
        bytes calldata result
    ) internal virtual returns (bool) {
        return result.length > 0;
    }

    /// @notice Read a registered constraint (view helper for tests / front-ends).
    function getConstraint(uint256 taskId)
        external
        view
        returns (IOpenClawPlugin.SpatialConstraint memory, bool exists)
    {
        return (_constraints[taskId], _constraintSet[taskId]);
    }
}
