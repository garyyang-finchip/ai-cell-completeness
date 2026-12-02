# Evidence run on Sepolia, version 0.1.3

This is the record of the run of version 0.1.3. The current run is in [sepolia-evidence.md](sepolia-evidence.md); the contracts below stay on chain and are not used by it.

The three worked cases of the specification, version 0.1.3, executed on Sepolia (chain 11155111). Every transaction succeeded; each phase checked what it expected before the next one was planned, and the final state was read back and checked again.

The reference registries of ERC-8419, ERC-8468 and ERC-8490 deployed for the run of version 0.1.1, and the records made in them (the verification scheme and assertion, the safety specification and binding, the self-maintenance enrollment), were reused; the manifest library as well, since its code is unchanged. The runs of earlier versions are recorded in [sepolia-evidence-0.1.2.md](sepolia-evidence-0.1.2.md) and [sepolia-evidence-0.1.1.md](sepolia-evidence-0.1.1.md).

## How the run was carried out

Each phase of `script/ACCFEvidence.s.sol` was first executed against a local mirror of Sepolia that held the state of all earlier phases. The transactions it produced were signed with the run's keys, which never left the signing host, and the signed transactions were sent to a public Sepolia endpoint in order, each after the one before it was mined. The confirmed transactions were then applied to the mirror with the timestamps Sepolia gave them, so that the next phase was planned against the state Sepolia actually holds. The outcome is the same as running `bash scripts/evidence-run.sh sepolia` from a host that can reach an endpoint directly.

## Contracts

| Contract | Address |
| --- | --- |
| ACCFUnitRegistry | [`0xBDdA2eeb6759F476844C681218138b8e9AbeDC64`](https://sepolia.etherscan.io/address/0xBDdA2eeb6759F476844C681218138b8e9AbeDC64) |
| ACCFProfileRegistry | [`0xD61ee87695CBCFf7a3B450Ab57a0f89b44c802aF`](https://sepolia.etherscan.io/address/0xD61ee87695CBCFf7a3B450Ab57a0f89b44c802aF) |
| ACCFStatementRegistry | [`0xf956ae3E42BA243d643ab390163a8d20B1591f52`](https://sepolia.etherscan.io/address/0xf956ae3E42BA243d643ab390163a8d20B1591f52) |
| ACCFAdapter8419 | [`0xddfb95382B67004d3BBA697D95c68065571f13f9`](https://sepolia.etherscan.io/address/0xddfb95382B67004d3BBA697D95c68065571f13f9) |
| ACCFAdapter8468 | [`0xa9E5FE4eD37F9e6fdf5B083B5F7BF1C0355b7c73`](https://sepolia.etherscan.io/address/0xa9E5FE4eD37F9e6fdf5B083B5F7BF1C0355b7c73) |
| ACCFAdapter8490 | [`0xB7c01ca2DA65dAC94fA97C8005884919CD266773`](https://sepolia.etherscan.io/address/0xB7c01ca2DA65dAC94fA97C8005884919CD266773) |
| ACCFInteractionGate (example consumer) | [`0x9aC1f06802eDA37439Fd61b3803FF9169E84541E`](https://sepolia.etherscan.io/address/0x9aC1f06802eDA37439Fd61b3803FF9169E84541E) |
| ACCFManifestLib (linked, from the run of 0.1.1) | [`0x3c2301F1c7371b1eBa5f9aC38A1F1E2058f2228A`](https://sepolia.etherscan.io/address/0x3c2301F1c7371b1eBa5f9aC38A1F1E2058f2228A) |
| ACCFGrantLib (linked) | [`0x039A551961e0304c431bc254aa16Fba712E45D45`](https://sepolia.etherscan.io/address/0x039A551961e0304c431bc254aa16Fba712E45D45) |
| ERC-8419 scheme registry (reference) | [`0x193e6C41478Fbb16b7fCfB555DafF545249F807E`](https://sepolia.etherscan.io/address/0x193e6C41478Fbb16b7fCfB555DafF545249F807E) |
| ERC-8419 registry (reference) | [`0x407515cC23c1f1496C3B82637B555C5439bC5D89`](https://sepolia.etherscan.io/address/0x407515cC23c1f1496C3B82637B555C5439bC5D89) |
| ERC-8468 specification registry (reference) | [`0x901030F8985a29Ccf914c83102544F9075A7FF33`](https://sepolia.etherscan.io/address/0x901030F8985a29Ccf914c83102544F9075A7FF33) |
| ERC-8468 binding registry (reference) | [`0xbf68a5996B6a69c0cfc05147A3a9AeF5796a4EBF`](https://sepolia.etherscan.io/address/0xbf68a5996B6a69c0cfc05147A3a9AeF5796a4EBF) |
| ERC-8490 registry (reference) | [`0x3bF0440d5B95Bef7fEbf449F7c9E1056b507E481`](https://sepolia.etherscan.io/address/0x3bF0440d5B95Bef7fEbf449F7c9E1056b507E481) |

Profile `0xbac22d482d5d99f9257ab5fbb06371c0dc6ca0f6aeb9d0fa4b34235fef4729ac` (claims the Baseline Requirements), policy `0x12a3c0a5e40ff7bfe93d794b29b2982428fd0be173d96d6f3c74fc0b4c4f8859` (one assessor for all three axes, live evidence, active units only). Deployer [`0x4307c00dbF459267d727C28079fB13015C47701B`](https://sepolia.etherscan.io/address/0x4307c00dbF459267d727C28079fB13015C47701B), assessor [`0x3C048BCA48eb73BFC5F2E5616E5F2408E386f071`](https://sepolia.etherscan.io/address/0x3C048BCA48eb73BFC5F2E5616E5F2408E386f071).

## Phases

| Phase | Transactions | Gas used | Blocks |
| --- | --- | --- | --- |
| ACCFEvidence.deploy | 16 | 94,583,133 | 12248828 to 12248843 |
| caseA1 | 4 | 17,489,183 | 12248850 to 12248853 |
| caseA2 | 4 | 5,500,747 | 12248861 to 12248864 |
| caseB1 | 5 | 27,326,667 | 12248873 to 12248877 |
| caseB2 | 5 | 13,554,957 | 12248898 to 12248910 |
| caseC1 | 19 | 37,649,737 | 12248921 to 12248951 |
| caseC2 | 5 | 21,247,692 | 12248964 to 12248968 |
| total | 58 | 217,352,116 | |

Sepolia prices new state by the byte, so the gas figures are several times what the same transactions use on a chain without that pricing.

## State read back at the end

| Unit | Unit identifier | State | Manifest version | Boundary version | Control version | Authorization revision | Transitions | Cell-complete |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| alpha | `0xed5cd61e871b7ee2a528a5c3558a8d4652bcf8a58a44a58f5119755e279f44b0` | active | 2 | 5 | 1 | 3 | 5 | yes |
| child | `0xaa519ce9ed66677bbd342fa6d4cb7ffd7ffe12a044c0d0f944b9f1394732fd69` | retired | 1 | 2 | 1 | 0 | 2 | no |
| beta | `0x8d157d4077fa2cc95396f2f0cc5e40c4cd588b88f6378720c98c2b3f1c84f561` | active | 1 | 3 | 1 | 1 | 4 | yes |
| group | `0x53bedba3abfce213a00240c424444547496d8dea9a6752f228624d0fd62e93e0` | active | 1 | 5 | 1 | 0 | 4 | yes |

What the run shows, in the order it happened:

- **Case A.** Registration with the declared relation of the lineage scheme to the model; six statements, each carrying the digest its assessor assessed; the unit cell-complete. A suspension of the safety binding, with no change in the manifest, made exactly the safety and lineage-rules requirements open (`EVIDENCE_LAPSED`); the resumption closed them. The model upgrade advanced the intelligence entry to revision 2 and reopened eight requirements (classes 2, 4, 7, 14, 16, 21, 23, 24); three statements closed them.
- **Case B.** The derivation allowance changed the authorization configuration; the derivation with a grant of 60 reopened every requirement of the parent; the child started with none; the parent and the later successor were assessed; the child was assessed on its own period; the succession moved the capacity claim and retired the child; the successor was assessed again.
- **Case C.** A group of rank 1 and two memberships; the first member declared itself affected and was reopened; an operator grant for the first member's agent before its assessment; the group assessed on its own boundary. In the interaction, the second member's agent was refused for missing authorization; after the grant it was refused again until the second member was assessed with the grant in place; then it accepted, delivered and the first member acknowledged with a receipt. The second member changed its membership declaration and was reopened and assessed again; the group removed the first member, whose kept declaration reopened it although it reported nothing; group and member were assessed again.

Interaction `0xde8fbd5e7e2a6ad5951e433393403d3a6d18ee04f425e0410733fcbd4708f551` ended at stage 4 (receipted).

After the last block, `isCellComplete` called directly on the Sepolia statement registry under the run's policy returned the same answer for the four units: alpha, beta and the group are cell-complete, the retired child is not.

Grants made in the run expire thirty days after it. From then on the units whose statements depend on the authorization configuration evaluate as not complete, with `AUTHORIZATION_LAPSED`; the table above is the state at the end of the run.

## Transactions

Every transaction with its phase, sender, call, block and gas is in [deployments/sepolia/v0.1.3/transactions.json](../deployments/sepolia/v0.1.3/transactions.json); the final state is in [deployments/sepolia/v0.1.3/evidence.json](../deployments/sepolia/v0.1.3/evidence.json).
