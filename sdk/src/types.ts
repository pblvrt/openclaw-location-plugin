/**
 * TypeScript mirror of the Solidity structs defined in IOpenClawPlugin.sol.
 *
 * Coordinate encoding
 * ───────────────────
 * All latitude/longitude values are stored as micro-degrees (integer degrees × 1_000_000).
 * Example: 52.3676°N  →  52_367_600n  (bigint)
 *
 * Credibility
 * ───────────
 * Credibility is an integer 0–100 (percentage), matching the Solidity uint256.
 */

// ---------------------------------------------------------------------------
// On-chain proof types (matching Solidity ABI exactly)
// ---------------------------------------------------------------------------

/** Signed location proof produced by the Astral Protocol (on-chain representation). */
export interface LocationProof {
  /** Latitude in micro-degrees (degrees × 1_000_000). Range: -90_000_000 to 90_000_000. */
  latitude: bigint;
  /** Longitude in micro-degrees (degrees × 1_000_000). Range: -180_000_000 to 180_000_000. */
  longitude: bigint;
  /** Estimated accuracy radius in metres. */
  accuracy: bigint;
  /** Unix timestamp (seconds) at which the proof was generated. */
  timestamp: bigint;
  /** Credibility score assigned by Astral (0–100). */
  credibility: bigint;
  /** Raw TEE attestation bytes from the Astral enclave. */
  teeAttestation: `0x${string}`;
  /** ECDSA signature over the proof payload produced by the trusted Astral signer. */
  astralSignature: `0x${string}`;
}

/** Spatial constraint attached to an ERC-8004 task. */
export interface SpatialConstraint {
  /** Centre latitude in micro-degrees. */
  centerLat: bigint;
  /** Centre longitude in micro-degrees. */
  centerLng: bigint;
  /** Maximum allowable distance from the centre (metres). */
  radiusMeters: bigint;
  /** Minimum Astral credibility score accepted (0–100). */
  minCredibility: bigint;
}

// ---------------------------------------------------------------------------
// Agent / evidence types (agent-side representation, uses decimal degrees)
// ---------------------------------------------------------------------------

/** Raw evidence signals collected from the device. */
export interface LocationEvidence {
  /** Array of signal names used for collection (e.g. "gnss", "wifi", "cell"). */
  signals: SignalType[];
  /** Duration (milliseconds) the evidence was collected over. */
  duration: number;
  /** GNSS fix, if available. */
  gnss?: GNSSReading;
  /** WiFi access-point readings, if available. */
  wifi?: WiFiReading[];
  /** Cell tower readings, if available. */
  cell?: CellReading[];
}

export type SignalType = "gnss" | "wifi" | "cell" | "ip" | "ble" | "peer";

export interface GNSSReading {
  /** Decimal degrees. */
  lat: number;
  lng: number;
  /** Altitude in metres. */
  altitude?: number;
  /** Estimated accuracy in metres. */
  accuracy: number;
  /** Unix timestamp in milliseconds. */
  timestamp: number;
}

export interface WiFiReading {
  /** BSSID of the access point. */
  bssid: string;
  /** Received signal strength indicator (dBm). */
  rssi: number;
  ssid?: string;
}

export interface CellReading {
  mcc: number;
  mnc: number;
  lac: number;
  cellId: number;
  /** Signal strength (dBm). */
  strength: number;
}

// ---------------------------------------------------------------------------
// Astral API types
// ---------------------------------------------------------------------------

/** Options for evidence collection. */
export interface CollectEvidenceOptions {
  signals: SignalType[];
  /** How long to collect for, in milliseconds. */
  duration: number;
}

/** Astral-verified location proof (decimal-degree representation for agent logic). */
export interface AstralLocationProof {
  lat: number;
  lng: number;
  accuracy: number;
  timestamp: number;
  /** Credibility score 0–100. */
  credibility: number;
  signalsUsed: SignalType[];
  teeAttestation: `0x${string}`;
  astralSignature: `0x${string}`;
}

// ---------------------------------------------------------------------------
// ERC-8004 task types (minimal stubs for agent integration)
// ---------------------------------------------------------------------------

export interface Task {
  id: bigint;
  /** Human-readable description of what must be done. */
  description: string;
  /** Optional spatial requirement attached to the task. */
  spatialConstraint?: SpatialConstraint;
  /** Any additional metadata. */
  metadata?: Record<string, unknown>;
}

export interface TaskResult {
  taskId: bigint;
  agentId: `0x${string}`;
  /** ABI-encoded task output. */
  result: `0x${string}`;
  locationProof: AstralLocationProof;
}

// ---------------------------------------------------------------------------
// Configuration
// ---------------------------------------------------------------------------

export interface AgentConfig {
  /** Agent's on-chain address. */
  address: `0x${string}`;
  /** Private key for signing (hex, without 0x prefix — handle securely!). */
  privateKey: `0x${string}`;
  /** RPC URL for the target EVM chain. */
  rpcUrl: string;
  /** Deployed OpenClawPlugin contract address. */
  openClawAddress: `0x${string}`;
  /** Astral API endpoint. */
  astralEndpoint?: string;
}

// ---------------------------------------------------------------------------
// Helpers: coordinate conversion
// ---------------------------------------------------------------------------

/** Convert decimal degrees to micro-degrees (bigint). */
export function toMicroDegrees(deg: number): bigint {
  return BigInt(Math.round(deg * 1_000_000));
}

/** Convert micro-degrees (bigint) to decimal degrees. */
export function fromMicroDegrees(microdeg: bigint): number {
  return Number(microdeg) / 1_000_000;
}

/** Convert an AstralLocationProof to the on-chain LocationProof struct. */
export function toOnChainProof(astral: AstralLocationProof): LocationProof {
  return {
    latitude:       toMicroDegrees(astral.lat),
    longitude:      toMicroDegrees(astral.lng),
    accuracy:       BigInt(Math.round(astral.accuracy)),
    timestamp:      BigInt(Math.floor(astral.timestamp / 1000)), // ms → s
    credibility:    BigInt(astral.credibility),
    teeAttestation: astral.teeAttestation,
    astralSignature: astral.astralSignature,
  };
}
