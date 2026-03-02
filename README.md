# OpenClaw — Location Verification Plugin

**Astral Protocol × ERC-8004 · bringing "where" to trustless agents.**

OpenClaw extends ERC-8004 autonomous agents with Astral Protocol's spatial proof
infrastructure, enabling on-chain verification of physical presence for
deliveries, inspections, monitoring, and any location-sensitive task.

---

## Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    ERC-8004 Agent                        │
│                                                          │
│   ┌──────────┐  ┌─────────────┐  ┌──────────────────┐   │
│   │ Identity │  │ Task Engine │  │   Validators     │   │
│   └──────────┘  └──────┬──────┘  └────────┬─────────┘   │
│                        │                  │              │
│   ┌────────────────────┴──────────────────┴──────────┐   │
│   │             OpenClaw Location Plugin              │   │
│   │                                                   │   │
│   │  LocationAwareAgent (TypeScript SDK)              │   │
│   │  ├─ AstralClient.collectEvidence()                │   │
│   │  ├─ AstralClient.generateProof()                  │   │
│   │  └─ OpenClawPlugin.submitWithLocation()           │   │
│   └───────────────────────────────────────────────────┘   │
└────────────────────────────┬────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────┐
│                  On-Chain Contracts                      │
│                                                          │
│  OpenClawPlugin            LocationAwareValidator        │
│  ├─ verifyLocation()       └─ validate()                 │
│  ├─ verifyAstralSignature()    ├─ decodes proof          │
│  └─ submitWithLocation()       ├─ checks signature       │
│                                ├─ checks spatial bound   │
│                                └─ validates task result  │
└──────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────┐
│                  Astral Protocol                         │
│                                                          │
│  TEE-Attested Verification · Credibility Vectors        │
│  Geocomputation Engine · Signed Results                  │
└─────────────────────────────────────────────────────────┘
```

### Three-layer model

| Layer | Responsibility | Provider |
|-------|---------------|----------|
| **Agent Layer** | Identity, task execution, reputation | ERC-8004 |
| **Location Layer** | Spatial proofs, verification, geocomputation | Astral Protocol |
| **Consensus Layer** | On-chain validation and settlement | EVM chain |

---

## Repository Structure

```
openclaw-location-plugin/
├── contracts/
│   ├── interfaces/
│   │   ├── IOpenClawPlugin.sol        # Plugin interface
│   │   └── IERC8004Validator.sol      # ERC-8004 validator interface
│   ├── OpenClawPlugin.sol             # Core implementation
│   └── LocationAwareValidator.sol     # ERC-8004 validator integration
├── sdk/
│   ├── src/
│   │   ├── types.ts                   # LocationProof, SpatialConstraint, helpers
│   │   ├── astral.ts                  # AstralClient (real interface, mock impl)
│   │   ├── agent.ts                   # LocationAwareAgent class
│   │   └── index.ts                   # Barrel exports
│   ├── package.json
│   └── tsconfig.json
├── test/
│   ├── OpenClawPlugin.t.sol
│   └── LocationAwareValidator.t.sol
└── foundry.toml
```

---

## Quick Start

### Prerequisites

- [Foundry](https://book.getfoundry.sh/getting-started/installation) (`forge`, `cast`)
- Node.js ≥ 18

### Solidity

```bash
# Build contracts
forge build

# Run all tests (32 unit + fuzz tests)
forge test -vv
```

### TypeScript SDK

```bash
cd sdk
npm install

# Type-check without emitting
npx tsc --noEmit
```

---

## Solidity Contracts

### `OpenClawPlugin`

The core verification contract.

```solidity
// Deploy with the Astral trusted signer address
OpenClawPlugin plugin = new OpenClawPlugin(astralSignerAddress);

// Verify a proof satisfies a spatial constraint
bool valid = plugin.verifyLocation(proof, constraint);

// Verify the Astral ECDSA signature
bool authentic = plugin.verifyAstralSignature(proof);

// Submit a task result with attached location proof
plugin.submitWithLocation(taskId, resultBytes, proof);
```

**Distance model:** equirectangular approximation, accurate to < 0.1 % for
distances ≤ 100 km.  Coordinates are fixed-point micro-degrees (degrees × 10⁶).

**Signature scheme:** EIP-191 personal-sign over
`keccak256(abi.encode(lat, lng, accuracy, timestamp, credibility, keccak256(teeAttestation)))`.

### `LocationAwareValidator`

ERC-8004 validator that enforces spatial constraints.

```solidity
// Register a spatial constraint for a task
validator.registerConstraint(
    taskId,
    IOpenClawPlugin.SpatialConstraint({
        centerLat:      52_367_600,  // 52.3676°N
        centerLng:       4_904_100,  // 4.9041°E
        radiusMeters:   50,
        minCredibility: 80
    })
);

// validate() decodes proof from metadata, checks signature + constraint
bool result = validator.validate(taskId, agentAddress, resultBytes, metadataBytes);
```

---

## TypeScript SDK

### Agent integration

```typescript
import { LocationAwareAgent } from "@openclaw/location-plugin";

const agent = new LocationAwareAgent({
  address:         "0xYourAgent",
  privateKey:      "0x...",          // handle securely (env var / HSM)
  rpcUrl:          "https://rpc.example.com",
  openClawAddress: "0xDeployedPlugin",
});

// executeTask handles evidence collection → proof generation →
// constraint validation → task execution → on-chain submission
const result = await agent.executeTask(task);
```

### Manual proof flow

```typescript
import { AstralClient, toOnChainProof, toMicroDegrees } from "@openclaw/location-plugin";

const astral = new AstralClient({ agentId: "0xYourAgent" });

const evidence = await astral.collectEvidence({
  signals:  ["gnss", "wifi", "cell"],
  duration: 5000,
});

const proof = await astral.generateProof(evidence);
console.log(`Credibility: ${proof.credibility}/100`);

// Convert to on-chain struct for ABI encoding
const onChainProof = toOnChainProof(proof);
```

### Coordinate helpers

```typescript
import { toMicroDegrees, fromMicroDegrees } from "@openclaw/location-plugin";

toMicroDegrees(52.3676)   // → 52_367_600n  (bigint, on-chain representation)
fromMicroDegrees(52_367_600n)  // → 52.3676  (decimal degrees)
```

---

## Contract Addresses

> Contracts are not yet deployed to any production network.
> Deploy via `forge script` once Astral's signing infrastructure is live.

| Network | `OpenClawPlugin` | `LocationAwareValidator` |
|---------|-----------------|--------------------------|
| Ethereum Mainnet | — | — |
| Base | — | — |
| Sepolia (testnet) | — | — |

---

## Open Questions

See [openclaw-concept.md](./openclaw-concept.md#open-questions--discussion-points) for
a full list of open questions including proof freshness, on-chain storage costs,
ZK spatial proofs, and multi-chain support.

---

## License

MIT
