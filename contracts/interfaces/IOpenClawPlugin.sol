// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title IOpenClawPlugin
/// @notice Interface for the OpenClaw location verification plugin.
/// @dev Coordinates are stored as fixed-point integers with 6 decimal places.
///      Example: 52.3676° N  →  52_367_600  (multiply degrees × 1_000_000)
interface IOpenClawPlugin {

    // -------------------------------------------------------------------------
    // Structs
    // -------------------------------------------------------------------------

    /// @notice A signed location proof produced by the Astral Protocol.
    struct LocationProof {
        /// @dev Latitude in micro-degrees (× 1_000_000). Range: −90_000_000 to 90_000_000.
        int256 latitude;
        /// @dev Longitude in micro-degrees (× 1_000_000). Range: −180_000_000 to 180_000_000.
        int256 longitude;
        /// @dev Estimated accuracy radius in metres.
        uint256 accuracy;
        /// @dev Unix timestamp at which the proof was generated.
        uint256 timestamp;
        /// @dev Credibility score assigned by Astral (0–100, inclusive).
        uint256 credibility;
        /// @dev Raw TEE attestation bytes from the Astral TEE enclave.
        bytes teeAttestation;
        /// @dev ECDSA signature over the proof payload, produced by the Astral signer.
        bytes astralSignature;
    }

    /// @notice A spatial constraint attached to an ERC-8004 task.
    struct SpatialConstraint {
        /// @dev Centre latitude in micro-degrees.
        int256 centerLat;
        /// @dev Centre longitude in micro-degrees.
        int256 centerLng;
        /// @dev Maximum distance from the centre (metres) the proof location may be.
        uint256 radiusMeters;
        /// @dev Minimum Astral credibility score accepted (0–100).
        uint256 minCredibility;
    }

    // -------------------------------------------------------------------------
    // Events
    // -------------------------------------------------------------------------

    /// @notice Emitted when a task result is submitted with an attached location proof.
    event LocationSubmission(
        uint256 indexed taskId,
        address indexed agent,
        bytes32 proofHash
    );

    // -------------------------------------------------------------------------
    // Core functions
    // -------------------------------------------------------------------------

    /// @notice Verify that a location proof satisfies a spatial constraint.
    /// @param proof       The signed location proof from Astral.
    /// @param constraint  The spatial requirement defined for the task.
    /// @return valid  True when the proof coordinates fall within the constraint
    ///                radius **and** the credibility meets the minimum threshold.
    function verifyLocation(
        LocationProof calldata proof,
        SpatialConstraint calldata constraint
    ) external view returns (bool valid);

    /// @notice Verify the Astral ECDSA signature on a location proof.
    /// @param proof  The location proof whose signature should be checked.
    /// @return authentic  True when the signature was produced by the trusted Astral signer.
    function verifyAstralSignature(
        LocationProof calldata proof
    ) external view returns (bool authentic);

    /// @notice Submit a task result with an attached, verified location proof.
    /// @param taskId  The ERC-8004 task identifier.
    /// @param result  ABI-encoded task result payload.
    /// @param proof   The Astral location proof to anchor to the result.
    function submitWithLocation(
        uint256 taskId,
        bytes calldata result,
        LocationProof calldata proof
    ) external;
}
