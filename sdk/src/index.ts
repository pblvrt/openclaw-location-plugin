/**
 * @openclaw/location-plugin SDK
 *
 * Agent-side TypeScript SDK for the OpenClaw location verification plugin.
 * Bridges ERC-8004 agents with Astral Protocol's spatial proof infrastructure.
 *
 * @example
 * ```typescript
 * import { LocationAwareAgent, AstralClient, toOnChainProof } from "@openclaw/location-plugin";
 *
 * const agent = new LocationAwareAgent({
 *   address:         "0xYourAgent",
 *   privateKey:      "0x...",
 *   rpcUrl:          "https://mainnet.example.com",
 *   openClawAddress: "0xDeployedPlugin",
 * });
 *
 * const result = await agent.executeTask(task);
 * ```
 */

// Core classes
export { LocationAwareAgent, LocationError } from "./agent.js";
export { AstralClient } from "./astral.js";
export type { AstralClientConfig, CredibilityBreakdown, SignalCredibility } from "./astral.js";

// Types
export type {
  // On-chain structs
  LocationProof,
  SpatialConstraint,
  // Agent / evidence
  LocationEvidence,
  AstralLocationProof,
  GNSSReading,
  WiFiReading,
  CellReading,
  CollectEvidenceOptions,
  SignalType,
  // ERC-8004 stubs
  Task,
  TaskResult,
  AgentConfig,
} from "./types.js";

// Helpers
export { toMicroDegrees, fromMicroDegrees, toOnChainProof } from "./types.js";
