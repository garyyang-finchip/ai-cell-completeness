#!/usr/bin/env bash
# Runs the three worked cases of the specification on a network and records the result.
#
#   bash scripts/evidence-run.sh <anvil|sepolia>
#
#   DEPLOYER_PK    key of the funded deployer; every other account of the run is derived from it
#   RPC_URL        JSON-RPC endpoint of the network (SEPOLIA_RPC_URL is accepted as well)
#   TIP_WEI        priority fee per gas, default 100000000 (0.1 gwei)
#   ACCF_BASE_URI  where the example documents are served from; defaults to the repository's raw files
#   EXPECTED_CHAIN_ID  chain ID for a network name other than anvil, local, sepolia or mainnet
#
# The run writes references.json, state.json and evidence.json to deployments/<network>/. Gas limits
# come from the node, never from a local simulation. Nothing is sent unless the endpoint serves the
# chain the network name stands for and the deployer balance covers the whole run. Reference
# registries recorded in deployments/<network>/references.json are reused when their code is on the
# chain. If a run stops half way, run the same command again: it starts over with fresh contracts.
set -euo pipefail

NETWORK="${1:-anvil}"
RPC_URL="${RPC_URL:-${SEPOLIA_RPC_URL:-}}"
: "${DEPLOYER_PK:?set DEPLOYER_PK}"
: "${RPC_URL:?set RPC_URL}"
export NETWORK RPC_URL
cd "$(dirname "$0")/.."

[ -d lib/forge-std ] || bash scripts/setup.sh
mkdir -p "deployments/$NETWORK"

case "$NETWORK" in
  anvil|local) EXPECTED=31337 ;;
  sepolia) EXPECTED=11155111 ;;
  mainnet) EXPECTED=1 ;;
  *) EXPECTED="${EXPECTED_CHAIN_ID:?set EXPECTED_CHAIN_ID for network $NETWORK}" ;;
esac
CHAIN="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN" != "$EXPECTED" ]; then
  echo "the endpoint serves chain $CHAIN, but $NETWORK is chain $EXPECTED; nothing was sent"
  exit 1
fi

DEPLOYER="$(cast wallet address --private-key "$DEPLOYER_PK")"
BASE="$(cast base-fee --rpc-url "$RPC_URL")"
TIP="${TIP_WEI:-100000000}"
if [ "${#BASE}" -gt 10 ]; then
  echo "the base fee of $BASE wei is far above normal for a test network; try again later"
  exit 1
fi
# Every transaction of the run is sent with this fee cap: twice the base fee plus the tip.
MAXFEE=$(( BASE * 2 + TIP ))
export GAS_PRICE_WEI="$MAXFEE"

REFS="deployments/$NETWORK/references.json"
reuse=0
if [ -f "$REFS" ]; then
  reuse=1
  for member in kyaSchemes kya asfSpecifications asfBindings meditation; do
    address="$(sed -n "s/.*\"$member\": *\"\(0x[0-9a-fA-F]*\)\".*/\1/p" "$REFS")"
    if [ -z "$address" ] || [ "$(cast code "$address" --rpc-url "$RPC_URL")" = "0x" ]; then reuse=0; fi
  done
fi
# Gas each account of the run is funded for, and gas the deployer keeps for itself. The figures are
# about eight times what the run uses on a network without state-creation pricing (Sepolia charged
# about seven times as much as a local node for the same contract creations), which leaves room for
# networks that price new state by the byte.
export GAS_CONTROLLER_A=40000000 GAS_CONTROLLER_B=20000000 GAS_CONTROLLER_G=20000000
export GAS_ASSESSOR=170000000 GAS_AGENT_A=15000000 GAS_AGENT_B=25000000
ACTOR_GAS=$(( GAS_CONTROLLER_A + GAS_CONTROLLER_B + GAS_CONTROLLER_G + GAS_ASSESSOR + GAS_AGENT_A + GAS_AGENT_B ))
OWN_GAS=120000000
[ "$reuse" = 1 ] || OWN_GAS=$(( OWN_GAS + 90000000 ))
NEED=$(( (ACTOR_GAS + OWN_GAS) * MAXFEE ))
HAVE="$(cast balance "$DEPLOYER" --rpc-url "$RPC_URL")"
echo "network   $NETWORK (chain $CHAIN)"
echo "deployer  $DEPLOYER"
echo "base fee  $BASE wei, tip $TIP wei, fee cap $MAXFEE wei per gas"
echo "balance   $HAVE wei"
echo "budget    $NEED wei"
if [ "${#HAVE}" -lt "${#NEED}" ] || { [ "${#HAVE}" -eq "${#NEED}" ] && [ "$HAVE" \< "$NEED" ]; }; then
  echo "the deployer balance is below the budget of this run; nothing was sent"
  echo "fund $DEPLOYER up to the budget and run again"
  exit 1
fi

# The test files are left out of the build: the run does not need them.
run() {
  echo "== $1 $2"
  forge script "script/$1.s.sol" --sig "$2()" --rpc-url "$RPC_URL" --skip "*.t.sol" --broadcast --slow \
    --skip-simulation --with-gas-price "$MAXFEE" --priority-gas-price "$TIP" --timeout 600
}

if [ "$reuse" = 1 ]; then echo "== reference registries reused from $REFS"; else run ACCFReferences deploy; fi
run ACCFEvidence deploy
run ACCFEvidence caseA1
run ACCFEvidence caseA2
run ACCFEvidence caseB1
run ACCFEvidence caseB2
run ACCFEvidence caseC1
run ACCFEvidence caseC2

echo "== report"
forge script script/ACCFEvidence.s.sol --sig "report()" --rpc-url "$RPC_URL" --skip "*.t.sol"
LEFT="$(cast balance "$DEPLOYER" --rpc-url "$RPC_URL")"
echo "deployer balance after the run: $LEFT wei"
echo "===== BEGIN deployments/$NETWORK/evidence.json ====="
cat "deployments/$NETWORK/evidence.json"
echo
echo "===== END deployments/$NETWORK/evidence.json ====="
