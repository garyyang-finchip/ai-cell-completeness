# AI Cell Completeness Framework (ACCF)

Draft ERC. An AI unit, which may be an agent, a robot or another independently acting AI system, is **cell-complete** when, under a declared boundary, declared duties, a committed configuration, a named profile and at a stated time, it meets infrastructure, protocol and economic requirements together, including the conditions of four lifecycle capabilities: derivation, migration and succession; interaction; repair and upgrade; composition. A unit in that state is an **AI Cell**.

The state is never stored. A consumer derives it, under its own stated policy, from attributable statements that expire, can be revoked, and stop applying when the part of the unit they depend on changes. A derived unit, a successor, an upgraded unit and a group each establish the state on their own record.

- Specification: [ERCS/erc-9999.md](ERCS/erc-9999.md) (placeholder number until one is assigned), version 0.1.1
- Discussion: [Ethereum Magicians](https://ethereum-magicians.org/t/draft-erc-ai-cell-completeness-framework-accf-a-verifiable-expiring-state-of-ai-units-across-infrastructure-protocol-and-economic-conditions-with-rules-for-how-it-survives-change/30539)
- Pull request: [ethereum/ERCs#2237](https://github.com/ethereum/ERCs/pull/2237), from the branch [garyyang-finchip/ERCs:add-erc-ai-cell-completeness](https://github.com/garyyang-finchip/ERCs/tree/add-erc-ai-cell-completeness) ([steps](docs/filing-runbook.md))
- Changes: [CHANGELOG.md](CHANGELOG.md); decisions and review rulings: [docs/decision-log.md](docs/decision-log.md)

## What is here

| Path | Content |
| --- | --- |
| `ERCS/erc-9999.md` | The specification |
| `assets/erc-9999/contracts/` | Reference implementation: unit, profile and statement registries, the manifest library, the Baseline class table, three evidence adapters, an example consumer |
| `assets/erc-9999/contracts/interfaces/` | Types and the four interfaces, quoted in the specification as they are |
| `assets/erc-9999/schemas/` | JSON Schemas of the documents |
| `assets/erc-9999/examples/` | Documents of the three worked cases |
| `assets/erc-9999/vectors/` | Vectors computed outside Solidity and replayed against the contracts |
| `assets/erc-9999/reference-mapping.json` | Informative mapping of twelve published ERCs to the functions the Baseline asks for |
| `test/` | 126 Foundry tests in seven suites |
| `test/vendor/` | Reference registries of ERC-8419, ERC-8468 and ERC-8490, unchanged, for the adapter tests |
| `script/`, `scripts/` | Evidence run, setup, filing-package generator |
| `tools/` | Document commitments, schema checks, the economic rules, vector generation |
| `ercs-pr-package/` | Exactly what is filed with `ethereum/ERCs` |
| `docs/` | Discussion post and revision reply, filing and Sepolia runbooks, decision log |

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
forge test                                 # 126 tests

cd tools && npm ci && cd ..
forge build && node tools/accf.mjs check   # examples against schemas, vectors and the economic rules

python3 scripts/make-filing-package.py --check
```

Foundry 1.5 or later, Node 20 or later and Python 3.10 or later are enough. Scripts are run as `bash scripts/<name>.sh` and `python3 scripts/<name>.py`, so they need no executable bit.

## Tests

| Suite | Tests | What it covers |
| --- | --- | --- |
| `ACCFUnits.t.sol` | 39 | Cell Records, manifest entries, revisions, declared relations and root, dependency digests, transition rules and the scope of every change, operators, authorization revision and expiry, control change and recovery, account approvals, exclusive claims, derivation limits, succession, membership and its kept declaration |
| `ACCFProfiles.t.sol` | 13 | The Baseline class table, refusal of profiles that leave a class out or weaken one, conditional requirements, profiles without the Baseline |
| `ACCFStatements.t.sol` | 27 | Issuance rules including the expected digest, revocation, expiry, methods, operating states, the conjunction, the three mixing modes and the three conflict rules, policies, the evaluation receipt |
| `ACCFCases.t.sol` | 8 | The three worked cases end to end, including the interaction with a recorded refusal |
| `ACCFNegative.t.sol` | 18 | The sixteen things that must not happen, one test per group, and two related cases |
| `ACCFAdapters.t.sol` | 15 | The three adapters against the reference registries of the ERCs they read; lapses outside the manifest; dynamic and static references; adapter isolation (gas, answer size, range) and independence from the caller's gas |
| `ACCFVectors.t.sol` | 6 | Constants, class table, manifest roots, revisions, closures, dependency digests before and after an upgrade and a rollback, and interface identifiers against the vectors |

## Evidence run

`bash scripts/evidence-run.sh <anvil|sepolia>` runs the three worked cases on a network in eight phases and writes `deployments/<network>/evidence.json`. The script and every phase first check that the endpoint serves the chain the network name stands for. Each phase checks what it expects; the last one reads everything back from the chain and checks it again. Reference registries recorded in `deployments/<network>/references.json` are reused when their code is on the chain. The run of version 0.1.1 was rehearsed on a local chain: 70 transactions, about 59 million gas without state-creation pricing, of which 11 million deploy the reference registries. See [docs/sepolia-runbook.md](docs/sepolia-runbook.md).

## Deployments

| Network | Contract | Address |
| --- | --- | --- |
| Sepolia | ACCFUnitRegistry | `0xC8Db64b999A4577Cbaf62CaD314f12da63456ee4` |
| Sepolia | ACCFProfileRegistry | `0xdB21d8B442b7B08655B16212C6A2b11b1d159960` |
| Sepolia | ACCFStatementRegistry | `0xE16e7054Dcd4914e9675e79f26A1252FEA64Bdb4` |
| Sepolia | ACCFAdapter8419 | `0x3F7130a26cbcDEBD8D7CbfDB4bE7203354b7865f` |
| Sepolia | ACCFAdapter8468 | `0x3EB410D270a2E13611512bbFf87bAE9d3B91e73F` |
| Sepolia | ACCFAdapter8490 | `0xBccb6170E2c111791073F807E8BF42e41D773991` |
| Sepolia | ACCFInteractionGate (example consumer) | `0x568ae0e0dA12417e983563D153A0566C38D96644` |

The evidence run of version 0.1.1 on Sepolia, 70 transactions, all successful, with the state read back at the end: [docs/sepolia-evidence.md](docs/sepolia-evidence.md). The reference registries of ERC-8419, ERC-8468 and ERC-8490 it used are in [deployments/sepolia/references.json](deployments/sepolia/references.json).

## License

[CC0-1.0](LICENSE). The reference implementation has no owner, no upgrade path and no privileged account.
