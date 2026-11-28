# AI Cell Completeness Framework (ACCF)

Draft ERC. An AI unit, which may be an agent, a robot or another independently acting AI system, is **cell-complete** when, under a declared boundary, declared duties, a committed configuration, a named profile and at a stated time, it meets infrastructure, protocol and economic requirements together, including the conditions of four lifecycle capabilities: derivation, migration and succession; interaction; repair and upgrade; composition. A unit in that state is an **AI Cell**.

The state is never stored. A consumer derives it, under its own stated policy, from attributable statements that expire, can be revoked, and stop applying when the part of the unit they depend on changes. A derived unit, a successor, an upgraded unit and a group each establish the state on their own record.

- Specification: [ERCS/erc-9999.md](ERCS/erc-9999.md) (placeholder number until one is assigned)
- Discussion: to be opened on Ethereum Magicians ([draft of the first post](docs/magicians-post.md))
- Pull request to `ethereum/ERCs`: to be opened ([steps](docs/filing-runbook.md))

## What is here

| Path | Content |
| --- | --- |
| `ERCS/erc-9999.md` | The specification |
| `assets/erc-9999/contracts/` | Reference implementation: unit, profile and statement registries, the Baseline class table, three evidence adapters, an example consumer |
| `assets/erc-9999/contracts/interfaces/` | Types and the four interfaces, quoted in the specification as they are |
| `assets/erc-9999/schemas/` | JSON Schemas of the documents |
| `assets/erc-9999/examples/` | Documents of the three worked cases |
| `assets/erc-9999/vectors/` | Vectors computed outside Solidity and replayed against the contracts |
| `assets/erc-9999/reference-mapping.json` | Informative mapping of twelve published ERCs to the functions the Baseline asks for |
| `test/` | 113 Foundry tests in seven suites |
| `test/vendor/` | Reference registries of ERC-8419, ERC-8468 and ERC-8490, unchanged, for the adapter tests |
| `script/`, `scripts/` | Evidence run, setup, filing-package generator |
| `tools/` | Document commitments, schema checks, the economic rules, vector generation |
| `ercs-pr-package/` | Exactly what is filed with `ethereum/ERCs` |
| `docs/` | Discussion post, filing and Sepolia runbooks, decision log |

## The five objects

| Object | Role |
| --- | --- |
| Unit Descriptor | Who the unit is, what it answers for, how it is controlled |
| Cell Manifest | Configuration, state materials, dependencies and authorizations, in twelve separately committed entries (eight sections, four capability schemes) plus extensions |
| Completeness Profile | The requirements. A profile that claims the Baseline Requirements implements all twenty-seven Baseline classes without weakening any |
| Completeness Statement | An assessor's conclusion about requirements of one axis, with coverage, dependencies, method, window, validity and evidence |
| Transition Record | What changed, on whose authorization, and how obligations continue |

## Run it

```sh
bash scripts/setup.sh                      # fetches forge-std
forge test                                 # 113 tests

cd tools && npm ci && cd ..
forge build && node tools/accf.mjs check   # examples against schemas, vectors and the economic rules

python3 scripts/make-filing-package.py --check
```

Foundry 1.5 or later, Node 20 or later and Python 3.10 or later are enough. Scripts are run as `bash scripts/<name>.sh` and `python3 scripts/<name>.py`, so they need no executable bit.

## Tests

| Suite | Tests | What it covers |
| --- | --- | --- |
| `ACCFUnits.t.sol` | 34 | Cell Records, manifest entries and root, dependency digests, transition rules, operators, control change and recovery, exclusive claims, derivation limits, succession, membership |
| `ACCFProfiles.t.sol` | 13 | The Baseline class table, refusal of profiles that leave a class out or weaken one, conditional requirements, profiles without the Baseline |
| `ACCFStatements.t.sol` | 27 | Issuance rules, revocation, expiry, methods, operating states, the conjunction, the three mixing modes and the three conflict rules, policies |
| `ACCFCases.t.sol` | 8 | The three worked cases end to end, including the interaction with a recorded refusal |
| `ACCFNegative.t.sol` | 13 | The ten things that must not happen, one test per group, and two related cases |
| `ACCFAdapters.t.sol` | 12 | The three adapters against the reference registries of the ERCs they read; lapses outside the manifest; adapter failures |
| `ACCFVectors.t.sol` | 6 | Constants, class table, manifest roots, dependency digests and interface identifiers against the vectors |

## Evidence run

`bash scripts/evidence-run.sh <anvil|sepolia>` runs the three worked cases on a network in eight phases and writes `deployments/<network>/evidence.json`. Each phase checks what it expects; the last one reads everything back from the chain and checks it again. The run was rehearsed on a local chain: 65 transactions, about 47 million gas without state-creation pricing. See [docs/sepolia-runbook.md](docs/sepolia-runbook.md).

## Deployments

| Network | Contract | Address |
| --- | --- | --- |
| Sepolia | to be recorded after the evidence run | |

## Licence

[CC0-1.0](LICENSE). The reference implementation has no owner, no upgrade path and no privileged account.
