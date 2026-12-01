# Evidence run on Sepolia, version 0.1.2

This is the record of the run of version 0.1.2. The current run is in [sepolia-evidence.md](sepolia-evidence.md); the contracts below stay on chain and are not used by it.

The three worked cases of the specification, version 0.1.2, executed on Sepolia (chain 11155111). Every transaction succeeded; each phase checked what it expected before the next one was planned, and the final state was read back and checked again.

The reference registries of ERC-8419, ERC-8468 and ERC-8490 deployed for the run of version 0.1.1, and the records that run made in them (the verification scheme and assertion, the safety specification and binding, the self-maintenance enrollment), were reused; the manifest library of that run as well, since its code is unchanged. The record of the run of version 0.1.1 is in [sepolia-evidence-0.1.1.md](sepolia-evidence-0.1.1.md).

## How the run was carried out

Each phase of `script/ACCFEvidence.s.sol` was first executed against a local mirror of Sepolia that held the state of all earlier phases. The transactions it produced were signed with the run's keys, which never left the signing host, and the signed transactions were sent to a public Sepolia endpoint in order, each after the one before it was mined. The confirmed transactions were then applied to the mirror with the timestamps Sepolia gave them, so that the next phase was planned against the state Sepolia actually holds. The outcome is the same as running `bash scripts/evidence-run.sh sepolia` from a host that can reach an endpoint directly.

## Contracts

| Contract | Address |
| --- | --- |
| ACCFUnitRegistry | [`0xE60891306B6a2f72F2744cC15d7EDB694AAbdF54`](https://sepolia.etherscan.io/address/0xE60891306B6a2f72F2744cC15d7EDB694AAbdF54) |
| ACCFProfileRegistry | [`0x9b5df56D83687fe14FFC21c2b2D8C54F7a87BF46`](https://sepolia.etherscan.io/address/0x9b5df56D83687fe14FFC21c2b2D8C54F7a87BF46) |
| ACCFStatementRegistry | [`0xc8e307353F65Bd3dC06B52786Ae65627993aC050`](https://sepolia.etherscan.io/address/0xc8e307353F65Bd3dC06B52786Ae65627993aC050) |
| ACCFAdapter8419 | [`0x6B67B9AdCA39e81ed4897Bb02a092E18b1C15b9d`](https://sepolia.etherscan.io/address/0x6B67B9AdCA39e81ed4897Bb02a092E18b1C15b9d) |
| ACCFAdapter8468 | [`0x61F45b2B4d39AbFA5AE7c74E094760294c795890`](https://sepolia.etherscan.io/address/0x61F45b2B4d39AbFA5AE7c74E094760294c795890) |
| ACCFAdapter8490 | [`0xF4E26F75Aebde20c8993C9Be0c272359184cA73B`](https://sepolia.etherscan.io/address/0xF4E26F75Aebde20c8993C9Be0c272359184cA73B) |
| ACCFInteractionGate (example consumer) | [`0xF4c70466798C3c908D1c46aF3C53A08d49467aa2`](https://sepolia.etherscan.io/address/0xF4c70466798C3c908D1c46aF3C53A08d49467aa2) |
| ACCFManifestLib (linked, from the run of 0.1.1) | [`0x3c2301F1c7371b1eBa5f9aC38A1F1E2058f2228A`](https://sepolia.etherscan.io/address/0x3c2301F1c7371b1eBa5f9aC38A1F1E2058f2228A) |
| ACCFGrantLib (linked) | [`0x4192b1e3Db8693942A66A018896c3D72f8648321`](https://sepolia.etherscan.io/address/0x4192b1e3Db8693942A66A018896c3D72f8648321) |
| ERC-8419 scheme registry (reference) | [`0x193e6C41478Fbb16b7fCfB555DafF545249F807E`](https://sepolia.etherscan.io/address/0x193e6C41478Fbb16b7fCfB555DafF545249F807E) |
| ERC-8419 registry (reference) | [`0x407515cC23c1f1496C3B82637B555C5439bC5D89`](https://sepolia.etherscan.io/address/0x407515cC23c1f1496C3B82637B555C5439bC5D89) |
| ERC-8468 specification registry (reference) | [`0x901030F8985a29Ccf914c83102544F9075A7FF33`](https://sepolia.etherscan.io/address/0x901030F8985a29Ccf914c83102544F9075A7FF33) |
| ERC-8468 binding registry (reference) | [`0xbf68a5996B6a69c0cfc05147A3a9AeF5796a4EBF`](https://sepolia.etherscan.io/address/0xbf68a5996B6a69c0cfc05147A3a9AeF5796a4EBF) |
| ERC-8490 registry (reference) | [`0x3bF0440d5B95Bef7fEbf449F7c9E1056b507E481`](https://sepolia.etherscan.io/address/0x3bF0440d5B95Bef7fEbf449F7c9E1056b507E481) |

Profile `0xebde64172495b1f6e43ffb411a356b02ab659ff452ff0c542bc11e4ee610d84e` (claims the Baseline Requirements), policy `0xf0e0439a81550f75232fbef1b8ac59a48909bf5cb0909a1074af4f50f7984da0` (one assessor for all three axes, live evidence, active units only). Deployer [`0x4307c00dbF459267d727C28079fB13015C47701B`](https://sepolia.etherscan.io/address/0x4307c00dbF459267d727C28079fB13015C47701B), assessor [`0x3C048BCA48eb73BFC5F2E5616E5F2408E386f071`](https://sepolia.etherscan.io/address/0x3C048BCA48eb73BFC5F2E5616E5F2408E386f071).

## Phases

| Phase | Transactions | Gas used | Blocks |
| --- | --- | --- | --- |
| ACCFEvidence.deploy | 16 | 93,854,411 | 12234501 to 12234521 |
| caseA1 | 4 | 17,470,117 | 12234530 to 12234534 |
| caseA2 | 4 | 5,490,900 | 12234542 to 12234545 |
| caseB1 | 5 | 27,295,515 | 12234552 to 12234557 |
| caseB2 | 5 | 13,530,737 | 12234563 to 12234567 |
| caseC1 | 19 | 36,636,959 | 12234578 to 12234613 |
| caseC2 | 5 | 20,340,827 | 12234622 to 12234626 |
| total | 58 | 214,619,466 | |

Sepolia prices new state by the byte, so the gas figures are several times what the same transactions use on a chain without that pricing.

## State read back at the end

| Unit | Unit identifier | State | Manifest version | Boundary version | Control version | Authorization revision | Transitions | Cell-complete |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| alpha | `0x7bbc5627f9f476f1b8b2f369306b959685a389690cb4a3f76dce8652b695129b` | active | 2 | 5 | 1 | 3 | 5 | yes |
| child | `0xcbf59355d91ab0f4e822b4425da3581b6b4d6ff7aa126f51c45674db42886878` | retired | 1 | 2 | 1 | 0 | 2 | no |
| beta | `0x72aebed9fabf02c908cb0f58d2de1acfdda1e5fc0ae0530aad4ac029f0cf0e28` | active | 1 | 3 | 1 | 1 | 4 | yes |
| group | `0xfccfe4f9f2e6145dfa3fc40163e3638b27d0f12e9038934abb2c82c4d5158d6d` | active | 1 | 5 | 1 | 0 | 4 | yes |

What the run shows, in the order it happened:

- **Case A.** Registration with the declared relation of the lineage scheme to the model; six statements, each carrying the digest its assessor assessed; the unit cell-complete. A suspension of the safety binding, with no change in the manifest, made exactly the safety and lineage-rules requirements open (`EVIDENCE_LAPSED`); the resumption closed them. The model upgrade advanced the intelligence entry to revision 2 and reopened eight requirements (classes 2, 4, 7, 14, 16, 21, 23, 24); three statements closed them.
- **Case B.** The derivation allowance changed the authorization configuration; the derivation with a grant of 60 reopened every requirement of the parent; the child started with none; the parent and the later successor were assessed; the child was assessed on its own period; the succession moved the capacity claim and retired the child; the successor was assessed again.
- **Case C.** A group of rank 1 and two memberships; the first member declared itself affected and was reopened; an operator grant for the first member's agent before its assessment; the group assessed on its own boundary. In the interaction, the second member's agent was refused for missing authorization; after the grant it was refused again until the second member was assessed with the grant in place; then it accepted, delivered and the first member acknowledged with a receipt. The second member changed its membership declaration and was reopened and assessed again; the group removed the first member, whose kept declaration reopened it although it reported nothing; group and member were assessed again.

Interaction `0x7bf1307387b5ef9a49e1eb99e5409ea6772248918a90247cb152c23f2453dd19` ended at stage 4 (receipted).

After the last block, `isCellComplete` called directly on the Sepolia statement registry under the run's policy returned the same answer for the four units: alpha, beta and the group are cell-complete, the retired child is not.

Grants made in the run expire thirty days after it. From then on the units whose statements depend on the authorization configuration evaluate as not complete, with `AUTHORIZATION_LAPSED`; the table above is the state at the end of the run.

## Transactions

Every transaction with its phase, sender, call, block and gas is in [deployments/sepolia/v0.1.2/transactions.json](../deployments/sepolia/v0.1.2/transactions.json); the final state is in [deployments/sepolia/v0.1.2/evidence.json](../deployments/sepolia/v0.1.2/evidence.json).
