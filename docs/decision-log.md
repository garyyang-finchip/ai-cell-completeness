# Decision log

Decisions taken before the first package, the defaults the first package had to choose where the decisions left room, and the review rulings on those defaults that version 0.1.1 applies.

## Decided

| # | Decision |
| --- | --- |
| 1 | Name: AI Cell Completeness Framework, ACCF. AI unit: what is described and assessed. AI Cell: a unit that is cell-complete. AI cellular automaton: the system of cells and their rules; descriptive only. |
| 2 | The state is conjunctive, relative to a profile, perishable and derived. No combined score; measured quantities may support single requirements. A unit can be registered without being complete. Conformance of an implementation, result, validity of a record and operating state are reported apart. A profile cannot weaken the Baseline. |
| 3 | Five objects: Unit Descriptor (on chain: the Cell Record), Manifest, Profile, Statement, Transition Record. The manifest is a first-class object in separately committed entries; it describes what rebuilding needs under stated objectives and preconditions, and does not by itself establish that rebuilding works. |
| 4 | Infrastructure: five functional domains, plus control and authorization credentials as a requirement that cuts across them. Being replaceable is described, not required of every dependency. Embodied profiles may add substantive requirements. |
| 5 | The Baseline is stated in functions and is normative. The mapping of twelve published ERCs is informative. `requires` lists actual dependencies: ERC-165 and ERC-6372. A shared rule set does not by itself establish that two units can interact. |
| 6 | Economic: income from activity strictly above full cost, together with the ability to meet obligations and an executable replenishment path. A fiduciary may execute replenishment with the unit's own income. Self-sustenance, payment autonomy and supply control are described apart and are not grades. |
| 7 | No conclusion passes through a transition; what a change does not affect stays usable. Derivation, migration and succession are three operations. A control change is a transition of its own; it also changes the boundary when resources, duties or accounting move. |
| 8 | A group is a unit, assessed on its own boundary. Composition is recursive. A member's affected conditions are assessed again when the membership changes its resources, permissions, duties or key dependencies. |
| 9 | Seventh invariant: key operations have a verifiable authorization and are attributable; exception handling and continuation of obligations are stated; no transition leaves a commitment without a bearer. No mandatory single controller, no mandatory set of derivation limits, no mandatory public lineage; declared limits are enforced, including limits on totals. |
| 10 | Statements are objects of their own. Evidence of other registries is referred to through adapters with a stated proposition. First package: adapters for ERC-8419, ERC-8468 and ERC-8490; three worked cases; the list of things that must not happen. |
| 11 | One tier: a unit that is cell-complete is an AI Cell. The four lifecycle capabilities are requirements inside the three axes, tied by a common scheme. |
| 12 | A capability is supported when its mechanism is present and an authorization for it is reachable; whether an operation is permitted now and whether the unit is ready now are separate questions. |
| 13 | Minimum requirements per axis as in the class table. |
| 14 | Authorization is a required function of its own, met by account, delegation or execution-gating mechanisms. |
| 15 | "Candidate" and "provisioned" are display words for derived views, not stored states. |
| 16 | The design memo and the first package are delivered together. |

## Defaults chosen by the first package

| # | Default | Where | Why |
| --- | --- | --- | --- |
| A | The manifest has four scheme entries (indices 8 to 11) besides the eight sections | Section 4.3 | The common scheme reference of decision 11 needs something every part of a capability can depend on; an entry makes the three statements of a capability be about one scheme in one version through the ordinary dependency digest |
| B | Twenty-seven Baseline classes: 10, 9 and 8 per axis, the last four of each being the capability parts | Section 5.2 | Decision 13 fixes the content; the split into classes and the numbering are this package's |
| C | The minimum dependency mask of each class | Section 5.2 | Decision 3 asks for minimums fixed by rule. The masks are a first proposal; each is a claim about what an assessment of the class cannot ignore |
| D | Entries are compared by commitment, boundary and control by version | Section 4.5 | A rollback then restores what was stated about the restored configuration; a boundary or control relation never returns to an earlier one. Revised in 0.1.1, see below |
| E | A statement has four results, the derived view three | Sections 8.1, 9.2 | "Not applicable" is needed for conditional requirements and refused for all others |
| F | A statement about a derived unit cannot have a window that begins before the derivation; enforced by the registry | Section 8.2 | Makes "the child does not inherit the parent's record" a rule a contract checks |
| G | Exclusive claims: accounts by the account's own call after approval, other resources by declaration | Section 7.3 | An account can consent on chain; other resources cannot |
| H | Composition rank, fixed at registration, a member's below its group's | Section 7.4 | Acyclic membership with one comparison; a unit that later hosts members registers a group unit |
| I | Operating state is accepted or not by the consumer's policy | Section 9.1 | Keeps results and operating state apart, as decided, and lets a consumer accept a degraded unit if it wants |
| J | Three mixing modes and three conflict rules | Section 9.2 | The decisions ask for reproducible policies; these are the modes the first package implements |
| K | Retirement is refused while the unit has members, memberships or claims | Section 7.4 | The registry-level form of "no commitment without a bearer" |
| L | The reference registries track only the derivation authority that flows down a lineage | Reference Implementation | Independent authority from another authorizer is a separate source and is not modelled |
| M | The economic rules run in the tool, on figures in documents; no figure is on chain | Section 5.5, `tools/accf.mjs` | Figures are private and selectively disclosed; the registry carries the assessor's conclusion and its commitment |
| N | Bounds: 256 requirements per profile, 8 evidence references per statement, 16 assessors and 16 methods per policy | Reference Implementation | Bounded cost of the derived view |

## Review of the first package (applied in 0.1.1)

The framework was kept. Four implementation issues were fixed, and each default above received a ruling.

### Implementation fixes

| # | Issue | Fix |
| --- | --- | --- |
| 1 | A statement was recorded against whatever state the unit had when it was mined | The statement carries the digest its assessor assessed; issuance is refused when the current digest for its dependencies differs. Only its own dependencies are compared |
| 2 | An operator with the scope of a transition's kind could make changes that kind does not need | The authorization covers every change: manifest scope for entries and relations, state scope for the operating state, boundary scope for a descriptor. Retirement and extension kinds stay with the controller |
| 3 | A member's declaration that a membership affects it was read only at the call that ended the membership | The declaration is kept with the membership; ending it by either side applies it; the member can change it, which reopens its conclusions |
| 4 | Changes of operators, approvals and recovery rule did not reach conclusions about permissions; approvals outlived control changes; grant expiry was not checked by time | Authorization revision and dependency bit apart from the control version; the earliest grant expiry recorded and checked; approvals bound to the control version |

### Rulings on the defaults

| # | Ruling | Applied as |
| --- | --- | --- |
| A | Approved | The scheme entries add no fourth completeness; a scheme commitment is not a proof of feasibility; what a scheme relies on is declared as a relation or in the statement's mask |
| B | Approved as Baseline version 1 | The twenty-seven classes keep their numbering and semantics |
| C | Method approved, table revised | Every class depends on the boundary; seven classes depend on the authorization configuration; the dependencies of a statement are the Baseline minimum, what the assessor adds and the unit's declared relations, closed. The eight requirements Case A reopens are a result of that case, not a rule |
| D | Revised | No automatic revival on rollback: every entry has a revision, and a rollback advances it. Static evidence may be reused by an assessor's reconfirmation |
| E | Approved | Unchanged |
| F | Approved | A group's statements may cite statements about members or components as evidence |
| G | Approved with conditions | Unused approvals lapse with a control change; uniqueness of a claim is stated for one registry and one key |
| H | Approved as a method | Acyclic membership is the invariant; rank is the reference implementation's way to keep it, with at most 255 levels for a `uint8` rank |
| I | Approved | Accepting a degraded, suspended or maintenance state is not readiness; a retired unit is never accepted |
| J | Approved | A relying party fixes its policy before it reads a view |
| K | Approved as a structural check | Obligations held off chain move only as far as the succession record and the successor's statements give evidence |
| L | Approved as the scope of the first package | Unchanged |
| M | Architecture approved, tool fixed | Negative allocations never offset an excess; missing income is not zero; missing sharing data is not satisfied |
| N | Approved with conditions | Adapter calls: fixed gas allowance, fixed-size answer, range checks, adapter error; an evaluation without enough gas reverts |

Further: dynamic evidence that is not read gives a labelled snapshot and never the state; the evaluation receipt replaces the earlier context digest; the self-replication paragraph treats limits as dimensions chosen in proportion to profile, duties and consequences, requires an intervention path that can be carried out and is accountable without fixing who holds it, and names human approval as one mechanism a high-consequence profile may require.

## Review of 0.1.1 (applied in 0.1.2)

The model of 0.1.1 was accepted. Three implementation issues were fixed and two open questions were settled. The number ERC-8523 was assigned in the same period; the files were renumbered and nothing that depends on the documents changed.

### Implementation fixes

| # | Issue | Fix |
| --- | --- | --- |
| R1 | The authorization expiry was a running minimum over every grant ever made under a control version. A renewal or a revocation could not move it, so a unit assessed again after renewing a grant still lapsed at the old expiry | The expiry is the earliest among the grants in force, recomputed at every grant, renewal and revocation. A grant whose expiry has passed cannot be made. The grants in force are bounded at sixteen per unit and kept in a linked library, `ACCFGrantLib`, to stay within the contract size limit |
| R2 | The lapse check read the authorization bit of a statement's own mask, so a statement that reached the authorization configuration through a declared relation survived the expiry | The check uses the closure, like every other dependency check |
| R3 | One snapshot anywhere among the statements consulted kept a unit from being cell-complete, including a snapshot the policy's conflict rule passed over | A unit is cell-complete when the overall result is satisfied both with every snapshot at its reported result and with every snapshot counted as undetermined. A snapshot that is the only support still leaves the unit not current; the flag still reports every snapshot consulted |

### Open questions

| # | Question | Answer | Applied as |
| --- | --- | --- | --- |
| O1 | Should class 22, the ability to meet obligations, depend on the authorization configuration? | Yes | The resources that can meet an obligation are those the authorized parties can use. Eight classes now depend on the authorization configuration: 6, 12, 16, 17, 18, 19, 22 and 23. Baseline version stays 1 |
| O2 | May a profile require dependencies beyond the Baseline minimum, met directly or through declared relations? | Yes | The existing `Requirement.dependencies` carries them. Issuance checks the closure of the statement's mask against the requirement's mask, so a relation an entry declares meets the requirement |

## Review in the discussion topic (applied in 0.1.3)

The first external review, post 4 of the topic, found that the fix R1 of 0.1.2 was incomplete.

| # | Issue | Fix |
| --- | --- | --- |
| E1 | A grant that expired without being revoked stayed among the grants in force, so the unit's authorization expiry stayed in the past. The classification compared that expiry with the time of the evaluation, not with the statement's issuance, so every statement whose closure reached the authorization configuration lapsed, including statements made after the grant expired, until the controller revoked it. Sixteen expired grants also blocked a new operator | A statement lapses only when a grant in force at its issuance has expired since: it records the authorization expiry at its issuance and is checked against that. The expiry read from the unit is computed over the grants in force when it is read. Expired grants leave the grants in force at the next change of the authorization configuration |

Counterexamples considered: a statement whose closure relies on a grant that expired before its issuance. Such a grant was not in force when the assessor assessed the unit, so it was not part of the authorization the statement relied on; while the statement applies, the authorization revision is unchanged, so the grants it was issued against are the ones still recorded. No counterexample was found, and the reviewer's rule was adopted as proposed.

## Review in the discussion topic (applied in 0.1.4)

Post 7 of the topic found that a policy could not bound the age of what a statement reports.

| # | Issue | Change |
| --- | --- | --- |
| E2 | The maximum age of a policy runs from the statement's issuance. Issuance accepts any observation window that has ended, so a statement issued today about a quarter that ended six months ago passed a 30-day maximum age, and no policy could refuse it on that ground | Window limits: a policy names requirements and a bound on the time since the end of the observation window; for those requirements an older window does not count and is flagged `STALE`. Set per requirement, since one statement may cover requirements that age differently, such as the stated accounting method of class 20 and the surplus of class 21 over the same window. No default |

Alternatives considered: a bound on the observation window at issuance, which would refuse statements about past periods that are true and useful to a consumer that asks for less; a single bound per policy, which would force a consumer to choose between the bound it wants for a surplus and the one it wants for health over recent operation; a bound per axis, which cannot tell class 20 from class 21. The reviewer's proposal, a separate age for class 21 measured from the end of the window, is the case the per-requirement limit was built around.

Post 8 of the topic proposed an external verification profile under ERC-8404 that would recompute the derived view off chain under a pinned policy, as an answer to question 7 of the first post. It is a discussion item and needs no change to the draft: the policy is immutable, the inputs of a view are named in section 9.2 and the receipt of section 9.3 commits to them, and the draft takes no dependency on another proposal.

## Review in the discussion topic (applied in 0.1.5)

Post 12 of the topic asked whether a consumer can require a minimum observation duration for class 21, since an assessor could report a recent profitable hour and leave out the losses around it.

| # | Issue | Change |
| --- | --- | --- |
| E3 | A window limit bounds how long ago the window ended, not how long it lasted, so a statement about one favourable hour that ended yesterday passed it | A window limit may also set a minimum duration of the window; for the requirements it names, a shorter window does not count. Where several limits name a requirement, the largest minimum duration applies. A window that does not meet a limit, too old or too short, is flagged `WINDOW`, a new flag; `STALE` again means the age of the statement only |

Alternatives considered: a minimum duration per policy, which cannot tell the window of class 21 from the others; a minimum duration enforced at issuance, which would refuse true statements about short periods to every consumer; requiring windows to cover whole accounting periods, which the registry cannot check and which belongs to the method of class 20. Selection from pieces of favourable periods, and income booked into the window from outside it, are left to the method, which a policy can restrict to methods that fix the window to whole accounting periods.

Post 18 asked whether a limit with a minimum duration and no maximum age, stored with a maximum age of 0, resets the smallest maximum age when it is listed after another limit on the same requirement, as the selection of 0.1.4 would. The selection of 0.1.5 takes a maximum age only when it is not zero, so it does not; a test now checks the two limits in either order.

Post 13 of the topic reports a replay of the 0.1.4 filing head under the external verification profile proposed in post 8. It is a discussion item and needs no change to the draft. The minimum duration of 0.1.5 changes the policy configuration and adds one flag, which the profile would follow when it moves its pin.

## Informative mapping completed (applied in 0.1.6)

Three of the proposals the first package could not yet name have been published: ERC-8434 (Agent Identity), ERC-8454 (AIFi Unit Framework) and ERC-8525 (FHE Interaction Framework). Each is added to the informative mapping with what a record under it supports and what it does not. ERC-8454 fills the place reserved for an economic unit framework and ERC-8434 the place reserved for an agent identity profile; ERC-8525 has no reserved place, and is listed under confidential computation and disclosure, a mechanism for the selective disclosure the Security Considerations describe. Two functions are new in the mapping, economic accounting and valuation and confidential computation and disclosure; the Baseline is unchanged. The place reserved for an allow and deny list framework stays reserved until one is published.

## Review in the pull request (applied in 0.1.4)

An editor's review of the pull request asked that normative keywords appear only in the Specification.

| # | Place | Applied as |
| --- | --- | --- |
| P1 | Rationale, the reference mapping: "a deployment MAY use others" | Lowercase, as suggested; the mapping is informative |
| P2 | Security Considerations, "A label is not a state and not an authorization": two requirements on consumers | Meant to bind, so moved into section 9.1 in capitals; the Security Considerations refer to section 9.1 |
| P3 | Security Considerations, "Self-replication and control": three recommendations to deployers and one on profiles | Lowercase, as suggested; they are advice, and the binding rules for derivation are in section 7.4 |
