# AI Cell Completeness Framework (ACCF)

ERC-8523, draft. An AI unit, which may be an agent, a robot or another independently acting AI system, is **cell-complete** when, under a declared boundary, declared duties, a committed configuration, a named profile and at a stated time, it meets infrastructure, protocol and economic requirements together, including the conditions of four lifecycle capabilities: derivation, migration and succession; interaction; repair and upgrade; composition. A unit in that state is an **AI Cell**.

The state is never stored. A consumer derives it, under its own stated policy, from attributable statements that expire, can be revoked, and stop applying when the part of the unit they depend on changes. A derived unit, a successor, an upgraded unit and a group each establish the state on their own record.

- Specification: [ERCS/erc-8523.md](ERCS/erc-8523.md), version 0.1.6
- Discussion: [Ethereum Magicians](https://ethereum-magicians.org/t/erc-8523-ai-cell-completeness-framework-accf/30539)
- Pull request: [ethereum/ERCs#2237](https://github.com/ethereum/ERCs/pull/2237), from the branch [garyyang-finchip/ERCs:add-erc-ai-cell-completeness](https://github.com/garyyang-finchip/ERCs/tree/add-erc-ai-cell-completeness) ([steps](docs/filing-runbook.md))
- Changes: [CHANGELOG.md](CHANGELOG.md); decisions and review rulings: [docs/decision-log.md](docs/decision-log.md)

## What is here

| Path | Content |
| --- | --- |
| `ERCS/erc-8523.md` | The specification |
| `assets/erc-8523/contracts/` | Reference implementation: unit, profile and statement registries, the manifest and grant libraries, the Baseline class table, three evidence adapters, an example consumer |
| `assets/erc-8523/contracts/interfaces/` | Types and the four interfaces, quoted in the specification as they are |
| `assets/erc-8523/schemas/` | JSON Schemas of the documents |
| `assets/erc-8523/examples/` | Documents of the three worked cases |
| `assets/erc-8523/vectors/` | Vectors computed outside Solidity and replayed against the contracts |
| `assets/erc-8523/reference-mapping.json` | Informative mapping of fifteen published ERCs to the functions the Baseline asks for |
| `test/` | 139 Foundry tests in seven suites |
| `test/vendor/` | Reference registries of ERC-8419, ERC-8468 and ERC-8490, unchanged, for the adapter tests |
| `script/`, `scripts/` | Evidence run, setup, filing-package generator |
| `tools/` | Document commitments, schema checks, the economic rules, vector generation |
| `ercs-pr-package/` | Exactly what is filed with `ethereum/ERCs` |
| `docs/` | Discussion post and revision replies, filing and Sepolia runbooks, evidence records, decision log |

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
forge test                                 # 139 tests

cd tools && npm ci && cd ..
forge build && node tools/accf.mjs check   # examples against schemas, vectors and the economic rules

python3 scripts/make-filing-package.py --check
```

Foundry 1.5 or later, Node 20 or later and Python 3.10 or later are enough. Scripts are run as `bash scripts/<name>.sh` and `python3 scripts/<name>.py`, so they need no executable bit.

## Tests

| Suite | Tests | What it covers |
| --- | --- | --- |
| `ACCFUnits.t.sol` | 40 | Cell Records, manifest entries, revisions, declared relations and root, dependency digests, transition rules and the scope of every change, operators and the bound on grants in force, authorization revision and expiry, control change and recovery, account approvals, exclusive claims, derivation limits, succession, membership and its kept declaration |
| `ACCFProfiles.t.sol` | 13 | The Baseline class table, refusal of profiles that leave a class out or weaken one, conditional requirements, profiles without the Baseline |
| `ACCFStatements.t.sol` | 32 | Issuance rules including the expected digest and dependencies a profile requires through relations, revocation, expiry, methods, operating states, window limits per requirement, the conjunction, the three mixing modes and the three conflict rules, policies, the evaluation receipt |
| `ACCFCases.t.sol` | 8 | The three worked cases end to end, including the interaction with a recorded refusal |
| `ACCFNegative.t.sol` | 25 | The twenty-three things that must not happen, one test per group, and two related cases |
| `ACCFAdapters.t.sol` | 15 | The three adapters against the reference registries of the ERCs they read; lapses outside the manifest; dynamic and static references; adapter isolation (gas, answer size, range) and independence from the caller's gas |
| `ACCFVectors.t.sol` | 6 | Constants, class table, manifest roots, revisions, closures, dependency digests before and after an upgrade and a rollback, and interface identifiers against the vectors |

## Evidence run

`bash scripts/evidence-run.sh <anvil|sepolia>` runs the three worked cases on a network in eight phases and writes `deployments/<network>/evidence.json`. The script and every phase first check that the endpoint serves the chain the network name stands for. Each phase checks what it expects; the last one reads everything back from the chain and checks it again. Reference registries recorded in `deployments/<network>/references.json` are reused when their code is on the chain. The run of version 0.1.5 was rehearsed on a fresh local chain: 72 transactions, about 62 million gas without state-creation pricing, of which 11 million deploy the reference registries. A run on a chain where an earlier run left its records reuses them as well. See [docs/sepolia-runbook.md](docs/sepolia-runbook.md).

## Deployments

Version 0.1.5 on Sepolia:

| Contract | Address |
| --- | --- |
| ACCFUnitRegistry | `0x1E917f362B1b506A68BB736e852CBfF6f3130Bd1` |
| ACCFProfileRegistry | `0x01803BF447B2F14D4628c3d5075390169FA35bEd` |
| ACCFStatementRegistry | `0x7d0D321D1c44584bd03dB50040075b76312554F9` |
| ACCFManifestLib (linked) | `0x3c2301F1c7371b1eBa5f9aC38A1F1E2058f2228A` |
| ACCFGrantLib (linked) | `0x039A551961e0304c431bc254aa16Fba712E45D45` |
| ACCFAdapter8419 | `0x011AEf814FC4ADdB44c69C16c2dFD5eDb8a9294e` |
| ACCFAdapter8468 | `0xB42D40b754caB6C287b0d7C78C7bf1f63D0133D1` |
| ACCFAdapter8490 | `0x7E9A9314d55A7f592C2a1702339944B4E539D438` |
| ACCFInteractionGate (example consumer) | `0xd915D05a58a8d363f76899a49871842e9896228f` |

The evidence run of version 0.1.5 on Sepolia, 58 transactions, all successful, with the state read back at the end, including the units under a policy that asks for a sustained surplus: [docs/sepolia-evidence.md](docs/sepolia-evidence.md). The reference registries of ERC-8419, ERC-8468 and ERC-8490 it used are in [deployments/sepolia/references.json](deployments/sepolia/references.json).

The contracts of earlier versions stay on Sepolia as history. Version 0.1.4: unit registry `0x08dA6357A602EB3eBAf4426d6F5C2b28995dE432`, statement registry `0xD75355B2b637287f8EdeDe2c82d282B12c7fd2e2`, recorded in [docs/sepolia-evidence-0.1.4.md](docs/sepolia-evidence-0.1.4.md) and [deployments/sepolia/v0.1.4/](deployments/sepolia/v0.1.4/). Version 0.1.3: unit registry `0xBDdA2eeb6759F476844C681218138b8e9AbeDC64`, statement registry `0xf956ae3E42BA243d643ab390163a8d20B1591f52`, recorded in [docs/sepolia-evidence-0.1.3.md](docs/sepolia-evidence-0.1.3.md) and [deployments/sepolia/v0.1.3/](deployments/sepolia/v0.1.3/). Version 0.1.2: unit registry `0xE60891306B6a2f72F2744cC15d7EDB694AAbdF54`, statement registry `0xc8e307353F65Bd3dC06B52786Ae65627993aC050`, recorded in [docs/sepolia-evidence-0.1.2.md](docs/sepolia-evidence-0.1.2.md) and [deployments/sepolia/v0.1.2/](deployments/sepolia/v0.1.2/). Version 0.1.1: unit registry `0xC8Db64b999A4577Cbaf62CaD314f12da63456ee4`, statement registry `0xE16e7054Dcd4914e9675e79f26A1252FEA64Bdb4`, recorded in [docs/sepolia-evidence-0.1.1.md](docs/sepolia-evidence-0.1.1.md) and [deployments/sepolia/v0.1.1/](deployments/sepolia/v0.1.1/).

## License

[CC0-1.0](LICENSE). The reference implementation has no owner, no upgrade path and no privileged account.
