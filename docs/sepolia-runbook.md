# Sepolia evidence run

The evidence run executes the three worked cases of the specification on Sepolia and records the result. It is one command. It deploys fresh contracts every time, so a run that stopped half way is simply run again.

## What the run does

| Phase | Transactions | What happens |
| --- | --- | --- |
| `ACCFReferences deploy` | 7 | Deploys the reference registries of ERC-8419, ERC-8468 and ERC-8490 that the adapters read, with the two libraries one of them links |
| `ACCFEvidence deploy` | 15 | Deploys the three ACCF registries, the three adapters and the example consumer; publishes the reference profile; registers the policy; funds the six other accounts |
| `caseA1` | 9 | Registers the unit, creates its assertion, safety binding and maintenance enrollment, issues six statements; the unit is cell-complete |
| `caseA2` | 4 | Suspends and resumes the safety binding (a lapse outside the manifest); upgrades the model; reassesses the five affected requirements |
| `caseB1` | 5 | Declares a derivation allowance, derives a child with a grant, registers the later successor, reassesses the parent's boundary |
| `caseB2` | 5 | Assesses the child on its own period; the child is succeeded by the other unit and retired |
| `caseC1` | 17 | Registers a group, two memberships, the group's own assessment; an interaction between the members with one recorded refusal and a receipt |
| `caseC2` | 3 | A member leaves; the group is assessed again on its changed boundary |
| `report` | 0 | Reads the final state back from the chain, checks it, writes `deployments/sepolia/evidence.json` |

Sixty-five transactions in the rehearsal on a local chain, about 47 million gas without state-creation pricing. On a network that prices new state by the byte the same run uses several times that. The driver funds every account for about seven times the rehearsal figures and prints the resulting budget before it sends anything.

## Accounts

Every account of the run is derived from one deployer key. The deployer for this repository's first run is

```text
0x4307c00dbF459267d727C28079fB13015C47701B
```

Its key is in the file `accf.env`, which was handed over separately and is not part of this repository. It is a throwaway key for a test network.

Fund the deployer with **0.1 Sepolia ETH**. With a base fee near zero and the default tip of 0.1 gwei the budget is about 0.04 ETH; the driver refuses to start when the balance is below the budget it computes, and tells the amount.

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

    The first build takes a few minutes. The run itself takes about twenty minutes: every transaction waits for the one before it.

3. The last lines of the output are the content of `deployments/sepolia/evidence.json` between `===== BEGIN` and `===== END`. Copy that block out of the terminal. It is small enough to paste in one piece.

If the base fee is far above normal the driver stops before sending anything; run it again later. `TIP_WEI` changes the priority fee, `ACCF_BASE_URI` the place the example documents are served from.

## After the run

From `evidence.json` the following are written and added to the repository as a delta: `deployments/sepolia/evidence.json`, `docs/sepolia-evidence.md` with the transactions and the state read back, the addresses in the README, and a note for the discussion topic. Contract verification on Sourcify is optional and can follow.

## Rehearsal on a local chain

```sh
anvil &
export DEPLOYER_PK=$(cast wallet private-key "test test test test test test test test test test test junk" 0)
export RPC_URL=http://127.0.0.1:8545
bash scripts/evidence-run.sh anvil
```

`deployments/anvil/evidence.json` in this repository is the report of that rehearsal.
