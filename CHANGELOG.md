# Changelog

## 0.1.1 (2026-11-28)

Review revision. The framework is unchanged; four implementation issues are fixed and the rulings on the defaults of the first package are applied. Tests that had fixed the earlier behavior as correct were rewritten.

Fixes

- Issuance binds the state the assessor assessed: a statement carries an expected digest and is refused when the unit's current digest for its dependencies differs (`StateChanged`). Only the statement's own dependencies are compared.
- A transition needs the scope of every change it makes: the manifest scope for entries and relations, the state scope for a change of operating state, the boundary scope for a new descriptor. Retirement and extension kinds are the controller's only.
- The member's declaration that a membership affects it is kept with the membership. Ending the membership by either side applies it. The member can change it with `setMembershipDependency`, which reopens its boundary-bound conclusions.
- The authorization configuration (operators, account approvals, recovery rule, derivation allowance) has its own revision and dependency bit (253), apart from the controller's identity. `setRecovery` and `setOperator` advance it. The earliest grant expiry is recorded and checked by time (`AUTHORIZATION_LAPSED`). An unused account approval lapses with a control change.

Rulings applied

- Every entry has a revision; every transition that names an entry advances it. A rollback is a new state and revives no conclusion; an assessor may reconfirm static evidence with a new statement.
- Entries may declare relations (`dependsOn`); a statement depends on the closure of its mask. Every Baseline class depends on the boundary; classes 6, 12, 16, 17, 18, 19 and 23 also depend on the authorization configuration. Baseline version stays 1: numbering and semantics are fixed.
- Evidence references are dynamic or static. A policy that does not read dynamic references gets a labelled snapshot (`EVIDENCE_UNVERIFIED`) and never cell-complete.
- Adapter calls are isolated: 200,000 gas, a 64-byte answer, range checks on status and time. An evaluation that cannot give an adapter its allowance reverts, so the result does not depend on the caller's gas.
- The evaluation `context` is replaced by a `receipt` over policy, unit versions, consulted statements and results.
- Rank is stated as the reference implementation's method for the acyclicity invariant (a `uint8` rank allows 255 levels).
- Texts on schemes, readiness and accepted states, policy binding, succession of off-chain obligations, citation of component statements, uniqueness of claims, and the self-replication paragraph revised.
- `tools/accf.mjs`: the new digest; negative allocations never offset an excess; missing income is not zero income; missing sharing data is not satisfied. Descriptor commitments leave out the `metadata` member.
- Evidence run: chain ID checked against the network; statements carry expected digests; reference registries reused when present; measured budgets.
- `discussions-to` points at the Magicians topic.

Numbers: 126 tests; the unit registry is 24,260 bytes and links `ACCFManifestLib`.

Evidence: the three worked cases ran on Sepolia with the code of this version, 70 transactions, all successful; see `docs/sepolia-evidence.md`.

## 0.1.0 (2026-11-28)

First package.

- Specification `ERCS/erc-9999.md` (placeholder number), requiring ERC-165 and ERC-6372.
- Reference implementation: `ACCFUnitRegistry`, `ACCFProfileRegistry` with the Baseline class table (version 1, twenty-seven classes), `ACCFStatementRegistry` with evaluation policies and the derived view; adapters for ERC-8419, ERC-8468 and ERC-8490; an example consumer, `ACCFInteractionGate`.
- 113 Foundry tests in seven suites: the three worked cases, the ten things that must not happen, the adapters against the reference registries of the three ERCs, and vectors replayed from a second implementation.
- JSON Schemas for the six documents, twenty-two example documents, six vector files, and an informative mapping of twelve published ERCs.
- `tools/accf.mjs`: commitments, schema checks, the economic rules of section 5.5 and vector generation.
- Evidence run in eight phases, rehearsed on a local chain (65 transactions).
- Filing package for `ethereum/ERCs` (50 files), discussion post draft, filing and Sepolia runbooks.
