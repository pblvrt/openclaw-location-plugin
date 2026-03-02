/**
 * LocationAwareAgent — ERC-8004 agent with Astral location verification.
 *
 * This class mirrors the TypeScript example from the concept doc and provides
 * a complete, typed implementation.  It depends on:
 *  - AstralClient  for location evidence collection and proof generation
 *  - viem          for ABI encoding and on-chain interaction
 *
 * Usage
 * ─────
 *   const agent = new LocationAwareAgent({
 *     address: "0xYourAgent",
 *     privateKey: "0x...",
 *     rpcUrl: "https://mainnet.example.com",
 *     openClawAddress: "0xDeployedPlugin",
 *   });
 *
 *   const result = await agent.executeTask(task);
 */

import {
  createPublicClient,
  createWalletClient,
  http,
  encodeAbiParameters,
  parseAbiParameters,
  type PublicClient,
  type WalletClient,
  type Account,
} from "viem";
import { privateKeyToAccount } from "viem/accounts";

import { AstralClient } from "./astral.js";
import {
  toOnChainProof,
  fromMicroDegrees,
  type AgentConfig,
  type Task,
  type TaskResult,
  type AstralLocationProof,
  type LocationProof,
} from "./types.js";

// ---------------------------------------------------------------------------
// ABI fragments (minimal — only what the agent needs to call)
// ---------------------------------------------------------------------------

const OPEN_CLAW_ABI = [
  {
    name: "verifyLocation",
    type: "function",
    stateMutability: "view",
    inputs: [
      {
        name: "proof",
        type: "tuple",
        components: [
          { name: "latitude",       type: "int256"  },
          { name: "longitude",      type: "int256"  },
          { name: "accuracy",       type: "uint256" },
          { name: "timestamp",      type: "uint256" },
          { name: "credibility",    type: "uint256" },
          { name: "teeAttestation", type: "bytes"   },
          { name: "astralSignature",type: "bytes"   },
        ],
      },
      {
        name: "constraint",
        type: "tuple",
        components: [
          { name: "centerLat",      type: "int256"  },
          { name: "centerLng",      type: "int256"  },
          { name: "radiusMeters",   type: "uint256" },
          { name: "minCredibility", type: "uint256" },
        ],
      },
    ],
    outputs: [{ name: "valid", type: "bool" }],
  },
  {
    name: "submitWithLocation",
    type: "function",
    stateMutability: "nonpayable",
    inputs: [
      { name: "taskId", type: "uint256" },
      { name: "result", type: "bytes"   },
      {
        name: "proof",
        type: "tuple",
        components: [
          { name: "latitude",       type: "int256"  },
          { name: "longitude",      type: "int256"  },
          { name: "accuracy",       type: "uint256" },
          { name: "timestamp",      type: "uint256" },
          { name: "credibility",    type: "uint256" },
          { name: "teeAttestation", type: "bytes"   },
          { name: "astralSignature",type: "bytes"   },
        ],
      },
    ],
    outputs: [],
  },
] as const;

// ---------------------------------------------------------------------------
// LocationAwareAgent
// ---------------------------------------------------------------------------

export class LocationAwareAgent {
  readonly address: `0x${string}`;

  private readonly astral: AstralClient;
  private readonly publicClient: PublicClient;
  private readonly walletClient: WalletClient;
  private readonly account: Account;
  private readonly openClawAddress: `0x${string}`;

  constructor(config: AgentConfig) {
    this.address = config.address;
    this.openClawAddress = config.openClawAddress;

    this.account = privateKeyToAccount(config.privateKey);

    this.publicClient = createPublicClient({
      transport: http(config.rpcUrl),
    });

    this.walletClient = createWalletClient({
      account: this.account,
      transport: http(config.rpcUrl),
    });

    this.astral = new AstralClient({
      endpoint: config.astralEndpoint,
      agentId:  config.address,
    });
  }

  // -------------------------------------------------------------------------
  // Core task execution
  // -------------------------------------------------------------------------

  /**
   * Execute a task with Astral location verification.
   *
   * Flow:
   * 1. Collect location evidence from available signals.
   * 2. Submit to Astral for a TEE-verified, signed proof.
   * 3. Check the proof meets the task's spatial constraint (fail-fast).
   * 4. Execute the task business logic.
   * 5. Submit the result + proof on-chain via OpenClaw.
   */
  async executeTask(task: Task): Promise<TaskResult> {
    // 1. Collect evidence
    const evidence = await this.astral.collectEvidence({
      signals:  ["gnss", "wifi", "cell"],
      duration: 5000,
    });

    // 2. Generate TEE-verified proof
    const locationProof = await this.astral.generateProof(evidence);

    // 3. Validate against task's spatial constraint (before wasting compute on task work)
    if (task.spatialConstraint) {
      const { centerLat, centerLng, radiusMeters, minCredibility } = task.spatialConstraint;

      if (locationProof.credibility < Number(minCredibility)) {
        throw new LocationError(
          `Credibility ${locationProof.credibility} below required ${minCredibility}`,
          locationProof,
        );
      }

      const onChainProof = toOnChainProof(locationProof);
      const valid = await this.publicClient.readContract({
        address: this.openClawAddress,
        abi:     OPEN_CLAW_ABI,
        functionName: "verifyLocation",
        args: [onChainProof, task.spatialConstraint],
      });

      if (!valid) {
        throw new LocationError(
          `Location (${locationProof.lat}, ${locationProof.lng}) does not satisfy ` +
          `constraint (centre: ${fromMicroDegrees(centerLat)}, ${fromMicroDegrees(centerLng)}, ` +
          `radius: ${radiusMeters}m)`,
          locationProof,
        );
      }
    }

    // 4. Execute the actual task logic
    const resultBytes = await this.performTask(task);

    // 5. Submit on-chain
    await this._submitOnChain(task.id, resultBytes, toOnChainProof(locationProof));

    return {
      taskId:       task.id,
      agentId:      this.address,
      result:       resultBytes,
      locationProof,
    };
  }

  // -------------------------------------------------------------------------
  // Override in subclasses
  // -------------------------------------------------------------------------

  /**
   * Perform the task's actual work and return an ABI-encoded result.
   * Override this in subclasses for domain-specific task logic.
   */
  protected async performTask(task: Task): Promise<`0x${string}`> {
    // Default: encode the task description as a simple result.
    const encoded = encodeAbiParameters(
      parseAbiParameters("string"),
      [`Task ${task.id} completed`],
    );
    return encoded as `0x${string}`;
  }

  // -------------------------------------------------------------------------
  // On-chain submission
  // -------------------------------------------------------------------------

  private async _submitOnChain(
    taskId: bigint,
    result: `0x${string}`,
    proof: LocationProof,
  ): Promise<`0x${string}`> {
    const hash = await this.walletClient.writeContract({
      address: this.openClawAddress,
      abi:     OPEN_CLAW_ABI,
      functionName: "submitWithLocation",
      args: [taskId, result, proof],
      account: this.account,
      // chain: undefined tells viem to use the wallet client's configured transport
      // without enforcing a specific chain object.
      chain: undefined,
    });
    return hash;
  }
}

// ---------------------------------------------------------------------------
// LocationError
// ---------------------------------------------------------------------------

/** Thrown when a location proof fails to satisfy a spatial constraint. */
export class LocationError extends Error {
  readonly proof: AstralLocationProof;

  constructor(message: string, proof: AstralLocationProof) {
    super(message);
    this.name  = "LocationError";
    this.proof = proof;
  }
}
