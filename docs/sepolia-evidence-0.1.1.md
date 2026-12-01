# Evidence run on Sepolia, version 0.1.1

This is the record of the run of version 0.1.1. Later runs are in [sepolia-evidence-0.1.2.md](sepolia-evidence-0.1.2.md) and the current one in [sepolia-evidence.md](sepolia-evidence.md); the contracts below stay on chain and are not used by it.

The three worked cases of the specification, version 0.1.1, executed on Sepolia (chain 11155111). Every transaction succeeded; each phase checked what it expected before the next one was planned, and the final state was read back and checked again.

## How the run was carried out

Each phase of `script/ACCFEvidence.s.sol` was first executed against a local mirror of Sepolia that held the state of all earlier phases. The transactions it produced were signed with the run's keys, which never left the signing host, and the signed transactions were sent to a public Sepolia endpoint in order, each after the one before it was mined. The confirmed transactions were then applied to the mirror with the timestamps Sepolia gave them, so that the next phase was planned against the state Sepolia actually holds. The outcome is the same as running `bash scripts/evidence-run.sh sepolia` from a host that can reach an endpoint directly.

## Contracts

| Contract | Address |
| --- | --- |
| ACCFUnitRegistry | [`0xC8Db64b999A4577Cbaf62CaD314f12da63456ee4`](https://sepolia.etherscan.io/address/0xC8Db64b999A4577Cbaf62CaD314f12da63456ee4) |
| ACCFProfileRegistry | [`0xdB21d8B442b7B08655B16212C6A2b11b1d159960`](https://sepolia.etherscan.io/address/0xdB21d8B442b7B08655B16212C6A2b11b1d159960) |
| ACCFStatementRegistry | [`0xE16e7054Dcd4914e9675e79f26A1252FEA64Bdb4`](https://sepolia.etherscan.io/address/0xE16e7054Dcd4914e9675e79f26A1252FEA64Bdb4) |
| ACCFAdapter8419 | [`0x3F7130a26cbcDEBD8D7CbfDB4bE7203354b7865f`](https://sepolia.etherscan.io/address/0x3F7130a26cbcDEBD8D7CbfDB4bE7203354b7865f) |
| ACCFAdapter8468 | [`0x3EB410D270a2E13611512bbFf87bAE9d3B91e73F`](https://sepolia.etherscan.io/address/0x3EB410D270a2E13611512bbFf87bAE9d3B91e73F) |
| ACCFAdapter8490 | [`0xBccb6170E2c111791073F807E8BF42e41D773991`](https://sepolia.etherscan.io/address/0xBccb6170E2c111791073F807E8BF42e41D773991) |
| ACCFInteractionGate (example consumer) | [`0x568ae0e0dA12417e983563D153A0566C38D96644`](https://sepolia.etherscan.io/address/0x568ae0e0dA12417e983563D153A0566C38D96644) |
| ERC-8419 scheme registry (reference) | [`0x193e6C41478Fbb16b7fCfB555DafF545249F807E`](https://sepolia.etherscan.io/address/0x193e6C41478Fbb16b7fCfB555DafF545249F807E) |
| ERC-8419 registry (reference) | [`0x407515cC23c1f1496C3B82637B555C5439bC5D89`](https://sepolia.etherscan.io/address/0x407515cC23c1f1496C3B82637B555C5439bC5D89) |
| ERC-8468 specification registry (reference) | [`0x901030F8985a29Ccf914c83102544F9075A7FF33`](https://sepolia.etherscan.io/address/0x901030F8985a29Ccf914c83102544F9075A7FF33) |
| ERC-8468 binding registry (reference) | [`0xbf68a5996B6a69c0cfc05147A3a9AeF5796a4EBF`](https://sepolia.etherscan.io/address/0xbf68a5996B6a69c0cfc05147A3a9AeF5796a4EBF) |
| ERC-8490 registry (reference) | [`0x3bF0440d5B95Bef7fEbf449F7c9E1056b507E481`](https://sepolia.etherscan.io/address/0x3bF0440d5B95Bef7fEbf449F7c9E1056b507E481) |

Profile `0x5ce25843363f6278b39f70c5004dfc0866227413ea0b0b8f44f58018e4a332c6` (claims the Baseline Requirements), policy `0x2ba82659c973d6334645805bec7f592bbfc20627e0c940f5d47b4adf5648e505` (one assessor for all three axes, live evidence, active units only). Deployer [`0x4307c00dbF459267d727C28079fB13015C47701B`](https://sepolia.etherscan.io/address/0x4307c00dbF459267d727C28079fB13015C47701B), assessor [`0x3C048BCA48eb73BFC5F2E5616E5F2408E386f071`](https://sepolia.etherscan.io/address/0x3C048BCA48eb73BFC5F2E5616E5F2408E386f071).

## Phases

| Phase | Transactions | Gas used | Blocks |
| --- | --- | --- | --- |
| ACCFReferences.deploy | 7 | 74,817,799 | 12230389 to 12230395 |
| ACCFEvidence.deploy | 16 | 95,310,824 | 12230720 to 12230735 |
| caseA1 | 9 | 23,085,707 | 12230746 to 12230756 |
| caseA2 | 4 | 5,490,690 | 12230763 to 12230767 |
| caseB1 | 5 | 27,294,693 | 12230776 to 12230780 |
| caseB2 | 5 | 13,530,407 | 12230787 to 12230794 |
| caseC1 | 19 | 36,014,388 | 12230807 to 12230836 |
| caseC2 | 5 | 20,339,583 | 12230844 to 12230848 |
| total | 70 | 295,884,091 | |

Sepolia prices new state by the byte, so the gas figures are several times what the same transactions use on a chain without that pricing.

## State read back at the end

| Unit | Unit identifier | State | Manifest version | Boundary version | Control version | Authorization revision | Transitions | Cell-complete |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| alpha | `0x3c7c469910eb39103f91829224963626032ccb325b243b6a9a034db33e00d14d` | active | 2 | 5 | 1 | 3 | 5 | yes |
| child | `0x0ed1f88b85db998be4c71ba865af6bbad58424c0f264cbc52c0f88c4f5be118f` | retired | 1 | 2 | 1 | 0 | 2 | no |
| beta | `0x9d028ea8e507c8586a24e21e59e1f8b6b77f543a89dfeb83d10fedf0658db57a` | active | 1 | 3 | 1 | 1 | 4 | yes |
| group | `0x422fb316a6daf945f73cd5b127f64bd3d7bfd75d1018d8ddde2b33333d29d06f` | active | 1 | 5 | 1 | 0 | 4 | yes |

What the run shows, in the order it happened:

- **Case A.** Registration with the declared relation of the lineage scheme to the model; six statements, each carrying the digest its assessor assessed; the unit cell-complete. A suspension of the safety binding, with no change in the manifest, made exactly the safety and lineage-rules requirements open (`EVIDENCE_LAPSED`); the resumption closed them. The model upgrade advanced the intelligence entry to revision 2 and reopened eight requirements (classes 2, 4, 7, 14, 16, 21, 23, 24); three statements closed them.
- **Case B.** The derivation allowance changed the authorization configuration; the derivation with a grant of 60 reopened every requirement of the parent; the child started with none; the parent and the later successor were assessed; the child was assessed on its own period; the succession moved the capacity claim and retired the child; the successor was assessed again.
- **Case C.** A group of rank 1 and two memberships; the first member declared itself affected and was reopened; an operator grant for the first member's agent before its assessment; the group assessed on its own boundary. In the interaction, the second member's agent was refused for missing authorization; after the grant it was refused again until the second member was assessed with the grant in place; then it accepted, delivered and the first member acknowledged with a receipt. The second member changed its membership declaration and was reopened and assessed again; the group removed the first member, whose kept declaration reopened it although it reported nothing; group and member were assessed again.

Interaction `0x66478467f7bee9ae894fbd55b110eb476dff28bb9c496f9040867be0ae2bd7d3` ended at stage 4 (receipted).

Grants made in the run expire thirty days after it. From then on the units whose statements depend on the authorization configuration evaluate as not complete, with `AUTHORIZATION_LAPSED`; the table above is the state at the end of the run.

## Transactions

Every transaction with its phase, sender, call, block and gas is in [deployments/sepolia/v0.1.1/transactions.json](../deployments/sepolia/v0.1.1/transactions.json); the final state is in [deployments/sepolia/v0.1.1/evidence.json](../deployments/sepolia/v0.1.1/evidence.json).
