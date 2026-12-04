#!/usr/bin/env bash
# Tears down the lab that setup.sh made in ./.lab: removes what dirctl install wrote, stops the
# three Directory Nodes and the platform schema, and removes the lab folder.
#
# Usage: source "$DEMO/teardown.sh"
#
# Source it in the terminal that ran the lab: it returns that terminal to this demo's folder and
# clears the lab's environment. In a new terminal, source it from this demo's folder.

# --- the lab to remove: the one this terminal set up, or the one in this folder ---
DEMO="${DEMO:-$PWD}"
LAB="${LAB:-$DEMO/.lab}"
if [ ! -d "$LAB" ]; then
  echo "No lab at $LAB. Source teardown.sh from this demo's folder" >&2
  return 1
fi

# Every step runs even when an earlier one fails, so a half-finished lab is removed too
(
  cd "$LAB" || exit

  # --- what install wrote into the lab folder, removed through its manifest ---
  bin/dirctl install uninstall release-notes --project --yes
  bin/dirctl install uninstall repo-wiki --project --yes

  # --- the three nodes and the schema server ---
  for node in platform partner laptop; do
    bin/dirctl daemon stop --data-dir "$node"
  done
  docker rm -f caipe-oasf
)

# --- the lab folder ---
cd "$DEMO" && rm -rf "$LAB" && echo "lab removed"

# --- this terminal's environment, as it was before the setup ---
PATH="${PATH//"$LAB/bin:"/}"
unset DEMO LAB PLATFORM PARTNER LAPTOP PLATFORM_CATALOG PLATFORM_SCHEMA \
  DIRECTORY_CLIENT_AUTH_MODE COSIGN_PASSWORD
