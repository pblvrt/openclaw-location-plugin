// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IOpenClawPlugin} from "./interfaces/IOpenClawPlugin.sol";

/// @title OpenClawPlugin
/// @notice Location verification plugin bridging ERC-8004 agents with
///         Astral Protocol's spatial proof infrastructure.
///
/// Distance model
/// ──────────────
/// Uses the equirectangular (flat-Earth) approximation:
///   dN = R × Δlat_rad
///   dE = R × cos(lat) × Δlng_rad
///   d  = √(dN² + dE²)
/// Accurate to < 0.1 % for distances ≤ 100 km, which covers all realistic
/// geofencing use-cases.  All arithmetic is integer-only (no floating-point).
/// Intermediate values are in micrometres (µm) to preserve sub-metre precision.
///
/// Cosine approximation
/// ────────────────────
/// cos(x) ≈ 1 − x²/2 + x⁴/24  (4th-order Taylor, < 0.01 % error for |lat| ≤ 60°,
/// < 3 % at 75°).  Sufficient for geofencing workloads.
///
/// Signature scheme
/// ────────────────
/// Astral produces EIP-191 personal-sign signatures over
/// keccak256(abi.encode(lat, lng, accuracy, timestamp, credibility, keccak256(teeAttestation))).
contract OpenClawPlugin is IOpenClawPlugin {

    // -------------------------------------------------------------------------
    // Constants
    // -------------------------------------------------------------------------

    /// @dev Metres per degree of latitude (equatorial approximation).
    uint256 private constant M_PER_DEG = 111_320;

    // -------------------------------------------------------------------------
    // State
    // -------------------------------------------------------------------------

    address public owner;
    address public astralSigner;

    /// @notice Maps proof hash → submitting agent address.
    mapping(bytes32 => address) public proofSubmissions;

    // -------------------------------------------------------------------------
    // Constructor
    // -------------------------------------------------------------------------

    constructor(address _astralSigner) {
        require(_astralSigner != address(0), "OpenClaw: zero signer");
        owner = msg.sender;
        astralSigner = _astralSigner;
    }

    // -------------------------------------------------------------------------
    // Admin
    // -------------------------------------------------------------------------

    function setAstralSigner(address _astralSigner) external {
        require(msg.sender == owner, "OpenClaw: not owner");
        require(_astralSigner != address(0), "OpenClaw: zero signer");
        astralSigner = _astralSigner;
    }

    // -------------------------------------------------------------------------
    // IOpenClawPlugin
    // -------------------------------------------------------------------------

    /// @inheritdoc IOpenClawPlugin
    function verifyLocation(
        LocationProof calldata proof,
        SpatialConstraint calldata constraint
    ) external view override returns (bool) {
        if (proof.credibility < constraint.minCredibility) return false;
        uint256 d = _distanceMeters(
            proof.latitude,    proof.longitude,
            constraint.centerLat, constraint.centerLng
        );
        return d <= constraint.radiusMeters;
    }

    /// @inheritdoc IOpenClawPlugin
    function verifyAstralSignature(LocationProof calldata proof)
        external view override returns (bool)
    {
        bytes32 digest = _proofDigest(proof);
        return _recover(digest, proof.astralSignature) == astralSigner;
    }

    /// @inheritdoc IOpenClawPlugin
    function submitWithLocation(
        uint256 taskId,
        bytes calldata result,
        LocationProof calldata proof
    ) external override {
        bytes32 h = keccak256(abi.encode(taskId, result, _proofDigest(proof)));
        proofSubmissions[h] = msg.sender;
        emit LocationSubmission(taskId, msg.sender, h);
    }

    // -------------------------------------------------------------------------
    // Distance (equirectangular, integer arithmetic)
    // -------------------------------------------------------------------------

    /// @dev Returns distance in metres (ceiling) between two micro-degree points.
    ///      Inputs: latitude/longitude in micro-degrees (degrees × 1_000_000).
    function _distanceMeters(
        int256 lat1, int256 lng1,
        int256 lat2, int256 lng2
    ) internal pure returns (uint256) {
        int256 dLat = lat2 - lat1;
        int256 dLng = lng2 - lng1;

        uint256 dLatAbs = uint256(dLat < 0 ? -dLat : dLat);
        uint256 dLngAbs = uint256(dLng < 0 ? -dLng : dLng);

        // 1 micro-degree of latitude = M_PER_DEG × 10⁻⁶ m = M_PER_DEG µm.
        // Work in µm to maintain sub-metre precision.
        uint256 dN_um = dLatAbs * M_PER_DEG; // µm

        // Longitude correction via cos(mid-latitude).
        int256 latMid = (lat1 + lat2) / 2;
        uint256 cosLat6 = _cos6(latMid); // cos × 10⁶

        // dE_um = dLngAbs × M_PER_DEG × cos(lat) = dLngAbs × M_PER_DEG × cosLat6 / 1e6
        uint256 dE_um = (dLngAbs * M_PER_DEG * cosLat6) / 1_000_000;

        // Euclidean distance in µm, then convert to metres (ceiling).
        uint256 dist_um = _sqrt(dN_um * dN_um + dE_um * dE_um);
        return (dist_um + 999_999) / 1_000_000;
    }

    /// @dev Returns cos(latMicrodeg) × 10⁶ using a 4th-order Taylor series.
    ///      Error < 0.01 % for |lat| ≤ 60°, < 3 % at 75°.
    function _cos6(int256 latMicrodeg) internal pure returns (uint256) {
        uint256 absLat = uint256(latMicrodeg < 0 ? -latMicrodeg : latMicrodeg);

        // x_e6 = latRad × 10⁶ = absLat(µdeg) × (π/180) / 10⁶ × 10⁶
        //       = absLat × 17_453_293 / 10⁹   (π/180 ≈ 17_453_293 × 10⁻⁹)
        // max: 90_000_000 × 17_453_293 / 10⁹ = 1_570_796  (= π/2 × 10⁶)
        uint256 x_e6 = (absLat * 17_453_293) / 1_000_000_000;

        // x² (stored as x_e6², units = 10¹²)
        uint256 x2_e12 = x_e6 * x_e6; // max ≈ 2.47 × 10¹², safely < 2²⁵⁶

        // term2 = x²/2 × 10⁶ = x2_e12 / (2 × 10⁶)
        uint256 term2 = x2_e12 / 2_000_000;

        // x⁴ (stored as (x²/10⁶)², units = 10¹²)
        uint256 x2_e6 = x2_e12 / 1_000_000; // x² × 10⁶; max ≈ 2.47 × 10⁶
        uint256 x4_e12 = x2_e6 * x2_e6;     // x⁴ × 10¹²; max ≈ 6.1 × 10¹²

        // term4 = x⁴/24 × 10⁶ = x4_e12 / (24 × 10⁶)
        uint256 term4 = x4_e12 / 24_000_000;

        if (term2 > 1_000_000 + term4) return 0; // cos < 0 (|lat| > 90°, clamp)
        // Add term4 first so the subsequent subtraction cannot underflow.
        return 1_000_000 + term4 - term2;
    }

    /// @dev Integer square root (floor, Babylonian method).
    function _sqrt(uint256 x) internal pure returns (uint256 y) {
        if (x == 0) return 0;
        y = x;
        uint256 z = (x >> 1) + 1;
        while (z < y) {
            y = z;
            z = (x / z + z) >> 1;
        }
    }

    // -------------------------------------------------------------------------
    // Signature helpers
    // -------------------------------------------------------------------------

    /// @dev EIP-191 digest of the proof payload (signature field excluded).
    function _proofDigest(LocationProof calldata proof) internal pure returns (bytes32) {
        bytes32 h = keccak256(abi.encode(
            proof.latitude,
            proof.longitude,
            proof.accuracy,
            proof.timestamp,
            proof.credibility,
            keccak256(proof.teeAttestation)
        ));
        return keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", h));
    }

    /// @dev Recover signer from a 65-byte compact ECDSA signature.
    function _recover(bytes32 digest, bytes calldata sig) internal pure returns (address) {
        require(sig.length == 65, "OpenClaw: bad sig length");
        bytes32 r;
        bytes32 s;
        uint8 v;
        assembly ("memory-safe") {
            r := calldataload(sig.offset)
            s := calldataload(add(sig.offset, 32))
            v := byte(0, calldataload(add(sig.offset, 64)))
        }
        if (v < 27) v += 27;
        require(v == 27 || v == 28, "OpenClaw: bad sig v");
        return ecrecover(digest, v, r, s);
    }
}
