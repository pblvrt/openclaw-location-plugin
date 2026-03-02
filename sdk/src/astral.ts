/**
 * AstralClient — agent-side interface to the Astral Protocol API.
 *
 * This module provides the real interface (types, method signatures) that
 * agents use to collect location evidence and obtain TEE-verified, signed
 * location proofs.  The implementation here is a mock that simulates the
 * full Astral Protocol response so the SDK can be developed and tested
 * independently of the live Astral infrastructure.
 *
 * Replace `_fetchFromAstral` with actual HTTP calls to
 * https://api.astral.global once the service is available.
 */

import type {
  AstralLocationProof,
  CollectEvidenceOptions,
  LocationEvidence,
  SignalType,
} from "./types.js";

// ---------------------------------------------------------------------------
// Configuration
// ---------------------------------------------------------------------------

export interface AstralClientConfig {
  /** Astral API endpoint.  Defaults to https://api.astral.global. */
  endpoint?: string;
  /** ERC-8004 agent identifier (on-chain address). */
  agentId: `0x${string}`;
  /** API key for authenticated Astral access (optional in development). */
  apiKey?: string;
  /** Request timeout in milliseconds (default: 30 000). */
  timeoutMs?: number;
}

// ---------------------------------------------------------------------------
// CredibilityBreakdown (matches Astral's credibility vector)
// ---------------------------------------------------------------------------

export interface SignalCredibility {
  present: boolean;
  consistent: boolean;
  /** Fractional weight this signal contributes (0–1). */
  weight: number;
}

export interface CredibilityBreakdown {
  overall: number;
  gnss?: SignalCredibility;
  wifi?: SignalCredibility;
  cell?: SignalCredibility;
  ip?: SignalCredibility;
  ble?: SignalCredibility;
  /** Anomaly flags detected during cross-correlation. */
  flags: string[];
}

// ---------------------------------------------------------------------------
// AstralClient
// ---------------------------------------------------------------------------

export class AstralClient {
  private readonly endpoint: string;
  readonly agentId: `0x${string}`;
  private readonly apiKey: string | undefined;
  private readonly timeoutMs: number;

  constructor(config: AstralClientConfig) {
    this.endpoint  = config.endpoint ?? "https://api.astral.global";
    this.agentId   = config.agentId;
    this.apiKey    = config.apiKey;
    this.timeoutMs = config.timeoutMs ?? 30_000;
  }

  // -------------------------------------------------------------------------
  // Public API
  // -------------------------------------------------------------------------

  /**
   * Collect location evidence from the specified signals.
   *
   * In production this would read from device sensors / OS location APIs.
   * The mock returns plausible synthetic readings.
   *
   * @param options  Which signals to sample and for how long.
   * @returns        Collected evidence bundle ready for proof generation.
   */
  async collectEvidence(options: CollectEvidenceOptions): Promise<LocationEvidence> {
    // Mock: simulate collection latency
    await _sleep(Math.min(options.duration, 200));
    return _mockEvidence(options.signals, options.duration);
  }

  /**
   * Submit evidence to Astral for TEE-verified proof generation.
   *
   * In production, this calls the Astral verification API:
   *   POST /v1/proofs
   *   Body: { agentId, evidence, ... }
   *   Response: { proof: AstralLocationProof }
   *
   * The TEE processes the evidence, cross-correlates signals, computes a
   * credibility score, and returns a signed result.
   *
   * @param evidence  Evidence bundle from collectEvidence().
   * @returns         TEE-verified, Astral-signed location proof.
   */
  async generateProof(evidence: LocationEvidence): Promise<AstralLocationProof> {
    // In production: return await this._fetchFromAstral("/v1/proofs", evidence);
    await _sleep(50); // simulate API round-trip
    return _mockProof(evidence, this.agentId);
  }

  /**
   * Query Astral's spatial index for verified agents within a radius.
   *
   * @param lat          Centre latitude (decimal degrees).
   * @param lng          Centre longitude (decimal degrees).
   * @param radiusMeters Search radius in metres.
   * @returns            Array of agent addresses with recent verified proofs.
   */
  async queryNearbyAgents(
    _lat: number,
    _lng: number,
    _radiusMeters: number,
  ): Promise<`0x${string}`[]> {
    // In production: GET /v1/spatial/agents?lat=...&lng=...&radius=...
    await _sleep(50);
    return []; // mock: no known agents
  }

  // -------------------------------------------------------------------------
  // Private (production implementation stub)
  // -------------------------------------------------------------------------

  /**
   * Make an authenticated request to the Astral API.
   * Swap the mock `collectEvidence`/`generateProof` bodies for calls to this
   * method once the live Astral service is available.
   */
  protected async _fetchFromAstral<T>(path: string, body: unknown): Promise<T> {
    const url = `${this.endpoint}${path}`;
    const headers: Record<string, string> = {
      "Content-Type": "application/json",
    };
    if (this.apiKey) headers["X-Astral-Api-Key"] = this.apiKey;

    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), this.timeoutMs);

    try {
      const res = await fetch(url, {
        method:  "POST",
        headers,
        body:    JSON.stringify(body),
        signal:  controller.signal,
      });
      if (!res.ok) {
        throw new Error(`Astral API error ${res.status}: ${await res.text()}`);
      }
      return (await res.json()) as T;
    } finally {
      clearTimeout(timer);
    }
  }
}

// ---------------------------------------------------------------------------
// Mock helpers (replace with real implementations)
// ---------------------------------------------------------------------------

function _mockEvidence(signals: SignalType[], duration: number): LocationEvidence {
  const evidence: LocationEvidence = { signals, duration };

  if (signals.includes("gnss")) {
    evidence.gnss = {
      lat:       52.3676,
      lng:        4.9041,
      accuracy:  12,
      timestamp: Date.now(),
    };
  }

  if (signals.includes("wifi")) {
    evidence.wifi = [
      { bssid: "aa:bb:cc:dd:ee:ff", rssi: -55, ssid: "OfficeWifi" },
      { bssid: "11:22:33:44:55:66", rssi: -71 },
    ];
  }

  if (signals.includes("cell")) {
    evidence.cell = [
      { mcc: 204, mnc: 4, lac: 1234, cellId: 567890, strength: -85 },
    ];
  }

  return evidence;
}

function _mockProof(evidence: LocationEvidence, _agentId: string): AstralLocationProof {
  // Derive coordinates from GNSS if available, else use zeros.
  const lat = evidence.gnss?.lat ?? 0;
  const lng = evidence.gnss?.lng ?? 0;
  const accuracy = evidence.gnss?.accuracy ?? 100;

  // Simple credibility model for mock: 30 points per signal, capped at 100.
  const credibility = Math.min(evidence.signals.length * 30, 100);

  // Deterministic mock TEE attestation and signature (not cryptographically valid).
  const teeAttestation = `0x${"ab".repeat(32)}` as `0x${string}`;
  const astralSignature = `0x${"cd".repeat(65)}` as `0x${string}`;

  return {
    lat,
    lng,
    accuracy,
    timestamp: Date.now(),
    credibility,
    signalsUsed: evidence.signals,
    teeAttestation,
    astralSignature,
  };
}

function _sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}
