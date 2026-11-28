# Decision log

Decisions taken before the first package, and the defaults the first package had to choose where the decisions left room. The second list is what a reviewer should look at first.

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
| D | Entries are compared by commitment, boundary and control by version | Section 4.5 | A rollback then restores what was stated about the restored configuration; a boundary or control relation never returns to an earlier one |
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
