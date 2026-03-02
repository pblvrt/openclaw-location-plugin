# OpenClaw: Location Verification for the Agent Economy

**Astral Protocol × ERC-8004 — bringing "where" to trustless agents.**

---

## The Problem

ERC-8004 gives autonomous agents identity, reputation, and on-chain validation. It answers *who* an agent is, *what* it can do, and *whether* it did it correctly.

It doesn't answer **where the agent is**.

That's a problem. A growing class of agent tasks — deliveries, inspections, environmental monitoring, physical-world services — require verifiable proof of location. Without it:

- A delivery agent can claim arrival without being there
- An inspection agent can submit data from the wrong site
- A monitoring agent can report conditions it never observed
- Any physical-world task becomes trust-me territory

ERC-8004 validators can check computational correctness, but they can't check physical presence. The standard has no location primitive, no spatial verification hook, no way to anchor agent actions to geography.

**The agent economy needs a location layer. That's Astral.**

---

## The Opportunity

Astral Protocol provides verifiable location infrastructure: TEE-attested proofs, multi-signal cross-correlation, geocomputation, and signed spatial results.

ERC-8004 provides the agent framework: identity, task delegation, validation, and reputation.

Together, they unlock an entire category of trustless physical-world agents — agents that can prove *where* they are, not just *what* they did.

OpenClaw is a reference concept for this integration: a location verification plugin that extends ERC-8004 agents with Astral's spatial proof infrastructure.

---

## How It Works

### Architecture Overview

```
┌─────────────────────────────────────────────────────────┐
│                    ERC-8004 Agent                        │
│                                                         │
│  ┌───────────┐  ┌──────────────┐  ┌──────────────────┐  │
│  │  Identity  │  │  Task Engine │  │   Validators     │  │
│  └───────────┘  └──────┬───────┘  └────────┬─────────┘  │
│                        │                   │             │
│  ┌─────────────────────┴───────────────────┴──────────┐  │
│  │            OpenClaw Location Plugin                 │  │
│  │                                                    │  │
│  │  ┌────────────┐ ┌─────────────┐ ┌───────────────┐  │  │
│  │  │  Location   │ │  Proof      │ │  Spatial      │  │  │
│  │  │  Assertion  │ │  Bundle     │ │  Constraint   │  │  │
│  │  └──────┬─────┘ └──────┬──────┘ └───────┬───────┘  │  │
│  └─────────┼──────────────┼────────────────┼──────────┘  │
│            │              │                │             │
└────────────┼──────────────┼────────────────┼─────────────┘
             │              │                │
             ▼              ▼                ▼
┌─────────────────────────────────────────────────────────┐
│                  Astral Protocol                        │
│                                                         │
│  ┌──────────────┐ ┌──────────────┐ ┌─────────────────┐  │
│  │ TEE-Attested │ │  Credibility │ │ Geocomputation  │  │
│  │ Verification │ │  Vectors     │ │ Engine          │  │
│  └──────────────┘ └──────────────┘ └─────────────────┘  │
│                                                         │
│  ┌──────────────┐ ┌──────────────┐ ┌─────────────────┐  │
│  │ Signed       │ │ Spatial      │ │ Cross-Signal    │  │
│  │ Results      │ │ Indexing     │ │ Correlation     │  │
│  └──────────────┘ └──────────────┘ └─────────────────┘  │
└─────────────────────────────────────────────────────────┘
```

### Data Flow

1. **Task assignment** — An ERC-8004 task includes a spatial constraint (e.g., "must be within 50m of 52.3676°N, 4.9041°E")
2. **Location assertion** — The agent's OpenClaw plugin collects location evidence and submits it to Astral
3. **Verification** — Astral processes evidence in a TEE, cross-correlates signals, and produces a signed location proof
4. **Proof anchoring** — The signed proof is bundled with the agent's task result and submitted on-chain
5. **Validation** — ERC-8004 validators check both the task result *and* the location proof as part of the validation flow

### The Three Layers

| Layer | Responsibility | Provider |
|-------|---------------|----------|
| **Agent Layer** | Identity, task execution, reputation | ERC-8004 |
| **Location Layer** | Spatial proofs, verification, geocomputation | Astral Protocol |
| **Consensus Layer** | On-chain validation and settlement | EVM chain |

---

## Astral's Role

Each of Astral's core capabilities maps to a specific ERC-8004 integration point:

### TEE-Attested Verification → Task Validation

Astral processes location evidence inside Trusted Execution Environments. The TEE attestation chain provides a hardware-rooted guarantee that location data wasn't tampered with. In ERC-8004 terms, this becomes an additional validation input — the location proof carries the same trust properties as the TEE that produced it.

### Credibility Vectors → Agent Reputation

Astral assigns credibility scores to location claims based on signal quality, consistency, and historical accuracy. These vectors feed directly into ERC-8004's reputation system: agents with consistently verifiable locations build spatial reputation over time. Agents that claim to be places they aren't see their credibility degrade.

### Geocomputation Engine → Spatial Constraints

Astral's geocomputation capabilities — geofencing, proximity checks, route verification, area coverage — map to ERC-8004 task constraints. A task can specify spatial requirements that are evaluated server-side by Astral, with results returned as signed attestations.

### Signed Results → On-Chain Proofs

Every Astral verification produces a cryptographically signed result. These signatures are verifiable on-chain, making them native inputs to ERC-8004 smart contract validation logic. No oracle problem — the proof is self-contained.

---

## Key Capabilities

### 1. Location-Bound Agent Actions

An agent's task result is cryptographically bound to a verified location. The proof isn't "agent says it was here" — it's "Astral verified the agent was here, in a TEE, using cross-correlated signals, and signed the result."

```
TaskResult {
    agent_id: 0xABCD...
    task_id: 42
    result: <task output>
    location_proof: {
        coordinates: { lat: 52.3676, lng: 4.9041 }
        accuracy: 12  // meters
        timestamp: 1709251200
        signals_used: ["gnss", "wifi_fingerprint", "cell_tower"]
        credibility: 0.94
        tee_attestation: 0x1234...
        astral_signature: 0x5678...
    }
}
```

### 2. Existing Agent Verification

Agents already deployed on ERC-8004 can add location verification without modifying their core logic. OpenClaw acts as a plugin — it wraps the existing task flow and appends location proofs to results.

### 3. Continuous Location Verification

For tasks that require presence over time (monitoring, guarding, patrolling), Astral can produce a continuous verification stream — a series of time-stamped, signed location proofs that together attest to an agent's trajectory or sustained presence.

```
ContinuousProof {
    agent_id: 0xABCD...
    task_id: 42
    proofs: [
        { timestamp: t0, coordinates: {...}, credibility: 0.94 },
        { timestamp: t1, coordinates: {...}, credibility: 0.91 },
        { timestamp: t2, coordinates: {...}, credibility: 0.95 },
        ...
    ]
    trajectory_hash: 0xABCD...    // Merkle root of all proofs
    astral_signature: 0x5678...
}
```

### 4. Spatial Queries

Agents and task issuers can query Astral's spatial index: "which verified agents are within 1km of this point?" or "has any agent verified presence in this zone in the last hour?" This enables task routing based on verified location.

---

## Server-Side Location Evidence

### What Signals?

Astral's verification doesn't rely on a single source. Location evidence is cross-correlated across multiple signals:

| Signal | What It Provides | Spoofing Difficulty |
|--------|-----------------|-------------------|
| GNSS (GPS/Galileo/GLONASS) | Coordinates, altitude | Medium — jammable, spoofable with SDR |
| WiFi fingerprint | Approximate position via AP BSSID/RSSI | Hard — requires physical AP presence |
| Cell tower triangulation | Coarse position via tower IDs/signal strength | Hard — requires infrastructure access |
| IP geolocation | Rough region/city | Easy — VPN/proxy defeats this |
| Bluetooth beacons | Micro-location (indoor) | Medium — beacons can be cloned |
| Peer attestation | Other verified agents confirm co-location | Scales with collusion cost |

### Cross-Correlation

No single signal is trustworthy alone. Astral's value is in **cross-correlation**: if GNSS says Amsterdam, WiFi fingerprint says Amsterdam, and cell towers say Amsterdam — that's a high-credibility location claim. If GNSS says Amsterdam but the IP is in Singapore, credibility drops.

The credibility vector reflects this:

```
CredibilityVector {
    overall: 0.94
    breakdown: {
        gnss: { present: true, consistent: true, weight: 0.35 },
        wifi: { present: true, consistent: true, weight: 0.30 },
        cell:  { present: true, consistent: true, weight: 0.25 },
        ip:    { present: true, consistent: true, weight: 0.10 }
    }
    flags: []  // e.g., ["gnss_wifi_mismatch", "ip_inconsistent"]
}
```

---

## Technical Reference

### OpenClaw Plugin Interface

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IOpenClawPlugin {

    struct LocationProof {
        int256 latitude;      // Fixed-point, 6 decimals (e.g., 52367600 = 52.3676°)
        int256 longitude;     // Fixed-point, 6 decimals
        uint256 accuracy;     // Meters
        uint256 timestamp;
        uint256 credibility;  // 0-100 (percentage)
        bytes teeAttestation;
        bytes astralSignature;
    }

    struct SpatialConstraint {
        int256 centerLat;
        int256 centerLng;
        uint256 radiusMeters;
        uint256 minCredibility;  // Minimum credibility score required (0-100)
    }

    /// @notice Verify that a location proof satisfies a spatial constraint
    /// @param proof The signed location proof from Astral
    /// @param constraint The spatial requirement for the task
    /// @return valid Whether the proof satisfies the constraint
    function verifyLocation(
        LocationProof calldata proof,
        SpatialConstraint calldata constraint
    ) external view returns (bool valid);

    /// @notice Verify the Astral signature on a location proof
    /// @param proof The location proof to verify
    /// @return authentic Whether the signature is valid
    function verifyAstralSignature(
        LocationProof calldata proof
    ) external view returns (bool authentic);

    /// @notice Submit a task result with an attached location proof
    /// @param taskId The ERC-8004 task ID
    /// @param result The task result data
    /// @param proof The Astral location proof
    function submitWithLocation(
        uint256 taskId,
        bytes calldata result,
        LocationProof calldata proof
    ) external;
}
```

### ERC-8004 Validator Integration

```solidity
contract LocationAwareValidator is IERC8004Validator {

    IOpenClawPlugin public openClaw;

    /// @notice Validates a task result, including location verification
    function validate(
        uint256 taskId,
        address agent,
        bytes calldata result,
        bytes calldata metadata
    ) external override returns (bool) {
        // Decode the location proof from metadata
        IOpenClawPlugin.LocationProof memory proof = abi.decode(
            metadata,
            (IOpenClawPlugin.LocationProof)
        );

        // Get the spatial constraint for this task
        IOpenClawPlugin.SpatialConstraint memory constraint = getConstraint(taskId);

        // Verify the Astral signature is authentic
        require(
            openClaw.verifyAstralSignature(proof),
            "Invalid Astral signature"
        );

        // Verify the location satisfies the task's spatial constraint
        require(
            openClaw.verifyLocation(proof, constraint),
            "Location does not satisfy constraint"
        );

        // Proceed with standard task validation...
        return validateTaskResult(taskId, agent, result);
    }
}
```

### Agent-Side Integration (TypeScript)

```typescript
import { AstralClient } from "@astral-protocol/sdk";
import { ERC8004Agent } from "@erc8004/agent-sdk";

class LocationAwareAgent extends ERC8004Agent {
  private astral: AstralClient;

  constructor(config: AgentConfig) {
    super(config);
    this.astral = new AstralClient({
      endpoint: "https://api.astral.global",
      agentId: this.id,
    });
  }

  async executeTask(task: Task): Promise<TaskResult> {
    // Collect location evidence
    const evidence = await this.astral.collectEvidence({
      signals: ["gnss", "wifi", "cell"],
      duration: 5000,  // ms — collect for 5 seconds
    });

    // Submit to Astral for TEE-verified proof generation
    const locationProof = await this.astral.generateProof(evidence);

    // Check if proof meets task's spatial requirements
    if (locationProof.credibility < task.spatialConstraint.minCredibility) {
      throw new Error(
        `Credibility ${locationProof.credibility} below required ${task.spatialConstraint.minCredibility}`
      );
    }

    // Execute the actual task
    const result = await this.performTask(task);

    // Submit result with location proof attached
    return this.submitResult(task.id, result, locationProof);
  }
}
```

---

## Use Cases

### 1. Trustless Last-Mile Delivery

A delivery agent is tasked with transporting a package to a specific address. The task's spatial constraint defines a 30m radius around the delivery point. The agent must produce an Astral-verified location proof within that radius to complete the task and receive payment.

**Without Astral:** The agent self-reports delivery. Disputes require manual review.
**With Astral:** Delivery is cryptographically proven. Payment releases automatically on-chain.

### 2. Environmental Monitoring

A network of agents monitors air quality across a city. Each reading must be bound to a verified location — you need to know *where* PM2.5 is 45μg/m³, not just *that* it is. Continuous verification ensures agents maintain position at their assigned monitoring stations.

**Without Astral:** Readings are spatially unverifiable. A single agent could fake data for multiple stations.
**With Astral:** Each reading is location-bound. Coverage gaps are detectable. Data is trustworthy.

### 3. Physical Infrastructure Inspection

An insurance protocol dispatches agents to inspect properties after a natural disaster. Each agent must prove presence at the specific property, collect visual and sensor data, and submit a report. The spatial constraint is tight — within 10m of the property coordinates.

**Without Astral:** Agents could submit reports without visiting the site.
**With Astral:** Physical presence is verified. Reports are anchored to real-world locations.

### 4. Geofenced DeFi

A lending protocol offers different rates based on jurisdiction. Agent-operated vaults must prove they're operating from compliant jurisdictions. Continuous verification ensures ongoing compliance, not just point-in-time attestation.

**Without Astral:** Jurisdiction is self-declared or IP-based (easily spoofed).
**With Astral:** Jurisdiction is verified through cross-correlated signals in a TEE. Credibility is quantified.

### 5. Spatial Task Routing

A task issuer needs an agent within 500m of a target location. Instead of broadcasting to all agents, they query Astral's spatial index for verified-present agents in the zone and route the task directly.

**Without Astral:** Broadcast to all, hope the closest one responds.
**With Astral:** Query verified locations, route deterministically.

---

## Trust Model

### What's Verified

| Claim | Verification Method | Trust Root |
|-------|-------------------|------------|
| Agent was at location X at time T | TEE-processed cross-correlated signals | Hardware attestation (TEE) + Astral signature |
| Location proof is authentic | Cryptographic signature verification | Astral's signing key |
| Agent meets spatial constraint | On-chain geofence check | Smart contract logic |
| Credibility score is accurate | Multi-signal cross-correlation in TEE | Signal diversity + TEE integrity |

### What's Assumed

| Assumption | Risk | Mitigation |
|-----------|------|------------|
| TEE is not compromised | Side-channel attacks on TEE hardware | Use latest TEE implementations; defense in depth with multi-signal correlation |
| Astral's signing key is secure | Key compromise would allow forged proofs | Key rotation, HSM storage, threshold signatures |
| Signal infrastructure is honest | Rogue cell towers, spoofed WiFi APs | Cross-correlation across independent signals; anomaly detection |
| Agent hardware reports real sensor data | Modified firmware could fabricate signals | TEE attestation of sensor pipeline; remote attestation |
| Timestamps are accurate | Clock manipulation | Cross-reference with on-chain block timestamps; NTP validation within TEE |

### Credibility Is a Spectrum

Astral doesn't output binary "verified / not verified." It produces a **credibility score** reflecting signal quality, consistency, and confidence. Task issuers set their own minimum credibility thresholds based on risk tolerance. A casual check-in might accept 0.6; a high-value delivery might require 0.95.

---

## Open Questions / Discussion Points

1. **Minimum viable signal set** — What's the minimum combination of signals required for a credible proof? Can GNSS + one corroborating signal suffice, or do we always need 3+?

2. **On-chain proof size** — Full location proofs with TEE attestations can be large. What's the calldata/storage cost? Should proofs be stored on-chain in full or should only the hash go on-chain with full proofs on IPFS/Arweave?

3. **Proof freshness** — How recent must a location proof be to satisfy a spatial constraint? Should ERC-8004 tasks include a `maxProofAge` parameter?

4. **Privacy** — Location data is sensitive. Can Astral produce zero-knowledge spatial proofs? (e.g., "agent is within the geofence" without revealing exact coordinates)

5. **Dispute resolution** — When a location proof's credibility is borderline (e.g., 0.71 against a 0.70 threshold), how should disputes be handled? Should there be a challenge period?

6. **Multi-chain** — ERC-8004 may deploy across multiple EVM chains. How does Astral's verification infrastructure handle multi-chain proof submission?

7. **Agent collusion** — Peer attestation is one signal, but colluding agents could co-attest false locations. How does the credibility model handle Sybil-like collusion in the spatial domain?

8. **Indoor vs. outdoor** — GNSS degrades indoors. For indoor tasks (warehouse inspection, building monitoring), the signal mix shifts toward WiFi/BLE. How does this affect credibility scoring?

9. **Astral node economics** — Who runs Astral verification infrastructure? What's the incentive model? Does it align with ERC-8004's validator economics?

10. **Standard extension** — Should location verification be proposed as a formal ERC-8004 extension (EIP), or remain a plugin-level integration?
