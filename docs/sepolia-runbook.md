# Sepolia evidence run

The evidence run executes the three worked cases of the specification on Sepolia and records the result. It is one command. It deploys fresh contracts every time, so a run that stopped half way is simply run again.

## What the run does

| Phase | Transactions | What happens |
| --- | --- | --- |
| `ACCFReferences deploy` | 7 | Deploys the reference registries of ERC-8419, ERC-8468 and ERC-8490 that the adapters read, with the two libraries one of them links. Skipped when `deployments/<network>/references.json` names registries whose code is on the chain |
| `ACCFEvidence deploy` | 18 | Deploys the manifest and grant libraries, the three ACCF registries, the three adapters and the example consumer; publishes the reference profile; registers the policy of the run and a second policy that asks for a sustained surplus, under which the report reads the units; funds the six other accounts. A library whose code is already on the chain at its deterministic address is not deployed again |
| `caseA1` | 9 | Registers the unit with the declared relation of its lineage scheme, creates its assertion, safety binding and maintenance enrollment, issues six statements, each with the digest it assessed; the unit is cell-complete. Records an earlier run left in reused reference registries are reused, which saves five transactions |
| `caseA2` | 4 | Suspends and resumes the safety binding (a lapse outside the manifest); upgrades the model; reassesses the eight affected requirements |
| `caseB1` | 5 | Declares a derivation allowance, derives a child with a grant, registers the later successor, reassesses the parent |
| `caseB2` | 5 | Assesses the child on its own period; the child is succeeded by the other unit and retired; the successor is assessed again |
| `caseC1` | 19 | Registers a group and two memberships; an operator grant for the first member before its assessment; the group's own assessment; an interaction between the members with a refusal for missing authorization, a refusal until the second member is assessed with its new grant, and a receipt |
| `caseC2` | 5 | The second member changes its membership declaration and is assessed again; the group removes the first member, whose kept declaration applies; group and member are assessed again |
| `report` | 0 | Reads the final state back from the chain, checks it, including the units under the second policy, writes `deployments/sepolia/evidence.json` |

Seventy-two transactions in the rehearsal of version 0.1.5 on a fresh local chain, about 62 million gas without state-creation pricing, 11 million of it for the reference registries. On Sepolia the reference registries cost seven times their local gas. The driver funds every account for about eight times the rehearsal figures and prints the resulting budget before it sends anything.

Before anything else the driver, and then every phase, checks that the endpoint serves the chain the network name stands for: 11155111 for `sepolia`, 31337 for `anvil`. Another name needs `EXPECTED_CHAIN_ID`.

The reference registries for this repository's Sepolia run are already deployed; their addresses are in `deployments/sepolia/references.json`, and the run reuses them.

## Accounts

Every account of the run is derived from one deployer key. The deployer of this repository's runs is

```text
0x4307c00dbF459267d727C28079fB13015C47701B
```

Its key is in the file `accf.env`, which was handed over separately and is not part of this repository. It is a throwaway key for a test network.

Fund the deployer with **0.1 Sepolia ETH**. With a base fee near zero and the default tip of 0.1 gwei the budget is about 0.041 ETH when the reference registries are reused and about 0.05 ETH when they are deployed; the driver refuses to start when the balance is below the budget it computes, and tells the amount.

## Steps on the host that runs it

Foundry (forge and cast) has to be on the PATH of the shell that runs the command.

1. Put `accf.env` at `~/accf.env`. It exports `DEPLOYER_PK` and `SEPOLIA_RPC_URL`. To create it by hand:

    ```sh
    cat > ~/accf.env <<'ENV'
    export DEPLOYER_PK=<the key from accf.env>
    export SEPOLIA_RPC_URL=https://sepolia.gateway.tenderly.co
    ENV
    ```

2. Clone the repository and run:

    ```sh
    git clone https://github.com/garyyang-finchip/ai-cell-completeness.git
    cd ai-cell-completeness
    source ~/accf.env
    bash scripts/evidence-run.sh sepolia
    ```

    The first build takes a few minutes. The run itself takes about twenty-five minutes: every transaction waits for the one before it.

3. The last lines of the output are the content of `deployments/sepolia/evidence.json` between `===== BEGIN` and `===== END`. Copy that block out of the terminal. It is small enough to paste in one piece.

If the base fee is far above normal the driver stops before sending anything; run it again later. `TIP_WEI` changes the priority fee, `ACCF_BASE_URI` the place the example documents are served from.

## After the run

From `evidence.json` the following are written and added to the repository as a delta: `deployments/sepolia/evidence.json`, `docs/sepolia-evidence.md` with the transactions and the state read back (the record of an earlier version moves to `docs/sepolia-evidence-<version>.md` and `deployments/sepolia/v<version>/`), the addresses in the README, and a note for the discussion topic. Contract verification on Sourcify is optional and can follow.

## Rehearsal on a local chain

```sh
anvil &
export DEPLOYER_PK=$(cast wallet private-key "test test test test test test test test test test test junk" 0)
export RPC_URL=http://127.0.0.1:8545
bash scripts/evidence-run.sh anvil
```

`deployments/anvil/evidence.json` in this repository is the report of the rehearsal of version 0.1.5 on a fresh chain. Running the command a second time on the same chain exercises the reuse of reference registries and of the records in them.

Authorizations granted in the run expire after thirty days. After that, the units whose statements depend on the authorization configuration evaluate as not complete, with `AUTHORIZATION_LAPSED`; that is the intended behavior, and `evidence.json` records the state at the end of the run.
