# Evidence run on Sepolia

The three worked cases of the specification, version 0.1.5, executed on Sepolia (chain 11155111). Every transaction succeeded; each phase checked what it expected before the next one was planned, and the final state was read back and checked again.

The reference registries of ERC-8419, ERC-8468 and ERC-8490 deployed for the run of version 0.1.1, and the records made in them (the verification scheme and assertion, the safety specification and binding, the self-maintenance enrollment), were reused; the manifest library of the run of 0.1.1 and the grant library of the run of 0.1.3 as well, since their code is unchanged. The runs of earlier versions are recorded in [sepolia-evidence-0.1.4.md](sepolia-evidence-0.1.4.md), [sepolia-evidence-0.1.3.md](sepolia-evidence-0.1.3.md), [sepolia-evidence-0.1.2.md](sepolia-evidence-0.1.2.md) and [sepolia-evidence-0.1.1.md](sepolia-evidence-0.1.1.md).

## How the run was carried out

Each phase of `script/ACCFEvidence.s.sol` was first executed against a local mirror of Sepolia that held the state of all earlier phases. The transactions it produced were signed with the run's keys, which never left the signing host, and the signed transactions were sent to a public Sepolia endpoint in order, each after the one before it was mined. The confirmed transactions were then applied to the mirror with the timestamps Sepolia gave them, so that the next phase was planned against the state Sepolia actually holds. The outcome is the same as running `bash scripts/evidence-run.sh sepolia` from a host that can reach an endpoint directly.

## Contracts

| Contract | Address |
| --- | --- |
| ACCFUnitRegistry | [`0x1E917f362B1b506A68BB736e852CBfF6f3130Bd1`](https://sepolia.etherscan.io/address/0x1E917f362B1b506A68BB736e852CBfF6f3130Bd1) |
| ACCFProfileRegistry | [`0x01803BF447B2F14D4628c3d5075390169FA35bEd`](https://sepolia.etherscan.io/address/0x01803BF447B2F14D4628c3d5075390169FA35bEd) |
| ACCFStatementRegistry | [`0x7d0D321D1c44584bd03dB50040075b76312554F9`](https://sepolia.etherscan.io/address/0x7d0D321D1c44584bd03dB50040075b76312554F9) |
| ACCFAdapter8419 | [`0x011AEf814FC4ADdB44c69C16c2dFD5eDb8a9294e`](https://sepolia.etherscan.io/address/0x011AEf814FC4ADdB44c69C16c2dFD5eDb8a9294e) |
| ACCFAdapter8468 | [`0xB42D40b754caB6C287b0d7C78C7bf1f63D0133D1`](https://sepolia.etherscan.io/address/0xB42D40b754caB6C287b0d7C78C7bf1f63D0133D1) |
| ACCFAdapter8490 | [`0x7E9A9314d55A7f592C2a1702339944B4E539D438`](https://sepolia.etherscan.io/address/0x7E9A9314d55A7f592C2a1702339944B4E539D438) |
| ACCFInteractionGate (example consumer) | [`0xd915D05a58a8d363f76899a49871842e9896228f`](https://sepolia.etherscan.io/address/0xd915D05a58a8d363f76899a49871842e9896228f) |
| ACCFManifestLib (linked, from the run of 0.1.1) | [`0x3c2301F1c7371b1eBa5f9aC38A1F1E2058f2228A`](https://sepolia.etherscan.io/address/0x3c2301F1c7371b1eBa5f9aC38A1F1E2058f2228A) |
| ACCFGrantLib (linked, from the run of 0.1.3) | [`0x039A551961e0304c431bc254aa16Fba712E45D45`](https://sepolia.etherscan.io/address/0x039A551961e0304c431bc254aa16Fba712E45D45) |
| ERC-8419 scheme registry (reference) | [`0x193e6C41478Fbb16b7fCfB555DafF545249F807E`](https://sepolia.etherscan.io/address/0x193e6C41478Fbb16b7fCfB555DafF545249F807E) |
| ERC-8419 registry (reference) | [`0x407515cC23c1f1496C3B82637B555C5439bC5D89`](https://sepolia.etherscan.io/address/0x407515cC23c1f1496C3B82637B555C5439bC5D89) |
| ERC-8468 specification registry (reference) | [`0x901030F8985a29Ccf914c83102544F9075A7FF33`](https://sepolia.etherscan.io/address/0x901030F8985a29Ccf914c83102544F9075A7FF33) |
| ERC-8468 binding registry (reference) | [`0xbf68a5996B6a69c0cfc05147A3a9AeF5796a4EBF`](https://sepolia.etherscan.io/address/0xbf68a5996B6a69c0cfc05147A3a9AeF5796a4EBF) |
| ERC-8490 registry (reference) | [`0x3bF0440d5B95Bef7fEbf449F7c9E1056b507E481`](https://sepolia.etherscan.io/address/0x3bF0440d5B95Bef7fEbf449F7c9E1056b507E481) |

Profile `0x7845d404b3aab3932e032aaeeec613dafa2ed8e699ae789f530300e70660810c` (claims the Baseline Requirements), policy `0xa2e4cc3ed9974a1f02a661659f9cb5a79a51a341c63a30653d0f62c77e453115` (one assessor for all three axes, live evidence, active units only, the observation window of the surplus requirement, class 21, ended within 90 days). A second policy `0x598035539f1d9373092ba784912bf5ac2f5b6c12a7b03cbc0fea611c0d88b679`, for a consumer that relies on a sustained surplus, is the same with a window limit on class 21 of a maximum age of 30 days and a minimum duration of 90 days. Deployer [`0x4307c00dbF459267d727C28079fB13015C47701B`](https://sepolia.etherscan.io/address/0x4307c00dbF459267d727C28079fB13015C47701B), assessor [`0x3C048BCA48eb73BFC5F2E5616E5F2408E386f071`](https://sepolia.etherscan.io/address/0x3C048BCA48eb73BFC5F2E5616E5F2408E386f071).

## Phases

| Phase | Transactions | Gas used | Blocks |
| --- | --- | --- | --- |
| ACCFEvidence.deploy | 16 | 95,832,147 | 12257536 to 12257536 |
| caseA1 | 4 | 17,489,141 | 12257544 to 12257546 |
| caseA2 | 4 | 5,500,726 | 12257551 to 12257552 |
| caseB1 | 5 | 27,326,604 | 12257559 to 12257561 |
| caseB2 | 5 | 13,554,855 | 12257567 to 12257570 |
| caseC1 | 19 | 37,746,754 | 12257580 to 12257593 |
| caseC2 | 5 | 21,247,608 | 12257597 to 12257600 |
| total | 58 | 218,697,835 | |

Sepolia prices new state by the byte, so the gas figures are several times what the same transactions use on a chain without that pricing.

## State read back at the end

| Unit | Unit identifier | State | Manifest version | Boundary version | Control version | Authorization revision | Transitions | Cell-complete | Under the sustained policy |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| alpha | `0x384e07fe636ae9a2b6f2af8d7acb6ec62ef2d358e4211051a8a57f42fc0a43e1` | active | 2 | 5 | 1 | 3 | 5 | yes | no, `WINDOW` on class 21 |
| child | `0x3a549d587cebbd1809b37c9916c5e45a4788873011c6ccc64329002e8de23bec` | retired | 1 | 2 | 1 | 0 | 2 | no | no |
| beta | `0x46669f37bea5786f2be56d93b35584395f1c77d30a49d87d600da2a0ae2dd077` | active | 1 | 3 | 1 | 1 | 4 | yes | no, `WINDOW` on class 21 |
| group | `0xc0d61722816851e06a6fdfd7acc1a30109f18aa46bbbfaec0d1cd1463620d2f7` | active | 1 | 5 | 1 | 0 | 4 | yes | no, `WINDOW` on class 21 |

What the run shows, in the order it happened:

- **Case A.** Registration with the declared relation of the lineage scheme to the model; six statements, each carrying the digest its assessor assessed; the unit cell-complete. A suspension of the safety binding, with no change in the manifest, made exactly the safety and lineage-rules requirements open (`EVIDENCE_LAPSED`); the resumption closed them. The model upgrade advanced the intelligence entry to revision 2 and reopened eight requirements (classes 2, 4, 7, 14, 16, 21, 23, 24); three statements closed them.
- **Case B.** The derivation allowance changed the authorization configuration; the derivation with a grant of 60 reopened every requirement of the parent; the child started with none; the parent and the later successor were assessed; the child was assessed on its own period; the succession moved the capacity claim and retired the child; the successor was assessed again.
- **Case C.** A group of rank 1 and two memberships; the first member declared itself affected and was reopened; an operator grant for the first member's agent before its assessment; the group assessed on its own boundary. In the interaction, the second member's agent was refused for missing authorization; after the grant it was refused again until the second member was assessed with the grant in place; then it accepted, delivered and the first member acknowledged with a receipt. The second member changed its membership declaration and was reopened and assessed again; the group removed the first member, whose kept declaration reopened it although it reported nothing; group and member were assessed again.

Interaction `0x6de32607b7973aacb3f20d3b9ed72d84faecdc9ad2bffe5135d1733425cd672a` ended at stage 4 (receipted).

The statements of the run observe windows that begin when the unit was registered, minutes before they were issued. Under the run's policy they count; under the policy for a sustained surplus, alpha, beta and the group are not complete for class 21 alone, flagged `WINDOW`, since a window of minutes does not meet a minimum duration of 90 days. The other requirements stay closed under both policies.

After the last block, `isCellComplete` called directly on the Sepolia statement registry returned the same answers for the four units: under the run's policy alpha, beta and the group are cell-complete and the retired child is not; under the policy for a sustained surplus none is. `evaluate` for beta under that policy returned `WINDOW` and class 21 open, `policyOf` returned its window limit of 30 days and 90 days, and `supportsInterface` returned true for the identifier of `IACCFStatements` of this version, `0x2702b483`.

Grants made in the run expire thirty days after it. From then on the units whose statements depend on the authorization configuration evaluate as not complete, with `AUTHORIZATION_LAPSED`; the table above is the state at the end of the run.

## Transactions

Every transaction with its phase, sender, call, block and gas is in [deployments/sepolia/transactions.json](../deployments/sepolia/transactions.json); the final state is in [deployments/sepolia/evidence.json](../deployments/sepolia/evidence.json).
