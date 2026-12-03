# Changelog

## 0.1.6 (2026-12-03)

Editorial revision: the informative mapping of the Rationale takes in three proposals published since the first package, which it had reserved places for or did not yet name.

- ERC-8434, Agent Identity (AID), under identity, authorization and verifiable claims: an identity anchored in an address, with its binding to a registered agent, liveness, retirement and successor, and facets with their provenance and access mode. Not an authority to act.
- ERC-8454, AIFi Unit Framework, under a new function, economic accounting and valuation: an economic object bounded as one whole, with observations of its stocks and transfers over a window and valuation receipts. Not a surplus and not an ability to pay.
- ERC-8525, FHE Interaction Framework, under a new function, confidential computation and disclosure: operations on encrypted objects by parties that cannot decrypt them, and disclosures to named audiences on valid authority. Confidentiality only as far as its declared profile and trust conditions.

The mapping now names fifteen published proposals (`reference-mapping.json` follows); the place reserved for an allow and deny list framework for admission to scopes stays reserved until such a proposal is published. The Specification, the contracts, the interface identifiers, the schemas and the vectors are unchanged, and so is the Sepolia evidence of 0.1.5. 139 tests.

## 0.1.5 (2026-12-02)

Review revision, from post 12 of the discussion topic: a window limit bounds how long ago an observation window ended, not how long it lasted, so a statement about one favourable hour that ended yesterday passed it.

Change

- A window limit MAY also set a **minimum duration**: for the requirements it names, a statement counts only if its observation window lasted at least that long. A limit sets a maximum age, a minimum duration or both. Where several limits name a requirement, the smallest maximum age and the largest minimum duration apply.
- A window that does not meet the limit, too old or too short, is flagged `WINDOW`, a new flag (`1 << 13`). The age of the window, flagged `STALE` in 0.1.4, moves there, so that `STALE` again means only that a statement expired or is older than the policy accepts.
- `WindowLimit` gains `minDuration`. Registration refuses a limit with neither bound.
- The entries of the policy document's `windowLimits` take `maxAge`, `minDuration` or both. A second example policy, `policy-sustained.json`, asks for a window of class 21 that ended within 30 days and lasted at least 90 days.

Also

- Sections 9.1, 9.2, 9.4 and 5.5, the Rationale and Security Considerations. Section 9.1 says what a duration cannot catch, a window put together from favourable pieces, and that this is a matter of the method (class 20), which a policy can restrict.
- Thing that must not happen 23 now covers a window that lasted less than the policy accepts; its test checks a recent hour against a minimum of 90 days. A new test of the statement registry checks that the largest minimum duration applies and that a duration without a maximum age accepts a window that ended long ago.

Numbers: 138 tests. `registerPolicy` takes the new `WindowLimit`, so the ERC-165 identifier of `IACCFStatements` is now `0x2702b483`; the other identifiers are unchanged. The unit registry and the grant and manifest libraries are unchanged; the statement registry is 16,109 bytes.

Evidence: the three worked cases ran on Sepolia with the code of this version, 58 transactions, all successful, on new contracts. The policy of the run keeps the 90-day maximum age on class 21 and sets no minimum duration, since the derived unit of case B is assessed on its own period, which in the run lasts minutes. The run also registers the sustained policy of the example; read back from the chain, the units that are cell-complete under the run's policy are not complete under it, for class 21 alone, flagged `WINDOW`. See `docs/sepolia-evidence.md`; the run of 0.1.4 is recorded in `docs/sepolia-evidence-0.1.4.md` and `deployments/sepolia/v0.1.4/`, the earlier ones as before. The worked cases were also rehearsed on a fresh local chain, 72 transactions.

Added after post 18 of the discussion topic, without a change to the specification or the contracts: a test that a limit with only a minimum duration does not take part in choosing the smallest maximum age, with the two limits listed in either order. The selection already skipped such limits; the test fails against the selection of 0.1.4, which a duration-only limit would have reset. 139 tests.

## 0.1.4 (2026-12-02)

Review revision, from post 7 of the discussion topic: the maximum age of a policy runs from a statement's issuance, so a statement issued today about a period that ended long ago passes it.

Change

- A policy MAY set **window limits**: for requirements it names, the longest time since the end of a statement's observation window that it accepts. For those requirements, a statement whose window ended longer ago does not count and is flagged `STALE`; for the other requirements it covers, it still counts. Where several limits name a requirement, the smallest applies. The maximum age measured from issuance stays, and both apply. No default is set.
- `PolicyInput` and `Policy` gain `windowLimits`, a list of `WindowLimit { requirements, maxAge }`. Registration refuses a limit that names no requirement, names a requirement the profile does not have, or has no bound, and more than eight limits.
- The policy document gains `windowLimits`, with requirements named by their index in the profile. The example policy and the policy of the worked cases limit the window of the surplus requirement, Class 21, to 90 days.

Also

- Section 9.1 states the rule, section 9.2 applies it per requirement, section 9.4 extends `STALE`, section 5.5 refers to it, and the Rationale and Security Considerations say why it is set per requirement and when to use it.
- Thing that must not happen 23 added, with a test; two tests of the statement registry cover several limits on one requirement and malformed limits.

Editorial, from the review in the pull request (three blocking suggestions): normative keywords appear only in the Specification.

- The Rationale's "a deployment may use others" and the advice to deployers in "Self-replication and control" are now in lowercase, as suggested.
- The two requirements on consumers in "A label is not a state and not an authorization" are meant to bind, so they moved into section 9.1 in capitals: a consumer MUST read the derived view under its own policy at the time it relies on the state of a unit, and MUST check authorization separately on its own execution path. Security Considerations refers to section 9.1.

Numbers: 137 tests. `registerPolicy` takes the new `PolicyInput`, so the ERC-165 identifier of `IACCFStatements` is now `0x28e2abe3`; the other identifiers are unchanged. The unit registry and the grant and manifest libraries are unchanged.

Evidence: the three worked cases ran on Sepolia with the code of this version, 57 transactions, all successful, on new contracts; the policy of the run limits the window of class 21 to 90 days, as read back from the chain. The reference registries, their records and the manifest and grant libraries were reused. See `docs/sepolia-evidence.md`; the earlier runs stay recorded in `docs/sepolia-evidence-0.1.3.md`, `docs/sepolia-evidence-0.1.2.md`, `docs/sepolia-evidence-0.1.1.md` and under `deployments/sepolia/`. The worked cases were also rehearsed on a fresh local chain, 71 transactions.

## 0.1.3 (2026-12-01)

Review revision, from the first external review in the discussion topic (post 4): a grant that expired without being revoked kept lapsing statements made after it.

Fix

- A statement lapses only when a grant in force at its issuance has expired since. A statement whose dependencies include the authorization configuration records the authorization expiry at its issuance (`Statement.authorizationExpiry`, a new field) and stops applying when that expiry passes; a grant that had expired before it was issued does not affect it. The classification no longer reads the unit's expiry, which in 0.1.2 stayed at the expiry of an expired, unrevoked grant and lapsed every later statement until the controller revoked it.
- The authorization expiry read from `unitOf` is the earliest expiry among the grants in force when it is read: a grant that expires stops counting without any transaction.
- Grants that have expired leave the grants in force at the next change of the authorization configuration, so they no longer hold one of the sixteen places and cannot block a new operator with `TooManyOperators`.
- The grant checks of `isAuthorized` and of the registry's own authorization moved into `ACCFGrantLib` with the expiry computation, which keeps the unit registry within the contract size limit (24,439 bytes).

Also

- Things that must not happen 21 and 22 added to the specification, with a test each; both tests fail on 0.1.2.
- Sections 7.2, 8.1, 8.3 and 9.4 and the type comments state the rule; `IACCFUnits.setOperator` says that expired grants leave the grants in force.

Numbers: 134 tests; interface identifiers unchanged.

Evidence: the three worked cases ran on Sepolia with the code of this version, 58 transactions, all successful, on new contracts; the reference registries, their records and the manifest library were reused. See `docs/sepolia-evidence.md`; the earlier runs stay recorded in `docs/sepolia-evidence-0.1.2.md`, `docs/sepolia-evidence-0.1.1.md` and `deployments/sepolia/v0.1.2/`, `deployments/sepolia/v0.1.1/`.

## 0.1.2 (2026-11-29)

Number assigned: ERC-8523. The specification is `ERCS/erc-8523.md` and its assets are in `assets/erc-8523/`; the discussion topic is "ERC-8523: AI Cell Completeness Framework (ACCF)". Review revision: the model of 0.1.1 is unchanged; three implementation issues are fixed and two open questions are answered.

Fixes

- The authorization expiry is the earliest expiry among the grants in force. It is recomputed at every grant, renewal and revocation, so a renewal or a revocation removes the expiry it replaces and keeps the earlier expiry of any other grant in force. A grant whose expiry has passed is refused (`InvalidExpiry`). The grants in force are bounded at sixteen per unit (`TooManyOperators`) and kept in a linked library, `ACCFGrantLib`. A control change clears them and the expiry.
- The authorization-lapse check uses the closure of the statement's mask, so a statement that reaches the authorization configuration through a declared relation lapses with the grant.
- A snapshot keeps a unit from being cell-complete only where the result rests on it: the overall result has to be satisfied both with every snapshot at its reported result and with every snapshot counted as undetermined. A snapshot the conflict rule passes over decides nothing; a snapshot that is the only support of a requirement still leaves the unit not current. `EVIDENCE_UNVERIFIED` still reports every snapshot consulted.

Open questions answered

- Class 22 (ability to meet obligations) depends on the authorization configuration. Eight classes now do: 6, 12, 16, 17, 18, 19, 22 and 23. Baseline version stays 1.
- A profile may require dependencies beyond a Baseline minimum with the existing `Requirement.dependencies`. Issuance checks the closure of the statement's mask against the requirement's mask, so a requirement is met directly or through a declared relation.

Also

- Things that must not happen 17 to 20 added to the specification, with a test each; item 10 covers dependencies a profile adds.
- The statement registry's comment on an evaluation without enough gas, and row C of the decision log, corrected.
- The evidence run reuses the records an earlier run left in reused reference registries.
- `discussions-to` follows the renamed topic.

Numbers: 132 tests; the unit registry is 24,373 bytes and links `ACCFManifestLib` and `ACCFGrantLib`.

Evidence: the three worked cases ran on Sepolia with the code of this version, 58 transactions, all successful, on new contracts; the reference registries, their records and the manifest library of the 0.1.1 run were reused. See `docs/sepolia-evidence.md`; the 0.1.1 run stays recorded in `docs/sepolia-evidence-0.1.1.md` and `deployments/sepolia/v0.1.1/`.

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

Evidence: the three worked cases ran on Sepolia with the code of this version, 70 transactions, all successful; see `docs/sepolia-evidence-0.1.1.md`.

## 0.1.0 (2026-11-28)

First package.

- Specification `ERCS/erc-9999.md` (placeholder number), requiring ERC-165 and ERC-6372.
- Reference implementation: `ACCFUnitRegistry`, `ACCFProfileRegistry` with the Baseline class table (version 1, twenty-seven classes), `ACCFStatementRegistry` with evaluation policies and the derived view; adapters for ERC-8419, ERC-8468 and ERC-8490; an example consumer, `ACCFInteractionGate`.
- 113 Foundry tests in seven suites: the three worked cases, the ten things that must not happen, the adapters against the reference registries of the three ERCs, and vectors replayed from a second implementation.
- JSON Schemas for the six documents, twenty-two example documents, six vector files, and an informative mapping of twelve published ERCs.
- `tools/accf.mjs`: commitments, schema checks, the economic rules of section 5.5 and vector generation.
- Evidence run in eight phases, rehearsed on a local chain (65 transactions).
- Filing package for `ethereum/ERCs` (50 files), discussion post draft, filing and Sepolia runbooks.
