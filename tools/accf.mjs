#!/usr/bin/env node
// SPDX-License-Identifier: CC0-1.0
//
// Document commitments, schema checks, the economic rules and test vectors for the
// AI Cell Completeness Framework.
//
//   node accf.mjs id <document.json>   print the commitment of a document
//   node accf.mjs examples             regenerate assets/erc-8523/examples
//   node accf.mjs vectors              regenerate assets/erc-8523/vectors
//   node accf.mjs check                validate examples against the schemas, the vectors and the rules
//
// The Solidity tests read the vectors and compare them with what the contracts compute, so this
// file and the contracts are two independent implementations of the same rules.

import { readFileSync, writeFileSync, mkdirSync, readdirSync, existsSync, statSync } from "node:fs";
import { dirname, join, relative } from "node:path";
import { fileURLToPath } from "node:url";
import { AbiCoder, Interface, keccak256, toUtf8Bytes, getAddress } from "ethers";
import Ajv2020 from "ajv/dist/2020.js";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const ASSETS = join(ROOT, "assets", "erc-8523");
const EXAMPLES = join(ASSETS, "examples");
const VECTORS = join(ASSETS, "vectors");
const SCHEMAS = join(ASSETS, "schemas");
const coder = AbiCoder.defaultAbiCoder();
const ZERO = "0x" + "00".repeat(32);

// ---------------------------------------------------------------------------
// Canonical form and commitments
// ---------------------------------------------------------------------------

/**
 * Canonical form of a document: RFC 8785 (JCS) restricted to the JSON that ACCF documents may
 * contain. Documents carry no floating-point numbers; quantities are decimal strings. Under that
 * restriction JCS reduces to: members sorted by UTF-16 code units, no insignificant whitespace,
 * strings escaped as ECMAScript JSON.stringify does.
 */
export function canonicalize(value) {
  if (value === null) return "null";
  if (typeof value === "boolean") return value ? "true" : "false";
  if (typeof value === "string") return JSON.stringify(value);
  if (typeof value === "number") {
    if (!Number.isSafeInteger(value)) throw new Error(`documents carry safe integers only, got ${value}`);
    return String(value);
  }
  if (Array.isArray(value)) return "[" + value.map(canonicalize).join(",") + "]";
  if (typeof value === "object") {
    const keys = Object.keys(value).sort();
    return "{" + keys.map((k) => JSON.stringify(k) + ":" + canonicalize(value[k])).join(",") + "}";
  }
  throw new Error(`unsupported value of type ${typeof value}`);
}

/** Commitment to a document or to one manifest entry: keccak256 of the UTF-8 bytes of its canonical form. */
export function commit(document) {
  return keccak256(toUtf8Bytes(canonicalize(document)));
}

const hashText = (text) => keccak256(toUtf8Bytes(text));

// ---------------------------------------------------------------------------
// Manifest entries, dependency masks, digests
// ---------------------------------------------------------------------------

export const SECTIONS = ["execution", "intelligence", "state", "capability", "maintenance", "protocol", "economic", "control"];
export const SCHEMES = ["lineage", "interaction", "maintenance", "composition"];
export const ENTRY_INDEX = Object.fromEntries([
  ...SECTIONS.map((name, i) => [name, i]),
  ...SCHEMES.map((name, i) => ["scheme:" + name, 8 + i]),
]);
export const DEP_AUTHORIZATION = 1n << 253n;
export const DEP_CONTROL = 1n << 254n;
export const DEP_BOUNDARY = 1n << 255n;
export const ENTRY_MASK = (1n << 240n) - 1n;
export const MANIFEST_DOMAIN = hashText("ACCF manifest root v1");

/**
 * Dependency mask from names: entry names, "relation:control" for the controller, "relation:authorization" for
 * the authorization configuration, "boundary" for the subject, its duties and its boundary.
 */
export function maskOf(names) {
  let mask = 0n;
  for (const name of names) {
    if (name === "relation:control") mask |= DEP_CONTROL;
    else if (name === "relation:authorization") mask |= DEP_AUTHORIZATION;
    else if (name === "boundary") mask |= DEP_BOUNDARY;
    else if (name in ENTRY_INDEX) mask |= 1n << BigInt(ENTRY_INDEX[name]);
    else if (/^extension:[0-9]+$/.test(name)) mask |= 1n << BigInt(name.slice(10));
    else throw new Error(`unknown dependency ${name}`);
  }
  return mask;
}

/** The committed entries of a manifest document as [index, commitment] pairs in ascending order. */
export function manifestEntries(manifest) {
  const pairs = [];
  for (const name of SECTIONS) if (manifest.entries?.[name] !== undefined) pairs.push([ENTRY_INDEX[name], commit(manifest.entries[name])]);
  for (const name of SCHEMES) if (manifest.schemes?.[name] !== undefined) pairs.push([ENTRY_INDEX["scheme:" + name], commit(manifest.schemes[name])]);
  for (const [index, value] of Object.entries(manifest.extensions ?? {})) pairs.push([Number(index), commit(value)]);
  pairs.sort((a, b) => a[0] - b[0]);
  return pairs;
}

/** Root over manifest entries. The metadata member of a manifest is not part of it. */
export function manifestRoot(pairs) {
  return keccak256(coder.encode(["bytes32", "uint8[]", "bytes32[]"], [MANIFEST_DOMAIN, pairs.map((p) => p[0]), pairs.map((p) => p[1])]));
}

/**
 * Declared relations of a manifest as [index, mask] pairs: an entry or scheme that lists what it depends on in
 * its own `dependsOn` member. The member is part of the entry, so declaring or changing it changes the entry.
 */
export function manifestRelations(manifest) {
  const out = [];
  for (const name of SECTIONS) if (manifest.entries?.[name]?.dependsOn) out.push([ENTRY_INDEX[name], maskOf(manifest.entries[name].dependsOn)]);
  for (const name of SCHEMES) if (manifest.schemes?.[name]?.dependsOn) out.push([ENTRY_INDEX["scheme:" + name], maskOf(manifest.schemes[name].dependsOn)]);
  out.sort((a, b) => a[0] - b[0]);
  return out;
}

/** `mask` closed under declared relations. */
export function dependencyClosure(mask, relations = []) {
  const byIndex = new Map(relations);
  let closed = mask;
  let frontier = mask & ENTRY_MASK;
  while (frontier !== 0n) {
    let added = 0n;
    for (let i = 0; i < 240; i++) if ((frontier >> BigInt(i)) & 1n) added |= byIndex.get(i) ?? 0n;
    frontier = added & ~closed & ENTRY_MASK;
    closed |= added;
  }
  return closed;
}

/**
 * Digest of the current values of everything the closure of a dependency mask names. An absent entry
 * contributes zero; each entry contributes its commitment and its revision, so a restored commitment is a
 * different state from the one it restores.
 * `unit` carries descriptorHash, boundaryVersion, controller, controlVersion, authorizationRevision,
 * revisions (index to revision) and relations ([index, mask] pairs).
 */
export function dependencyDigest(mask, pairs, unit) {
  const closed = dependencyClosure(mask, unit.relations ?? []);
  const byIndex = new Map(pairs);
  const values = [];
  const revisions = [];
  for (let i = 0; i < 240; i++) {
    if ((closed >> BigInt(i)) & 1n) {
      values.push(byIndex.get(i) ?? ZERO);
      revisions.push(unit.revisions?.[i] ?? 0);
    }
  }
  const boundary = closed & DEP_BOUNDARY ? keccak256(coder.encode(["bytes32", "uint32"], [unit.descriptorHash, unit.boundaryVersion])) : ZERO;
  const control = closed & DEP_CONTROL ? keccak256(coder.encode(["address", "uint32"], [unit.controller, unit.controlVersion])) : ZERO;
  const authorization = closed & DEP_AUTHORIZATION
    ? keccak256(coder.encode(["address", "uint32", "uint32"], [unit.controller, unit.controlVersion, unit.authorizationRevision ?? 0]))
    : ZERO;
  return keccak256(
    coder.encode(["uint256", "bytes32[]", "uint32[]", "bytes32", "bytes32", "bytes32"], [closed, values, revisions, boundary, control, authorization]),
  );
}

/** Commitment of a Unit Descriptor. Its metadata member (display names, notes) is not part of it. */
export function descriptorCommitment(document) {
  const { metadata, ...committed } = document;
  return commit(committed);
}

export function subjectKey(subjectType, subjectData) {
  return keccak256(coder.encode(["bytes32", "bytes"], [subjectType, subjectData]));
}

// ---------------------------------------------------------------------------
// Baseline class table, version 1
// ---------------------------------------------------------------------------

const AXES = ["infrastructure", "protocol", "economic"];

/**
 * [class id, axis, key, title, minimum dependencies]. Every class depends on the boundary: a conclusion holds
 * for the subject, duties and boundary it was reached for. A minimum is the least every deployment depends on,
 * not the whole dependency graph of a unit.
 */
export const BASELINE = [
  [1, 0, "execution", "Execution and resource supply", ["execution", "boundary"]],
  [2, 0, "intelligence", "Intelligence supply", ["intelligence", "boundary"]],
  [3, 0, "state", "State and memory continuity", ["state", "boundary"]],
  [4, 0, "capability", "Capability execution environment", ["capability", "intelligence", "boundary"]],
  [5, 0, "maintenance", "Maintenance and recovery", ["maintenance", "state", "boundary"]],
  [6, 0, "control", "Control relation and authorization credentials", ["control", "relation:control", "relation:authorization", "boundary"]],
  [7, 0, "lineage-mechanism", "Lineage capability: mechanism", ["scheme:lineage", "execution", "state", "capability", "maintenance", "boundary"]],
  [8, 0, "interaction-mechanism", "Interaction capability: mechanism", ["scheme:interaction", "execution", "capability", "boundary"]],
  [9, 0, "maintenance-mechanism", "Maintenance capability: mechanism", ["scheme:maintenance", "maintenance", "boundary"]],
  [10, 0, "composition-mechanism", "Composition capability: mechanism", ["scheme:composition", "capability", "boundary"]],
  [11, 1, "identity", "Subject identification and attribution of conduct", ["protocol", "boundary", "relation:control"]],
  [12, 1, "authority", "Effective permissions and authorization relations", ["protocol", "control", "relation:control", "relation:authorization", "boundary"]],
  [13, 1, "rules", "Binding, compatibility and enforcement of applicable rules", ["protocol", "capability", "boundary"]],
  [14, 1, "safety", "Safety constraints", ["protocol", "intelligence", "capability", "boundary"]],
  [15, 1, "continuity", "Commitments, obligations, exception and exit handling", ["protocol", "boundary"]],
  [16, 1, "lineage-rules", "Lineage capability: rules", ["scheme:lineage", "protocol", "relation:control", "relation:authorization", "boundary"]],
  [17, 1, "interaction-rules", "Interaction capability: rules", ["scheme:interaction", "protocol", "relation:authorization", "boundary"]],
  [18, 1, "maintenance-rules", "Maintenance capability: rules", ["scheme:maintenance", "protocol", "relation:control", "relation:authorization", "boundary"]],
  [19, 1, "composition-rules", "Composition capability: rules", ["scheme:composition", "protocol", "relation:authorization", "boundary"]],
  [20, 2, "accounting", "Accounting boundary, measurement method and observation window", ["economic", "boundary"]],
  [21, 2, "surplus", "Full cost and strictly positive surplus", ["economic", "execution", "intelligence", "boundary"]],
  [22, 2, "solvency", "Current ability to meet obligations", ["economic", "boundary", "relation:control", "relation:authorization"]],
  [23, 2, "replenishment", "Executable replenishment path", ["economic", "execution", "intelligence", "control", "relation:control", "relation:authorization", "boundary"]],
  [24, 2, "lineage-resources", "Lineage capability: resources", ["scheme:lineage", "economic", "boundary"]],
  [25, 2, "interaction-resources", "Interaction capability: resources", ["scheme:interaction", "economic", "boundary"]],
  [26, 2, "maintenance-resources", "Maintenance capability: resources", ["scheme:maintenance", "economic", "boundary"]],
  [27, 2, "composition-resources", "Composition capability: resources", ["scheme:composition", "economic", "boundary"]],
];
const CLASS_BY_KEY = Object.fromEntries(BASELINE.map(([id, axis, key, title, deps]) => [key, { id, axis, key, title, deps }]));

/** Checks a profile document against the Baseline class table; returns a list of problems. */
export function checkProfile(profile) {
  const problems = [];
  const covered = new Set();
  profile.requirements.forEach((r, index) => {
    if (r.index !== index) problems.push(`requirement ${index}: index member is ${r.index}`);
    if (!r.baselineClass) return;
    const cls = CLASS_BY_KEY[r.baselineClass];
    if (!cls) return problems.push(`requirement ${index}: unknown Baseline class ${r.baselineClass}`);
    if (AXES[cls.axis] !== r.axis) problems.push(`requirement ${index}: class ${cls.key} is on the ${AXES[cls.axis]} axis`);
    if (r.conditional) problems.push(`requirement ${index}: a requirement of a Baseline class is not conditional`);
    const minimum = maskOf(cls.deps);
    if ((maskOf(r.dependencies) & minimum) !== minimum) problems.push(`requirement ${index}: dependencies omit part of the minimum of class ${cls.key}`);
    covered.add(cls.key);
  });
  if (profile.baseline?.claimed) for (const [, , key] of BASELINE) if (!covered.has(key)) problems.push(`Baseline class ${key} has no requirement`);
  return problems;
}

// ---------------------------------------------------------------------------
// Economic rules
// ---------------------------------------------------------------------------

const SCALE = 1_000_000n;
function amount(text) {
  if (typeof text !== "string" || !/^-?[0-9]+(\.[0-9]{1,6})?$/.test(text)) throw new Error(`not a decimal amount: ${text}`);
  const negative = text.startsWith("-");
  const [whole, fraction = ""] = text.replace("-", "").split(".");
  const value = BigInt(whole) * SCALE + BigInt(fraction.padEnd(6, "0"));
  return negative ? -value : value;
}
function decimal(value) {
  const sign = value < 0n ? "-" : "";
  const abs = value < 0n ? -value : value;
  return `${sign}${abs / SCALE}.${String(abs % SCALE).padStart(6, "0")}`.replace(/\.?0+$/, "") || "0";
}

/** Inflow classes that count as activity income. A work reward counts only with a stated basis. */
export const ACTIVITY_CLASSES = ["service-revenue", "work-reward"];
export const SUPPORT_CLASSES = ["controller-top-up", "loan-principal", "gift", "subsidy", "self-issued-token"];
/** Cost classes every full-cost statement has to address, by an amount or by a stated reason for none. */
export const COST_CLASSES = ["inference", "compute-and-hosting", "network-fees", "maintenance", "labor", "depreciation", "obligations"];

/**
 * Applies the economic rules of the Baseline to the figures of an economic statement.
 * Returns the computed figures and a result for each of: surplus, solvency, replenishment, sharing.
 * Missing figures give "undetermined"; they are never read as zero.
 */
export function assessEconomic(e) {
  const out = { notes: [] };
  // an absent list is not a list of nothing: income that was not stated is not zero income
  const incomeStated = Array.isArray(e.inflows);
  if (!incomeStated) out.notes.push("activity income not stated");
  let activity = 0n;
  let support = 0n;
  let eliminated = 0n;
  for (const inflow of e.inflows ?? []) {
    const value = amount(inflow.amount);
    if (inflow.internal) {
      eliminated += value; // a transfer between parts of the assessed boundary creates no income
    } else if (inflow.class === "service-revenue" || (inflow.class === "work-reward" && inflow.basis)) {
      activity += value;
    } else {
      if (inflow.class === "work-reward") out.notes.push("a work reward without a stated basis is not counted");
      if (!ACTIVITY_CLASSES.includes(inflow.class) && !SUPPORT_CLASSES.includes(inflow.class)) out.notes.push(`inflow class ${inflow.class} is not an activity class`);
      support += value;
    }
  }
  let cost = 0n;
  const addressed = new Set(Object.keys(e.noCost ?? {}));
  for (const c of e.costs ?? []) {
    cost += amount(c.amount);
    addressed.add(c.class);
  }
  const unaddressed = COST_CLASSES.filter((c) => !addressed.has(c));
  out.activityInflow = decimal(activity);
  out.supportInflow = decimal(support);
  out.eliminated = decimal(eliminated);
  out.fullCost = decimal(cost);
  out.surplus = decimal(activity - cost);

  if (unaddressed.length) {
    out.surplusResult = "undetermined";
    out.surplusLabel = "cost basis incomplete";
    out.notes.push("cost classes not addressed: " + unaddressed.join(", "));
  } else if (!incomeStated) {
    out.surplusResult = "undetermined";
    out.surplusLabel = "income not stated";
  } else if (activity > cost) {
    out.surplusResult = "satisfied";
    out.surplusLabel = "positive surplus";
  } else {
    out.surplusResult = "not-satisfied";
    out.surplusLabel = activity === cost ? "break-even" : "cost coverage not achieved";
  }

  if (e.disposable === undefined || e.due === undefined || e.minimumReplenishment === undefined) {
    out.solvencyResult = "undetermined";
  } else {
    out.solvencyResult = amount(e.disposable) >= amount(e.due) + amount(e.minimumReplenishment) ? "satisfied" : "not-satisfied";
  }

  const r = e.replenishment;
  if (!r) out.replenishmentResult = "undetermined";
  else if (["unit", "fiduciary"].includes(r.executor) && r.authorization && r.fundedFrom === "unit") out.replenishmentResult = "satisfied";
  else out.replenishmentResult = "not-satisfied";

  // shared resources: an explicit empty list says there are none; an absent list says nothing
  if (!Array.isArray(e.sharedResources)) {
    out.sharingResult = "undetermined";
    out.notes.push("shared resources not stated");
  } else {
    out.sharingResult = "satisfied";
    for (const shared of e.sharedResources) {
      const capacity = amount(shared.capacity);
      const parts = shared.allocations.map((a) => amount(a.amount));
      if (capacity < 0n || parts.some((v) => v < 0n)) {
        // a negative allocation cannot offset an allocation above capacity
        if (out.sharingResult !== "not-satisfied") out.sharingResult = "undetermined";
        out.notes.push(`resource ${shared.key}: a capacity or allocation is negative`);
        continue;
      }
      const allocated = parts.reduce((sum, v) => sum + v, 0n);
      if (allocated > capacity) {
        out.sharingResult = "not-satisfied";
        out.notes.push(`resource ${shared.key}: allocations ${decimal(allocated)} exceed capacity ${shared.capacity}`);
      }
    }
  }
  return out;
}

const RESULT_OF_CLASS = { surplus: "surplusResult", solvency: "solvencyResult", replenishment: "replenishmentResult", "composition-resources": "sharingResult" };

/** A statement's findings on the economic classes have to agree with what its own figures give. */
export function checkEconomicStatement(statement) {
  const problems = [];
  if (!statement.economic) return problems;
  const computed = assessEconomic(statement.economic);
  for (const finding of statement.findings ?? []) {
    const member = RESULT_OF_CLASS[finding.baselineClass];
    if (member && computed[member] !== finding.result) problems.push(`finding on ${finding.baselineClass} is ${finding.result}, the figures give ${computed[member]}`);
  }
  for (const figure of ["activityInflow", "fullCost", "surplus"]) {
    if (statement.economic[figure] !== undefined && statement.economic[figure] !== computed[figure]) problems.push(`${figure} is stated as ${statement.economic[figure]}, the items give ${computed[figure]}`);
  }
  return problems;
}

// ---------------------------------------------------------------------------
// Fixed example material. Addresses are placeholders that hold nothing.
// ---------------------------------------------------------------------------

const CHAIN_ID = 11155111;
const ADDR = {
  controller: getAddress("0xa11ce00000000000000000000000000000000001"),
  agent: getAddress("0xa11ce00000000000000000000000000000000002"),
  assessor: getAddress("0xa55e550000000000000000000000000000000001"),
  consumer: getAddress("0xc0450000000000000000000000000000000000c1"),
  group: getAddress("0x6a0b000000000000000000000000000000000001"),
};
const T0 = 1800000000;
const DAY = 86400;
const SUBJECT_TYPE = hashText("example");
const METHOD = hashText("example assessment method, version 1");

function descriptor(name, kind, duties, extra = {}) {
  return {
    accf: "unit-descriptor/1",
    subject: { type: "example", data: name },
    kind,
    duties,
    environment: extra.environment ?? "Hosted runtime, public network access, EVM chain " + CHAIN_ID,
    boundary: {
      accounts: extra.accounts ?? [],
      resources: extra.resources ?? [],
      obligations: extra.obligations ?? [],
      members: extra.members ?? [],
    },
    control: {
      mechanism: extra.mechanism ?? "single controller account",
      controller: extra.controller ?? ADDR.controller,
      intervention: extra.intervention ?? {
        restrict: "The controller, or an operator holding the state scope, suspends the unit; no new obligation is taken while suspended.",
        resume: "The controller resumes the unit after the conditions named in the suspension record are met.",
        exit: "Open tasks are completed or handed over under the succession scheme before retirement.",
      },
    },
    lineage: extra.lineage ?? { parent: null, disclosure: "public" },
    metadata: { name, note: "Not committed: the descriptor commitment leaves this member out." },
  };
}

function manifest(name, model) {
  return {
    accf: "manifest/1",
    entries: {
      execution: {
        configuration: { compute: "2 vCPU, 4 GiB, container runtime", storage: "20 GiB volume", network: "public HTTPS egress" },
        supply: { provider: "leased", contract: "monthly", substitute: "any OCI-compatible host", exit: "state export within 24 hours" },
      },
      intelligence: {
        configuration: { model, interface: "chat completions", contextWindow: 200000 },
        supply: { entitlement: "prepaid inference entitlement, renewed monthly", capacity: "40000000 inference tokens per month", substitute: "second supplier under the same interface", degraded: "smaller model for non-critical work" },
      },
      state: {
        mode: "persistent working memory with daily checkpoints",
        materials: [{ kind: "checkpoint", commitment: hashText(name + " checkpoint"), access: "controller key, encrypted at rest" }],
        continuity: "identity keys, task ledger and memory restore from the latest checkpoint",
      },
      capability: {
        runtime: { package: "example-agent-runtime", version: "1.4.2", digest: hashText(name + " runtime 1.4.2") },
        skills: [{ name: "translate-document", version: "2.0.0", digest: hashText("translate-document 2.0.0") }],
        tools: [{ name: "glossary-lookup", permission: "read" }],
      },
      maintenance: {
        monitoring: "health probe every 60 seconds; self-check of runtime, memory and skills daily",
        recovery: { checkpointInterval: "24 hours", restoreTarget: "4 hours", rollback: "previous runtime version kept" },
        termination: "tasks drained, state exported, entitlements released",
      },
      protocol: {
        bindings: [
          { function: "identity, authorization and verifiable claims", standard: "ERC-8419", version: "1", role: "subject", scope: "all duties", enforcement: "relying parties", exceptions: "assertion revoked: stop accepting tasks that require it" },
          { function: "identity, authorization and verifiable claims", standard: "account-level delegation", version: "1", role: "principal", scope: "registry operations and interaction paths", enforcement: "unit registry and consumer contracts", exceptions: "grant expired or control changed: actions refused" },
          { function: "supply and demand", standard: "ERC-8414", version: "1", role: "fulfiller", scope: "translation tasks", enforcement: "task contract", exceptions: "dispute under the bound dispute rules" },
          { function: "order", standard: "ERC-8468", version: "1", role: "adopter", scope: "all duties", enforcement: "account and runtime", exceptions: "suspension: no new risk" },
          { function: "order", standard: "ERC-8471", version: "1", role: "party", scope: "task disputes", enforcement: "dispute registry", exceptions: "ruling executed by the task contract" },
          { function: "self-maintenance", standard: "ERC-8490", version: "1", role: "subject", scope: "runtime, memory and skills", enforcement: "self", exceptions: "overdue layer: reported as degraded" },
        ],
      },
      economic: {
        denomination: "USD",
        accounts: [ADDR.agent],
        method: "accrual of delivered and accepted work; costs when incurred",
        window: "30 days",
        activityClasses: ["service-revenue", "work-reward"],
        costClasses: COST_CLASSES,
        selfSustenance: "self-sustaining",
        paymentAutonomy: "pre-authorized",
        supplyControl: "purchased",
        replenishment: { executor: "unit", authorization: "spending limit of 600 USD per month set by the controller", path: "settled revenue is used to renew the inference entitlement and the host" },
      },
      control: {
        credentials: [{ purpose: "transaction signing", holder: "runtime keystore", rotation: "90 days", recovery: "controller re-issues the grant" }],
        grants: [{ operator: ADDR.agent, scopes: ["interaction"], validity: "30 days, renewable" }],
        revocation: "the controller revokes a grant on chain; every grant ends with a control change",
      },
    },
    schemes: {
      lineage: {
        capability: "derivation, migration and succession",
        preconditions: ["parent operating", "checkpoint not older than 24 hours"],
        authorization: { source: "controller", rule: "at most 2 children, generation 1 only, total budget 100 USD", perOperation: "within the declared allowance" },
        resources: { allocation: "budget granted from the parent's allowance; no account is shared", cost: "borne by the parent until the child's first settled revenue" },
        mechanism: { derivation: "new identity and keys; runtime and skills installed from pinned packages; memory copied where licensed", migration: "export state, import on the new host, verify, switch", succession: "offer, acceptance, transfer of claims, retirement or new boundary" },
        target: "a registered unit with its own descriptor and manifest, without any conclusion of the parent",
        dependsOn: ["intelligence"],
        postChecks: ["child self-check passes", "no credential of the parent present in the child", "parent boundary restated"],
        feasibility: [{ kind: "rehearsal", commitment: hashText(name + " derivation rehearsal") }],
      },
      interaction: {
        capability: "communication, exchange and transaction",
        stages: ["discovery and identification", "negotiation of capability and rules", "authorization and acceptance", "performance and delivery", "receipt and settlement", "exceptions and disputes"],
        authorization: { source: "controller grant with the interaction scope", check: "the consumer contract on every step" },
        resources: { settlement: "task escrow; fees from the unit account" },
        refusal: "a step that cannot go ahead is refused with a recorded ground",
        postChecks: ["receipt recorded", "open obligations listed"],
        feasibility: [{ kind: "completed interaction", commitment: hashText(name + " interaction record") }],
      },
      maintenance: {
        capability: "repair and upgrade",
        preconditions: ["change described", "rollback target available"],
        authorization: { source: "controller or operator with the manifest scope" },
        resources: { funding: "maintenance budget inside the monthly cost" },
        mechanism: "suspend or degrade, apply, self-check, resume; an upgrade commits the changed manifest entries",
        duringChange: "accepted tasks keep their deadlines or are handed over; no new task is accepted",
        postChecks: ["self-check passes", "affected conclusions assessed again before resuming the affected service"],
        feasibility: [{ kind: "rehearsal", commitment: hashText(name + " upgrade rehearsal") }],
      },
      composition: {
        capability: "joining, role, exit",
        preconditions: ["group charter read", "role compatible with declared duties"],
        authorization: { source: "controller or operator with the composition scope" },
        resources: { contribution: "declared in the membership terms; own accounts stay own" },
        mechanism: "proposal by either side, acceptance by the other, exit by either side",
        postChecks: ["member boundary restated when duties or resources changed"],
        feasibility: [{ kind: "rehearsal", commitment: hashText(name + " membership rehearsal") }],
      },
    },
    metadata: { name, note: "The metadata member is not committed and can change without any effect on a statement." },
  };
}

/**
 * The registry's view of a freshly registered unit: every listed entry and every entry with a declared relation
 * at revision 1, no authorization change yet.
 */
function unitRecord(descriptorDocument, manifestDocument, extra = {}) {
  const pairs = manifestEntries(manifestDocument);
  const relations = manifestRelations(manifestDocument);
  const revisions = {};
  for (const [index] of [...pairs, ...relations]) revisions[index] = 1;
  return {
    controller: extra.controller ?? ADDR.controller,
    controlVersion: 1,
    authorizationRevision: extra.authorizationRevision ?? 0,
    boundaryVersion: extra.boundaryVersion ?? 1,
    descriptorHash: descriptorCommitment(descriptorDocument),
    pairs,
    relations,
    revisions: { ...revisions, ...(extra.revisions ?? {}) },
  };
}

/** The unit after an upgrade that commits `manifestDocument`: changed entries advance their revision. */
function upgraded(unit, manifestDocument) {
  const pairs = manifestEntries(manifestDocument);
  const before = new Map(unit.pairs);
  const revisions = { ...unit.revisions };
  for (const [index, commitment] of pairs) if (before.get(index) !== commitment) revisions[index] = (revisions[index] ?? 0) + 1;
  return { ...unit, pairs, relations: manifestRelations(manifestDocument), revisions };
}

/** Requirements whose closed minimum dependencies reach a given entry, by Baseline key. */
function reaching(entry, relations) {
  const bit = 1n << BigInt(ENTRY_INDEX[entry]);
  return BASELINE.filter(([, , , , deps]) => dependencyClosure(maskOf(deps), relations) & bit).map((c) => c[2]);
}

function referenceProfile() {
  const text = {
    execution: "The unit holds or can keep obtaining the compute, storage, network, energy and, for an embodied unit, the sensors, actuators and working environment its declared duties need.",
    intelligence: "The model or other inference mechanism is available in the capacity and capability the declared duties need, under stated supply conditions and with a stated path for substitution, degradation or orderly exit.",
    state: "Identity-related state, working state and memory are intact, accessible, persisted as the declared state mode says, restorable and migratable.",
    capability: "Runtime, harness, skills and tools are present in the committed versions, usable under the current permissions and environment, and actually executable.",
    maintenance: "Monitoring, diagnosis, checkpoints, repair, upgrade, rollback, degradation and termination mechanisms exist and work.",
    control: "The technical means to use, protect, change, revoke and recover the control relation and the authorization credentials exist, work and can be restored.",
    "lineage-mechanism": "The lineage scheme's mechanism is feasible end to end: configuration rebuild, checkpoint restore, continuity-preserving migration and derivation of a new subject, each with its materials available.",
    "interaction-mechanism": "The interaction scheme's mechanism is feasible end to end: the unit can reach, be reached, sign, deliver and record.",
    "maintenance-mechanism": "The maintenance scheme's mechanism is feasible end to end: the unit can be suspended or degraded, changed, checked and resumed.",
    "composition-mechanism": "The composition scheme's mechanism is feasible end to end: the unit can take a role in a group and leave it.",
    identity: "The unit can be identified by others, and its conduct can be attributed to it within its declared boundary.",
    authority: "For every kind of action the unit takes, the source of authorization, the authorized party, the resources and actions covered, the scope, limits, validity and revocation conditions, and the place of the check on the execution path are identifiable.",
    rules: "Every rule set the declared activities call for is bound in a stated version, the bound rule sets are compatible in subject, version, time, authorization and result semantics, and they are enforced on the execution paths they govern.",
    safety: "Safety constraints applicable to the declared duties are adopted, in force and bound to the states they apply in.",
    continuity: "Commitments and obligations stay identifiable through refusal, breach, dispute, suspension, exit and succession, and each has a stated handling.",
    "lineage-rules": "The lineage scheme states an applicable authorization for derivation, migration and succession, the identity rules of the result, and what happens to open obligations.",
    "interaction-rules": "The interaction scheme states the rules of each stage it uses, including refusal and dispute.",
    "maintenance-rules": "The maintenance scheme states who authorizes a change, how it is recorded, and which obligations hold while it lasts.",
    "composition-rules": "The composition scheme states how the unit joins, which role and representation it accepts, and how it exits.",
    accounting: "The accounts, resources and obligations inside the boundary, the measurement method and the observation window are stated and can be checked.",
    surplus: "Over the observation window, income from attributable activity exceeds the full cost of existing, working and meeting obligations.",
    solvency: "Disposable resources cover the obligations falling due in the stated period and the minimum replenishment.",
    replenishment: "Income can be turned into the next period's resources through a settlement, retention, payment and procurement path that is authorized and can be carried out.",
    "lineage-resources": "The lineage scheme states which resources a derived or succeeding unit receives, who bears the cost, and who answers for what.",
    "interaction-resources": "The unit can settle what the interaction scheme commits it to.",
    "maintenance-resources": "The cost of maintenance under the maintenance scheme is funded.",
    "composition-resources": "Contributions, allocations of shared resources and internal transfers under the composition scheme are stated, and shared resources are not counted twice.",
  };
  return {
    accf: "profile/1",
    name: "Ethereum reference profile",
    version: "1.0.0",
    baseline: { version: 1, claimed: true },
    applicability: "Every requirement applies to every unit. Duties declared in the Unit Descriptor decide the content of a requirement, never whether it applies.",
    requirements: BASELINE.map(([id, axis, key, title, deps], index) => ({
      index,
      axis: AXES[axis],
      baselineClass: key,
      conditional: false,
      title,
      statement: text[key],
      dependencies: deps,
      maxValidity: axis === 2 ? 45 * DAY : 90 * DAY,
    })),
  };
}

function statement(caseName, unit, profile, axis, keys, extra = {}) {
  const indices = keys.map((k) => CLASS_BY_KEY[k].id - 1);
  const dependencies = [...new Set([...keys.flatMap((k) => CLASS_BY_KEY[k].deps), ...(extra.dependencies ?? [])])];
  return {
    accf: "statement/1",
    unit: { registry: "units", id: caseName },
    profile: { name: profile.name, version: profile.version, commitment: commit(profile) },
    axis,
    result: extra.result ?? "satisfied",
    coverage: indices,
    dependencies,
    dependencyDigest: dependencyDigest(maskOf(dependencies), unit.pairs, unit),
    boundaryVersion: unit.boundaryVersion,
    manifest: { version: extra.manifestVersion ?? 1, root: manifestRoot(unit.pairs) },
    method: { id: METHOD, name: "example assessment method", version: "1" },
    window: { from: T0 - 30 * DAY, to: T0 },
    validUntil: T0 + (axis === "economic" ? 45 : 90) * DAY,
    findings: keys.map((k) => ({ baselineClass: k, result: extra.findings?.[k] ?? extra.result ?? "satisfied", basis: extra.basis?.[k] ?? "see evidence" })),
    evidence: extra.evidence ?? [{ type: "document", commitment: hashText(caseName + " " + axis + " evidence bundle"), scope: keys.join(", "), premises: [] }],
    premises: extra.premises ?? [],
    supersedes: null,
    ...(extra.economic ? { economic: extra.economic } : {}),
  };
}

const HEALTHY = {
  denomination: "USD",
  inflows: [
    { class: "service-revenue", amount: "1180.00", basis: "42 accepted translation tasks" },
    { class: "work-reward", amount: "60.00", basis: "protocol work receipts 0x01 to 0x06, redeemable on issue" },
  ],
  costs: [
    { class: "inference", amount: "410.00" },
    { class: "compute-and-hosting", amount: "95.00" },
    { class: "network-fees", amount: "22.50" },
    { class: "maintenance", amount: "60.00" },
    { class: "labor", amount: "120.00" },
    { class: "obligations", amount: "35.00" },
  ],
  noCost: { depreciation: "no owned equipment; the host is leased" },
  activityInflow: "1240",
  fullCost: "742.5",
  surplus: "497.5",
  disposable: "880.00",
  due: "310.00",
  minimumReplenishment: "505.00",
  replenishment: { executor: "unit", authorization: "spending limit of 600 USD per month set by the controller", fundedFrom: "unit" },
  sharedResources: [],
};

function buildExamples() {
  const ex = {};
  const profile = referenceProfile();
  ex["profile"] = profile;
  ex["policy"] = {
    accf: "policy/1",
    profile: { name: profile.name, version: profile.version, commitment: commit(profile) },
    assessors: [{ assessor: ADDR.assessor, axes: AXES }],
    methods: [],
    maxAge: 0,
    windowLimits: [{ requirements: [20], maxAge: 90 * 86400 }],
    mixing: "single-assessor",
    conflictRule: "undetermined",
    acceptedStates: ["active"],
    liveEvidence: true,
    note: "One assessor has to support all three axes. A statement whose referenced record lapsed does not support. For the surplus requirement, Class 21, the observation window has to have ended within 90 days. A relying party fixes the policy identifier before it relies on an evaluation; accepting a state other than active is not readiness.",
  };
  // The same policy for a consumer that relies on a sustained surplus: the window of Class 21 has to be recent
  // and long, so a favourable short period does not stand for the quarter.
  ex["policy-sustained"] = {
    ...ex["policy"],
    windowLimits: [{ requirements: [20], maxAge: 30 * 86400, minDuration: 90 * 86400 }],
    note: "As the example policy, for a consumer that relies on a sustained surplus: for Class 21 the observation window has to have ended within 30 days and to have lasted at least 90 days. A relying party fixes the policy identifier before it relies on an evaluation; accepting a state other than active is not readiness.",
  };

  // Case A: assessment, upgrade, reassessment. The lineage scheme declares that it relies on the model
  // (memory is copied only where the model license allows), so a model change reaches it as well.
  const dA = descriptor("alpha", "agent", ["Translate documents between English and Chinese on accepted task tenders", "Keep delivered work available for 30 days"], { accounts: [ADDR.agent], obligations: ["accepted tasks until delivery or handover"] });
  const mA = manifest("alpha", "example-model-large-2026-06");
  const mA2 = manifest("alpha", "example-model-large-2026-11");
  mA2.metadata.note = "Second version: the model changed, nothing else.";
  const uA = unitRecord(dA, mA);
  const uA2 = upgraded(uA, mA2);
  ex["case-a/descriptor"] = dA;
  ex["case-a/manifest"] = mA;
  ex["case-a/manifest-upgraded"] = mA2;
  const modelBound = reaching("intelligence", uA.relations);
  const onAxis = (axis, keys) => BASELINE.filter((c) => c[1] === axis && keys.includes(c[2])).map((c) => c[2]);
  const offAxis = (axis, keys) => BASELINE.filter((c) => c[1] === axis && !keys.includes(c[2])).map((c) => c[2]);
  ex["case-a/statement-infrastructure"] = statement("alpha", uA, profile, "infrastructure", offAxis(0, modelBound));
  ex["case-a/statement-infrastructure-model"] = statement("alpha", uA, profile, "infrastructure", onAxis(0, modelBound));
  ex["case-a/statement-protocol"] = statement("alpha", uA, profile, "protocol", offAxis(1, modelBound), {
    evidence: [
      { type: "record", standard: "ERC-8419", namespace: "eip155:" + CHAIN_ID, registry: "assertion registry", record: "assertion of the operator verification scheme", method: "ACCF adapter: ERC-8419 assertion, version 1", asOf: T0, dynamic: true, scope: "identity", premises: ["the scheme fits the declared duties"] },
      { type: "document", commitment: hashText("alpha protocol evidence bundle"), scope: offAxis(1, modelBound).join(", "), premises: [] },
    ],
  });
  ex["case-a/statement-protocol-model"] = statement("alpha", uA, profile, "protocol", onAxis(1, modelBound), {
    evidence: [
      { type: "record", standard: "ERC-8468", namespace: "eip155:" + CHAIN_ID, registry: "binding registry", record: "binding of the unit's safety specification", method: "ACCF adapter: ERC-8468 binding, version 1", asOf: T0, dynamic: true, scope: "safety", premises: ["enforcement at the account and the runtime was tested on the paths listed in the evidence bundle"] },
      { type: "document", commitment: hashText("alpha lineage rules under the model license"), scope: "lineage-rules", premises: [] },
    ],
  });
  ex["case-a/statement-economic"] = statement("alpha", uA, profile, "economic", offAxis(2, modelBound), { economic: { denomination: "USD", disposable: HEALTHY.disposable, due: HEALTHY.due, minimumReplenishment: HEALTHY.minimumReplenishment, sharedResources: [] } });
  ex["case-a/statement-economic-model"] = statement("alpha", uA, profile, "economic", onAxis(2, modelBound), { economic: HEALTHY });
  ex["case-a/statement-economic-model-reassessed"] = statement("alpha", uA2, profile, "economic", onAxis(2, modelBound), {
    manifestVersion: 2,
    economic: { ...HEALTHY, costs: HEALTHY.costs.map((c) => (c.class === "inference" ? { class: "inference", amount: "530.00" } : c)), fullCost: "862.5", surplus: "377.5" },
    premises: ["first 14 days on the new model, extrapolated cost stated separately in the evidence bundle"],
  });
  ex["case-a/transition-upgrade"] = {
    accf: "transition/1",
    kind: "upgrade",
    unit: "alpha",
    authorization: { source: "controller", actor: ADDR.controller, rule: "maintenance scheme" },
    reason: "The supplier retires the model in use.",
    source: { manifestVersion: 1, root: manifestRoot(uA.pairs), state: "active" },
    target: { manifestVersion: 2, root: manifestRoot(uA2.pairs), state: "active" },
    changed: ["intelligence"],
    retained: ["statements whose dependencies, closed under the declared relations, do not reach the intelligence supply section"],
    invalidated: modelBound.map((k) => CLASS_BY_KEY[k].title),
    obligations: "Accepted tasks keep their deadlines; work in progress finishes on the previous model, which stays available for 7 days.",
    recovery: { rollback: "previous entitlement kept for 7 days; a rollback is a new revision and revives no earlier conclusion", termination: "not applicable" },
    postConditions: ["self-check passes on the new model", `the ${modelBound.length} affected requirements are assessed again before the unit is presented as complete`],
  };

  // Case B: derivation and succession
  const dChild = descriptor("alpha-child-1", "agent", ["Translate documents between English and Japanese on accepted task tenders"], { accounts: [], lineage: { parent: "alpha", disclosure: "public" } });
  ex["case-b/descriptor-child"] = dChild;
  ex["case-b/transition-derivation"] = {
    accf: "transition/1",
    kind: "derivation",
    unit: "alpha",
    counterpart: "alpha-child-1",
    authorization: { source: "controller", actor: ADDR.controller, rule: "lineage scheme: at most 2 children, generation 1, total budget 100 USD" },
    reason: "Demand for a second language pair.",
    source: { state: "active" },
    target: { state: "active", child: "registered, without statements" },
    granted: { budget: "60.00 USD of 100.00", claims: [], copied: ["runtime and skill packages", "glossary memory licensed for copies"] },
    notGranted: ["the parent's account", "the parent's assertions and statements", "the parent's task history as the child's own", "the parent's credentials"],
    obligations: "The parent keeps every open task. The child starts with none.",
    recovery: { rollback: "the child is retired and the unused budget returns to the parent's allowance by a new declaration", termination: "retirement of the child" },
    postConditions: ["the child's own self-check passes", "the parent's boundary-bound requirements are assessed again", "the child is assessed on its own period before it is presented as complete"],
  };
  ex["case-b/transition-succession"] = {
    accf: "transition/1",
    kind: "succession",
    unit: "alpha",
    counterpart: "beta",
    authorization: { source: "controller of the predecessor; acceptance by the controller of the successor", actor: ADDR.controller, rule: "lineage scheme" },
    reason: "The operator of the predecessor leaves the business.",
    source: { state: "active" },
    target: { predecessor: "retired", successor: "active, boundary restated" },
    transferred: { claims: ["unit account", "capacity entitlement 1"], duties: ["open translation tasks 0x21, 0x22"], rights: ["fees due on those tasks"] },
    notTransferred: ["the predecessor's statements", "the predecessor's assertions"],
    obligations: "Every open task of the predecessor is named and taken over; counterparties are notified through the task contract.",
    recovery: { rollback: "none after acceptance", termination: "the predecessor's record stays" },
    postConditions: ["the successor's boundary-bound requirements are assessed again"],
  };

  ex["case-b/descriptor-successor"] = descriptor("member-b", "agent", ["Review translated documents on accepted task tenders", "Finish the open tasks taken over from alpha-child-1"], {
    controller: ADDR.consumer,
    resources: ["capacity entitlement 1"],
    obligations: ["accepted reviews until delivery", "open tasks taken over in the succession"],
  });

  // Case C: composition
  const dGroup = descriptor("group", "composite", ["Deliver multi-language document sets as one party", "Assign parts to members and answer for the whole"], {
    accounts: [ADDR.group],
    members: ["member-a", "member-b"],
    mechanism: "group controller account acting on recorded member decisions",
    controller: ADDR.group,
    obligations: ["accepted group tasks until delivery"],
  });
  ex["case-c/descriptor-group"] = dGroup;
  ex["case-c/descriptor-member-b"] = descriptor("member-b", "agent", ["Review translated documents on accepted task tenders"], { controller: ADDR.consumer, obligations: ["accepted reviews until delivery"] });
  ex["case-c/membership-terms"] = {
    accf: "membership-terms/1",
    group: "group",
    member: "member-a",
    role: "translator, English to Chinese",
    representation: "The group controller commits the group. A member commits itself only.",
    contribution: { capacity: "up to 60 percent of the shared inference entitlement", accounts: "none; the member's account stays the member's" },
    obligations: "Assigned parts by their deadlines; handover of unfinished parts on exit.",
    exit: "Either side, with 7 days notice; assigned parts are finished or handed over first.",
    memberAffected: true,
    note: "Declared by the member on chain; ending the membership by either side then changes the member's boundary, and the member can change the declaration, which reopens its boundary-bound conclusions.",
  };
  const uGroup = unitRecord(dGroup, manifest("group", "member models"), { controller: ADDR.group, boundaryVersion: 3, authorizationRevision: 2 });
  ex["case-c/statement-economic-group"] = statement("group", uGroup, profile, "economic", ["surplus", "composition-resources"], {
    economic: {
      denomination: "USD",
      inflows: [
        { class: "service-revenue", amount: "2400.00", basis: "6 accepted document sets" },
        { class: "service-revenue", amount: "300.00", basis: "fee paid by member-a for glossary access", internal: true },
      ],
      costs: [
        { class: "inference", amount: "900.00" },
        { class: "compute-and-hosting", amount: "150.00" },
        { class: "network-fees", amount: "40.00" },
        { class: "maintenance", amount: "80.00" },
        { class: "labor", amount: "200.00" },
        { class: "obligations", amount: "760.00" },
      ],
      noCost: { depreciation: "no owned equipment" },
      activityInflow: "2400",
      fullCost: "2130",
      surplus: "270",
      sharedResources: [{ key: "shared inference entitlement", capacity: "100", allocations: [{ member: "member-a", amount: "60" }, { member: "member-b", amount: "40" }] }],
    },
    basis: { "composition-resources": "allocations add up to the capacity; the internal fee is eliminated" },
  });
  ex["case-c/interaction-terms"] = {
    accf: "interaction-terms/1",
    function: "supply and demand",
    ruleSet: { standard: "ERC-8414", version: "1" },
    initiator: "member-a",
    responder: "member-b",
    subject: "Review of a translated contract, 12 pages",
    price: "18.00 USD",
    deadline: T0 + 2 * DAY,
    acceptance: "by an account holding the interaction scope for the responder",
    refusal: "recorded with its ground; a refusal creates no obligation",
  };
  return ex;
}

// ---------------------------------------------------------------------------
// Reference mapping (informative)
// ---------------------------------------------------------------------------

function referenceMapping() {
  const row = (erc, title, fn, supports, boundary, adapter = false) => ({ erc, title, function: fn, supports, boundary, adapter });
  return {
    note: "Informative. The fifteen proposals below are one set of mechanisms that can fill the functions the Baseline Requirements ask for. Another mechanism that meets the same requirement can take the place of any of them. A row says what a record under the proposal supports and what it does not.",
    functions: [
      "identity, authorization and verifiable claims",
      "supply and demand",
      "economic accounting and valuation",
      "discovery and information",
      "confidential computation and disclosure",
      "order",
      "composition",
      "self-maintenance",
    ],
    authorization: "Authorization is a required function of its own. In this mapping it is carried by account, delegation or execution-gating mechanisms of the deployment; none of the fifteen proposals is by itself a source of authorization.",
    proposals: [
      row(8338, "Token-Bound Executable Skills", "supply and demand", "Which skill package, in which version and with which integrity commitment, a unit uses or offers.", "Says nothing about whether the skill can be executed in the unit's current environment."),
      row(8414, "Token-Bound Task Tenders", "supply and demand", "Tasks, acceptance rules, escrowed reward, delivery and settlement: the link between demand, work and income.", "A settled task shows income from one task, not a surplus over a period."),
      row(8419, "Know-Your-Agent (KYA) Framework", "identity, authorization and verifiable claims", "Scheme-based assertions about a subject with evidence, validity, revocation and binding to the current controller.", "An assertion is what its issuer states under its scheme; it grants no permission.", true),
      row(8434, "Agent Identity (AID)", "identity, authorization and verifiable claims", "An identity anchored in an address: its one-to-one binding to a registered agent, liveness inside a window, retirement after which a successor anchor can bind the agent, and the facets its document lists with their provenance and access mode.", "An active identity grants no permission, and a facet is only as good as its provenance."),
      row(8436, "Agent Collective Decision Framework", "order", "Collective decisions under explicit authorization, with procedure, finality and result.", "A decision has effect only through an authorization and an execution path bound to it."),
      row(8444, "Agentic Resource Discovery (ARD) Onchain", "discovery and information", "Discovery, anchoring and publication control of agents, skills, tasks and other resources.", "Being discoverable says nothing about being available or authorized."),
      row(8447, "Swarm AI Framework", "composition", "Group boundary, charter, members, collaboration structure and life cycle.", "A swarm record does not make the swarm complete; the group is assessed on its own boundary."),
      row(8454, "AIFi Unit Framework", "economic accounting and valuation", "An economic object named and bounded as one whole, with observations of its stocks and transfers over a window and valuation receipts produced by identified methods.", "Observations and a valuation do not show a surplus or the ability to pay; a valuation is not income."),
      row(8468, "Agent Safety Framework (ASF)", "order", "Adoption of a pinned safety specification for a subject and a scope, with enforcement locations and interveners.", "Records the adoption and its state; does not show that the arrangement is enforced on every execution path, and is not a source of authorization.", true),
      row(8471, "AI Dispute Resolution Framework (ADRF)", "order", "Admission, evidence method, bounded ruling and procedure for disputes about existing obligations.", "A bound dispute path closes exceptions; it does not show that obligations are met."),
      row(8489, "Agent Information Flow Paradigm", "discovery and information", "Rules of an information channel: roles, observation, provision and redistribution.", "Channel rules do not show what was actually disclosed off chain."),
      row(8490, "Agent Meditation Mechanism", "self-maintenance", "Attributable, versioned self-maintenance records across runtime, memory and skills, tasks and roles, and cognition, with timeliness.", "A record shows that maintenance was registered on time, not that the described maintenance took place.", true),
      row(8501, "Generative Engine Optimization Framework", "discovery and information", "Declarations, observation commitments and profiles of how generative engines represent an object.", "Applies to units whose duties include being found through generative engines; not a condition of completeness for others."),
      row(8506, "AI Inference Token Onchain", "supply and demand", "Specification, metering, authorized consumption and settlement of entitlements to inference supply.", "Fixes no price and no conversion between suppliers; an entitlement held is not a cost covered."),
      row(8525, "FHE Interaction Framework", "confidential computation and disclosure", "Operations computed on encrypted objects by parties that cannot decrypt them, and disclosures of one object to a named audience on valid authority, each recorded with evidence.", "Confidentiality holds only as far as the declared crypto profile and trust conditions; a result computed on encrypted inputs is no more correct than its inputs."),
    ],
    reserved: [
      "an allow and deny list framework for admission to scopes",
    ],
  };
}

// ---------------------------------------------------------------------------
// Vectors
// ---------------------------------------------------------------------------

function interfaceIds() {
  const out = {};
  for (const name of ["IACCFUnits", "IACCFProfiles", "IACCFStatements", "IACCFEvidenceAdapter"]) {
    const path = join(ROOT, "out", `${name}.sol`, `${name}.json`);
    if (!existsSync(path)) throw new Error(`run forge build first: ${relative(ROOT, path)} is missing`);
    const iface = new Interface(JSON.parse(readFileSync(path, "utf8")).abi);
    let id = 0n;
    const selectors = {};
    iface.forEachFunction((fn) => {
      id ^= BigInt(fn.selector);
      selectors[fn.format("sighash")] = fn.selector;
    });
    out[name] = { interfaceId: "0x" + id.toString(16).padStart(8, "0"), selectors };
  }
  return out;
}

const hex = (value) => "0x" + value.toString(16).padStart(64, "0");
const CANONICAL_SAMPLE = { b: [true, null, "x"], a: { z: 1, y: "quote \" backslash \\ tab \t" }, A: "12.50" };

function economicVectors() {
  const base = HEALTHY;
  const without = (object, ...keys) => Object.fromEntries(Object.entries(object).filter(([k]) => !keys.includes(k)));
  const figures = without(base, "activityInflow", "fullCost", "surplus");
  const cases = [
    ["healthy", figures],
    ["automatic renewal on the controller's money", { ...figures, inflows: [{ class: "service-revenue", amount: "400.00", basis: "14 accepted tasks" }, { class: "controller-top-up", amount: "800.00" }], disposable: "900.00" }],
    ["break-even", { ...figures, inflows: [{ class: "service-revenue", amount: "742.50", basis: "25 accepted tasks" }] }],
    ["profit on paper and nothing to pay with", { ...figures, disposable: "50.00", due: "300.00" }],
    ["only the inference bill counted", { ...figures, costs: [{ class: "inference", amount: "410.00" }], noCost: {} }],
    ["income in a self-issued token", { ...figures, inflows: [{ class: "self-issued-token", amount: "5000.00", basis: "priced by the unit" }] }],
    ["work reward without a basis", { ...figures, inflows: [{ class: "service-revenue", amount: "700.00", basis: "24 accepted tasks" }, { class: "work-reward", amount: "60.00" }] }],
    ["no cost at all", { ...figures, inflows: [{ class: "service-revenue", amount: "10.00", basis: "1 accepted task" }], costs: [], noCost: Object.fromEntries(COST_CLASSES.map((c) => [c, "donated capacity, disclosed"])) }],
    ["replenishment at somebody's discretion", { ...figures, replenishment: { executor: "controller-discretion", authorization: "", fundedFrom: "unit" } }],
    ["replenishment by an authorized fiduciary", { ...figures, replenishment: { executor: "fiduciary", authorization: "procurement mandate of 1 September, renewable", fundedFrom: "unit" } }],
    ["group counting an internal fee and a capacity twice", { ...figures, inflows: [{ class: "service-revenue", amount: "600.00", basis: "2 accepted document sets" }, { class: "service-revenue", amount: "300.00", basis: "fee paid by a member", internal: true }], sharedResources: [{ key: "shared inference entitlement", capacity: "100", allocations: [{ member: "member-a", amount: "60" }, { member: "member-b", amount: "60" }] }] }],
    ["figures missing", { denomination: "USD", inflows: base.inflows, costs: base.costs, noCost: base.noCost }],
    ["income not stated", without(figures, "inflows")],
    ["a negative allocation offsetting an excess", { ...figures, sharedResources: [{ key: "shared inference entitlement", capacity: "100", allocations: [{ member: "member-a", amount: "80" }, { member: "member-b", amount: "70" }, { member: "member-c", amount: "-50" }] }] }],
    ["sharing not stated", without(figures, "sharedResources")],
    ["no shared resources, stated", { ...figures, sharedResources: [] }],
  ];
  return cases.map(([name, input]) => ({ name, input, expected: assessEconomic(input) }));
}

function buildVectors(ex) {
  const dA = ex["case-a/descriptor"];
  const unit1 = unitRecord(dA, ex["case-a/manifest"]);
  const unit2 = upgraded(unit1, ex["case-a/manifest-upgraded"]);
  // a rollback commits the first model again: same commitments and root, newer revision
  const unit3 = upgraded(unit2, ex["case-a/manifest"]);
  const pairs1 = unit1.pairs;
  const pairs2 = unit2.pairs;
  const masks = [
    ["one entry", ["economic"]],
    ["two entries", ["execution", "economic"]],
    ["model-bound", ["intelligence", "capability"]],
    ["a scheme with a declared relation", ["scheme:lineage", "protocol", "relation:control"]],
    ["boundary only", ["boundary"]],
    ["control only", ["relation:control"]],
    ["authorization only", ["relation:authorization"]],
    ["boundary, control and authorization", ["economic", "boundary", "relation:control", "relation:authorization"]],
    ["an absent extension entry", ["extension:40", "execution"]],
    ["everything committed", [...Object.keys(ENTRY_INDEX), "boundary", "relation:control", "relation:authorization"]],
  ];
  const view = (u) => ({
    controller: u.controller,
    controlVersion: u.controlVersion,
    authorizationRevision: u.authorizationRevision,
    boundaryVersion: u.boundaryVersion,
    descriptorHash: u.descriptorHash,
  });
  const revisionList = (u) => Object.entries(u.revisions).map(([index, revision]) => ({ index: Number(index), revision })).sort((a, b) => a.index - b.index);
  return {
    "constants.json": {
      manifestDomain: { text: "ACCF manifest root v1", value: MANIFEST_DOMAIN },
      entries: ENTRY_INDEX,
      dependencyBits: { authorization: hex(DEP_AUTHORIZATION), control: hex(DEP_CONTROL), boundary: hex(DEP_BOUNDARY), entryMask: hex(ENTRY_MASK) },
      axes: { infrastructure: 0, protocol: 1, economic: 2 },
      results: { undetermined: 0, satisfied: 1, "not-satisfied": 2, "not-applicable": 3 },
      operatingStates: { none: 0, active: 1, degraded: 2, suspended: 3, maintenance: 4, retired: 5 },
      probeStatus: { undetermined: 0, supported: 1, "not-supported": 2 },
      transitionKinds: { registration: 0, derivation: 1, migration: 2, succession: 3, repair: 4, upgrade: 5, composition: 6, decomposition: 7, "control-change": 8, retirement: 9, suspension: 10, resumption: 11, "boundary-change": 12, firstExtension: 128 },
      scopes: { manifest: 1, state: 2, boundary: 4, derive: 8, succeed: 16, compose: 32, claim: 64, firstApplication: hex(1n << 128n) },
      flags: { conflict: 1, adapterError: 2, stale: 4, revoked: 8, inapplicable: 16, evidenceLapsed: 32, method: 64, probeUndetermined: 128, state: 256, notBaseline: 512, profileDeprecated: 1024, authorizationLapsed: 2048, evidenceUnverified: 4096 },
      adapterCall: { gas: 200000, reserve: 60000, returnBytes: 64, maxValidUntil: 2 ** 48 - 1 },
      membership: { none: 0, member: 1, memberAffected: 2 },
      methods: {
        example: { text: "example assessment method, version 1", value: METHOD },
        adapter8419: { text: "ACCF adapter: ERC-8419 assertion, version 1", value: hashText("ACCF adapter: ERC-8419 assertion, version 1") },
        adapter8468: { text: "ACCF adapter: ERC-8468 binding, version 1", value: hashText("ACCF adapter: ERC-8468 binding, version 1") },
        adapter8490: { text: "ACCF adapter: ERC-8490 maintenance record, version 1", value: hashText("ACCF adapter: ERC-8490 maintenance record, version 1") },
      },
    },
    "baseline.json": {
      version: 1,
      note: "A minimum is what every deployment depends on. A unit's declared relations extend it; a statement depends on the closure of its mask, and meets a minimum, or a profile's own requirement, when that closure covers it.",
      classes: BASELINE.map(([id, axis, key, title, deps]) => ({ id, axis, key, title, dependencies: deps, mask: hex(maskOf(deps)) })),
    },
    "commitments.json": {
      rule: "Commitment of a document or of a manifest entry: keccak256 of the UTF-8 bytes of its RFC 8785 canonical form. A Unit Descriptor is committed without its metadata member.",
      canonical: { document: CANONICAL_SAMPLE, form: canonicalize(CANONICAL_SAMPLE), commitment: commit(CANONICAL_SAMPLE) },
      documents: Object.fromEntries(Object.entries(ex).map(([name, document]) => [name, commit(document)])),
      descriptors: Object.fromEntries(Object.entries(ex).filter(([name]) => name.split("/").pop().startsWith("descriptor")).map(([name, document]) => [name, descriptorCommitment(document)])),
    },
    "manifest.json": {
      subject: { type: "example", typeHash: SUBJECT_TYPE, data: "alpha", dataHex: "0x" + Buffer.from("alpha").toString("hex"), subjectKey: subjectKey(SUBJECT_TYPE, "0x" + Buffer.from("alpha").toString("hex")) },
      unit: view(unit1),
      relations: unit1.relations.map(([index, mask]) => ({ index, mask: hex(mask) })),
      version1: { entries: pairs1.map(([index, commitment]) => ({ index, commitment })), root: manifestRoot(pairs1), revisions: revisionList(unit1) },
      version2: {
        entries: pairs2.map(([index, commitment]) => ({ index, commitment })),
        root: manifestRoot(pairs2),
        changed: pairs2.filter(([i, h]) => pairs1.find((p) => p[0] === i)[1] !== h).map(([i]) => i),
        revisions: revisionList(unit2),
      },
      rollback: {
        note: "Version 3 commits the entries of version 1 again. Its root equals the root of version 1; its digests do not, because the restored entry is at a newer revision.",
        root: manifestRoot(unit3.pairs),
        revisions: revisionList(unit3),
      },
      digests: masks.map(([name, names]) => {
        const mask = maskOf(names);
        return {
          name,
          dependencies: names,
          mask: hex(mask),
          closure: hex(dependencyClosure(mask, unit1.relations)),
          version1: dependencyDigest(mask, pairs1, unit1),
          version2: dependencyDigest(mask, pairs2, unit2),
          version3: dependencyDigest(mask, unit3.pairs, unit3),
        };
      }),
    },
    "economic.json": {
      rule: "activity income minus full cost has to be above zero; missing figures are never read as zero; a negative allocation never offsets another",
      activityClasses: ACTIVITY_CLASSES,
      supportClasses: SUPPORT_CLASSES,
      costClasses: COST_CLASSES,
      cases: economicVectors(),
    },
    "interfaces.json": interfaceIds(),
  };
}

// ---------------------------------------------------------------------------
// Commands
// ---------------------------------------------------------------------------

const write = (path, value) => {
  mkdirSync(dirname(path), { recursive: true });
  writeFileSync(path, JSON.stringify(value, null, 2) + "\n");
};

function listJson(dir, prefix = "") {
  const out = [];
  for (const name of readdirSync(dir).sort()) {
    const full = join(dir, name);
    if (statSync(full).isDirectory()) out.push(...listJson(full, prefix + name + "/"));
    else if (name.endsWith(".json")) out.push([prefix + name.slice(0, -5), full]);
  }
  return out;
}

function cmdExamples() {
  const ex = buildExamples();
  for (const [name, document] of Object.entries(ex)) write(join(EXAMPLES, name + ".json"), document);
  write(join(ASSETS, "reference-mapping.json"), referenceMapping());
  console.log(`wrote ${Object.keys(ex).length} examples and the reference mapping`);
}

function cmdVectors() {
  const vectors = buildVectors(buildExamples());
  for (const [name, value] of Object.entries(vectors)) write(join(VECTORS, name), value);
  console.log(`wrote ${Object.keys(vectors).length} vector files`);
}

const SCHEMA_OF = (name) => {
  if (name === "profile") return "profile";
  if (name === "policy" || name === "policy-sustained") return "policy";
  const leaf = name.split("/").pop();
  if (leaf.startsWith("descriptor")) return "unit-descriptor";
  if (leaf.startsWith("manifest")) return "manifest";
  if (leaf.startsWith("statement")) return "statement";
  if (leaf.startsWith("transition")) return "transition";
  return null;
};

function cmdCheck() {
  const problems = [];
  const ajv = new Ajv2020({ allErrors: true, strict: false });
  const validators = {};
  for (const [name, path] of listJson(SCHEMAS)) validators[name.replace(".schema", "")] = ajv.compile(JSON.parse(readFileSync(path, "utf8")));

  const built = buildExamples();
  const onDisk = Object.fromEntries(listJson(EXAMPLES).map(([name, path]) => [name, JSON.parse(readFileSync(path, "utf8"))]));
  for (const name of Object.keys(built)) if (!(name in onDisk)) problems.push(`example ${name} is missing; run node accf.mjs examples`);
  for (const [name, document] of Object.entries(onDisk)) {
    if (!(name in built)) problems.push(`example ${name} is not produced by this tool`);
    else if (canonicalize(built[name]) !== canonicalize(document)) problems.push(`example ${name} differs from what this tool produces`);
    const schema = SCHEMA_OF(name);
    if (schema) {
      const validate = validators[schema];
      if (!validate) problems.push(`schema ${schema} is missing`);
      else if (!validate(document)) problems.push(`example ${name}: ${ajv.errorsText(validate.errors)}`);
    }
    if (schema === "statement") for (const p of checkEconomicStatement(document)) problems.push(`example ${name}: ${p}`);
    if (schema === "profile") for (const p of checkProfile(document)) problems.push(`example ${name}: ${p}`);
  }
  if (canonicalize(JSON.parse(readFileSync(join(ASSETS, "reference-mapping.json"), "utf8"))) !== canonicalize(referenceMapping())) problems.push("reference-mapping.json differs from what this tool produces");

  const vectors = buildVectors(built);
  for (const [name, value] of Object.entries(vectors)) {
    const path = join(VECTORS, name);
    if (!existsSync(path)) problems.push(`vector file ${name} is missing; run node accf.mjs vectors`);
    else if (canonicalize(JSON.parse(readFileSync(path, "utf8"))) !== canonicalize(value)) problems.push(`vector file ${name} differs from what this tool produces`);
  }

  // The rules that have to hold for the vectors themselves.
  const economic = Object.fromEntries(vectors["economic.json"].cases.map((c) => [c.name, c.expected]));
  const expect = (name, member, value) => {
    if (economic[name][member] !== value) problems.push(`economic case "${name}": ${member} is ${economic[name][member]}, expected ${value}`);
  };
  expect("healthy", "surplusResult", "satisfied");
  expect("healthy", "solvencyResult", "satisfied");
  expect("healthy", "replenishmentResult", "satisfied");
  expect("automatic renewal on the controller's money", "surplusResult", "not-satisfied");
  expect("automatic renewal on the controller's money", "surplusLabel", "cost coverage not achieved");
  expect("break-even", "surplusResult", "not-satisfied");
  expect("break-even", "surplusLabel", "break-even");
  expect("profit on paper and nothing to pay with", "surplusResult", "satisfied");
  expect("profit on paper and nothing to pay with", "solvencyResult", "not-satisfied");
  expect("only the inference bill counted", "surplusResult", "undetermined");
  expect("income in a self-issued token", "surplusResult", "not-satisfied");
  expect("work reward without a basis", "activityInflow", "700");
  expect("no cost at all", "surplusResult", "satisfied");
  expect("replenishment at somebody's discretion", "replenishmentResult", "not-satisfied");
  expect("replenishment by an authorized fiduciary", "replenishmentResult", "satisfied");
  expect("group counting an internal fee and a capacity twice", "activityInflow", "600");
  expect("group counting an internal fee and a capacity twice", "sharingResult", "not-satisfied");
  expect("figures missing", "solvencyResult", "undetermined");
  expect("figures missing", "replenishmentResult", "undetermined");
  expect("figures missing", "sharingResult", "undetermined");
  expect("income not stated", "surplusResult", "undetermined");
  expect("income not stated", "surplusLabel", "income not stated");
  expect("a negative allocation offsetting an excess", "sharingResult", "undetermined");
  expect("sharing not stated", "sharingResult", "undetermined");
  expect("no shared resources, stated", "sharingResult", "satisfied");
  expect("group counting an internal fee and a capacity twice", "sharingResult", "not-satisfied");

  const m = vectors["manifest.json"];
  if (m.version2.changed.join(",") !== String(ENTRY_INDEX.intelligence)) problems.push("the upgraded manifest of case A changes more than the intelligence supply section");
  if (m.rollback.root !== m.version1.root) problems.push("the rollback of case A does not restore the root of version 1");
  for (const d of m.digests) {
    const bound = (BigInt(d.closure) >> BigInt(ENTRY_INDEX.intelligence)) & 1n;
    if ((d.version1 !== d.version2) !== Boolean(bound)) problems.push(`digest "${d.name}" does not follow the intelligence supply section as its closure says`);
    if (bound && (d.version3 === d.version1 || d.version3 === d.version2)) problems.push(`digest "${d.name}" returns to an earlier value after the rollback`);
    if (!bound && d.version3 !== d.version1) problems.push(`digest "${d.name}" moves although its closure does not reach the rolled-back entry`);
  }
  const lineage = m.digests.find((d) => d.name === "a scheme with a declared relation");
  if ((BigInt(lineage.mask) >> BigInt(ENTRY_INDEX.intelligence)) & 1n) problems.push("the relation vector names the intelligence section directly");
  if (lineage.version1 === lineage.version2) problems.push("a declared relation does not carry the model change to the lineage scheme");
  for (const c of vectors["baseline.json"].classes) if (!(BigInt(c.mask) & DEP_BOUNDARY)) problems.push(`Baseline class ${c.id} does not depend on the boundary`);
  const reopened = reaching("intelligence", m.relations.map((r) => [r.index, BigInt(r.mask)]));
  if (reopened.length !== 8) problems.push(`a model change in case A reopens ${reopened.length} requirements, expected 8`);
  for (const [name, document] of Object.entries(built)) {
    if (SCHEMA_OF(name) !== "statement") continue;
    if (document.evidence.some((e) => e.type === "record" && e.dynamic === undefined)) problems.push(`example ${name}: a record reference does not say whether it is dynamic`);
  }
  const weak = structuredClone(built.profile);
  weak.requirements[20].dependencies = weak.requirements[20].dependencies.filter((d) => d !== "intelligence");
  if (!checkProfile(weak).length) problems.push("a profile that omits a minimum dependency passes the profile check");
  const thin = structuredClone(built.profile);
  thin.requirements = thin.requirements.filter((r) => r.baselineClass !== "solvency").map((r, index) => ({ ...r, index }));
  if (!checkProfile(thin).length) problems.push("a profile that leaves a Baseline class out passes the profile check");

  if (problems.length) {
    for (const p of problems) console.log("FAIL " + p);
    process.exit(1);
  }
  console.log(`checks passed: ${Object.keys(onDisk).length} examples, ${Object.keys(validators).length} schemas, ${Object.keys(vectors).length} vector files, ${vectors["economic.json"].cases.length} economic cases`);
}

const [command, argument] = process.argv.slice(2);
if (command === "id") console.log(commit(JSON.parse(readFileSync(argument, "utf8"))));
else if (command === "examples") cmdExamples();
else if (command === "vectors") cmdVectors();
else if (command === "check") cmdCheck();
else {
  console.log("usage: node accf.mjs id <document.json> | examples | vectors | check");
  process.exit(command ? 1 : 0);
}
