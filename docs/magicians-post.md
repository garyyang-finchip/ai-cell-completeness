# Ethereum Magicians first post

Category: ERCs

Title:

```text
Draft ERC: AI Cell Completeness Framework (ACCF) - a verifiable, expiring state of AI units across infrastructure, protocol and economic conditions, with rules for how it survives change
```

Once a number is assigned the topic is retitled:

```text
ERC-<N>: AI Cell Completeness Framework (ACCF)
```

Body, everything below the line:

---

This topic is the discussion thread for a draft ERC, **AI Cell Completeness Framework (ACCF)**.

## Summary

ACCF defines when an AI unit, which may be an agent, a robot or another independently acting AI system, is **cell-complete**: under a declared boundary, declared duties, a committed configuration, a named profile and at a stated time, it meets three sets of requirements together.

- **Infrastructure**: it can keep running and be maintained.
- **Protocol**: it can be identified, dealt with under rules and held to its commitments.
- **Economic**: its own activity pays for its existence with a surplus, and it can turn that income into the next period's resources.

The same requirements cover four lifecycle capabilities: derivation, migration and succession; interaction; repair and upgrade; composition into groups. A unit in that state is called an AI Cell.

The state is never stored as a flag. A consumer derives it, under a policy it states beforehand, from attributable statements that expire, can be revoked, and stop applying when the part of the unit they depend on changes.

## Why

Existing proposals each standardize one mechanism an AI unit uses: an identity record, a task market, a safety binding, a dispute path, a maintenance log. None answers what a counterparty wants to know before relying on a unit: is this a whole participant, and is that still true after it changed?

Without a common definition:

- Completeness is claimed by label: a registered identity, an installed protocol stack or a positive balance is presented as if it settled the matter.
- Evidence is assembled from unrelated parts: the parent's income, the child's identity, the stability of a configuration that is no longer running.
- Conclusions outlive what they were about: the model, the controller or the accounts change, and earlier assessments keep being cited.
- Copies multiply what cannot be copied: a derived unit is presented with its parent's balance, capacity or track record.
- A group is taken to be the sum of its members, although nobody can commit the group.
- A definition is hollowed out: the hard conditions are declared not applicable and the name is kept.

## What the draft specifies

- **Five objects.** Unit Descriptor (who the unit is, what it answers for, how it is controlled), Cell Manifest (configuration, state materials, dependencies and authorizations in separately committed entries), Completeness Profile (the requirements), Completeness Statement (an assessor's conclusion with coverage, dependencies, method, window, validity and evidence) and Transition Record (what changed, on whose authorization, and how obligations continue).
- **Baseline Requirements.** Twenty-seven classes of requirement: ten on the infrastructure axis, nine on the protocol axis, eight on the economic axis. They are stated as functions, not as mechanisms. A profile that claims them implements every class and cannot make one conditional or shorten its dependencies; a registry refuses a profile that does.
- **A conjunction, not a score.** The state holds only when all three axes hold. Missing evidence, a failed verification and an adapter error are undetermined; they are neither a pass nor a finding against the unit.
- **Dependencies per requirement.** Each class has a minimum set of manifest entries, plus the boundary and the control relation where relevant, that any statement about it depends on. A statement stops applying exactly when something in its dependencies changes. Replacing the model reopens five requirements and leaves the other twenty-two as they were.
- **Lifecycle capabilities tied by a scheme.** Each capability has one class on each axis, and the three depend on one scheme entry of the manifest, so that a mechanism, an authorization and a budget that belong to different plans do not add up to a capability. Whether a capability is supported, whether an operation is permitted now and whether the unit is ready now are three separate questions.
- **Transitions.** Derivation, migration, succession, repair, upgrade, composition, control change, suspension and retirement, each with what it changes. No conclusion passes through a transition; what the transition does not affect stays usable. A derived unit starts without statements and cannot be assessed on a period before it existed. Exclusive claims on accounts and resources are moved and never duplicated. Declared limits on derivation are enforced, and a budget limit applies to the sum over all children.
- **Consumer policies.** Which assessors and methods are accepted, how fresh statements have to be, whether different assessors may support different axes, and how contradictions are resolved, all stated before the evidence is read. No statement of one assessor overrides a statement of another.
- **Evidence by reference.** A statement can refer to records of other registries through adapters. An adapter supports one stated proposition and nothing wider.
- **Seven invariants**, among them: no axis offsets another; no record gives authority to act; a copy creates no rights, funds or committed capacity; change ends applicability; no transition leaves a commitment without a bearer.

## What it leaves out

Thresholds of quality, rankings and scores; which units a consumer should deal with; one mandatory form of control; prices; proof systems for off-chain facts. Cell completeness is a condition units can aim for and consumers can ask for. It is not an admission rule.

The draft requires ERC-165 and ERC-6372 only. Its Rationale maps twelve published ERCs to the functions the Baseline asks for (ERC-8338, ERC-8414, ERC-8419, ERC-8436, ERC-8444, ERC-8447, ERC-8468, ERC-8471, ERC-8489, ERC-8490, ERC-8501, ERC-8506), as one set of mechanisms among possible others, with what a record under each supports and what it does not.

## Reference implementation

Repository:

https://github.com/garyyang-finchip/ai-cell-completeness

- `ACCFUnitRegistry`, `ACCFProfileRegistry` and `ACCFStatementRegistry`, with no owner, no upgrade path and no privileged account.
- Adapters for ERC-8419 assertions, ERC-8468 safety bindings and ERC-8490 maintenance records, tested against the reference registries of those ERCs.
- 113 Foundry tests: three worked cases end to end, the ten things that must not happen, adapter failures, fuzz tests, and vectors produced by a second implementation outside Solidity and replayed against the contracts.
- JSON Schemas for the six documents, example documents of the worked cases, and the economic rules as executable vectors.

## Questions for feedback

1. **The class table.** Are twenty-seven classes the right floor? Which class is missing, and which should be left to profiles?
2. **Minimum dependencies.** Each class names the least an assessment of it depends on, for example the model and the capability environment for safety constraints. Are these the right minimums?
3. **Rollback.** Manifest entries are compared by commitment, so restoring an earlier configuration restores what was stated about it, inside its validity. Boundary and control are compared by version and never restore. Is that the right split?
4. **Authorization.** The draft makes authorization a required function and fixes no mechanism for it beyond scoped, expiring operator grants on the unit registry. Should a minimal authorization interface be part of the base?
5. **Derivation limits and lineage.** Limits are declared by the authorization in force and then enforced; none is mandatory. Lineage is verifiable and need not be public. Is that the right default for units that can copy themselves?
6. **Surplus over a window.** Class 21 asks for income above full cost over a stated window. How should lumpy or seasonal income be treated without turning the rule into a score?
7. **Cost of the derived view.** Evaluation reads every accepted assessor's latest statement for every requirement. Is a commitment-only variant, evaluated off chain, worth specifying?
8. **Embodied units.** Which additional classes should a first profile for robots contain?

Comments on any part are welcome.
