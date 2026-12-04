#!/usr/bin/env bash
# Sets up the lab in ./.lab: copies this demo's example files,
# downloads dirctl, dir-mcp and the skill scanner, starts the platform schema, and starts the
# three Directory Nodes, each from its own config. Anything from an earlier run is removed first, so every node starts
# empty.
#
# Usage: source setup.sh
#
# Source it in the terminal that runs the lab: it leaves that terminal in the lab
# folder, with the tools on the PATH and each node's address in a variable.
#
# Needs: Docker (running), cosign, jq, curl, uv and internet access. Steps 5.2 and 6 of the lab also
# need the Claude Code CLI, signed in, and Node.js with npx.

# --- this terminal's environment: the tools, and each node's address ---
# Source this script from the demo directory.
DEMO="$PWD"
LAB="$PWD/.lab"
export DEMO LAB
case ":$PATH:" in
  *":$LAB/bin:"*) ;;
  *) export PATH="$LAB/bin:$PATH" ;;
esac
export PLATFORM=127.0.0.1:18888 PARTNER=127.0.0.1:28888 LAPTOP=127.0.0.1:38888
export PLATFORM_CATALOG=http://127.0.0.1:18889 PLATFORM_SCHEMA=http://127.0.0.1:18080
export DIRECTORY_CLIENT_AUTH_MODE=insecure
export COSIGN_PASSWORD=   # the lab's team key has no password

# The setup runs in a subshell, so its first failure stops it without closing this terminal
(
  set -euo pipefail

  # --- the lab folder, with this demo's example files; anything from an earlier run removed ---
  mkdir -p "$LAB/bin" && cd "$LAB"
  docker rm -f caipe-oasf > /dev/null 2>&1 || true
  for node in platform partner laptop; do
    bin/dirctl daemon stop --data-dir "$node" > /dev/null 2>&1 || true
  done
  rm -rf platform partner laptop oasf imported agent-checkout .claude .mcp.json \
    platform-tools.key platform-tools.pub
  cp -R "$DEMO"/{platform-tools,private-tools,nodes,schema} .

  # --- the tools: dirctl v1.9.2 and dir-mcp v1.3.9 for this OS and CPU ---
  OS=$(uname -s | tr '[:upper:]' '[:lower:]')
  ARCH=$(uname -m | sed -e 's/x86_64/amd64/' -e 's/aarch64/arm64/')
  [ -x bin/dirctl ] || { curl -fsSL -o bin/dirctl \
    "https://github.com/agntcy/dir/releases/download/v1.9.2/dirctl-$OS-$ARCH" && chmod +x bin/dirctl; }
  [ -x bin/dir-mcp ] || { curl -fsSL -o bin/dir-mcp \
    "https://github.com/agntcy/dir-mcp/releases/download/v1.3.9/mcp-server-$OS-$ARCH" && chmod +x bin/dir-mcp; }

  # --- the skill scanner v2.3.2, in its own Python environment and on the nodes' PATH. The nodes
  #     run it on every Agent Skill they hold ---
  [ -x bin/skill-scanner ] || {
    uv venv --quiet --python 3.13 scanner
    uv pip install --quiet --python scanner/bin/python cisco-ai-skill-scanner==2.3.2
    ln -sf "$PWD/scanner/bin/skill-scanner" bin/skill-scanner
  }

  # --- the Platform Tools team's key pair, for signing ---
  cosign generate-key-pair --output-key-prefix platform-tools > /dev/null 2>&1 \
    || { echo "cosign could not create the Platform Tools key pair" >&2; exit 1; }

  # --- the platform schema: OASF 1.1.0 plus the CAIPE extension ---
  mkdir -p oasf
  curl -fsSL https://codeload.github.com/agntcy/oasf/tar.gz/refs/tags/v1.1.3 \
    | tar -xz -C oasf --strip-components=2 oasf-1.1.3/schema

  docker run \
    --detach \
    --name caipe-oasf \
    --publish 127.0.0.1:18080:8080 \
    --volume "$PWD/oasf:/app/schema:ro" \
    --volume "$PWD/schema:/app/schema/extensions:ro" \
    ghcr.io/agntcy/oasf-server:v2.0.0 > /dev/null

  curl -s "$PLATFORM_SCHEMA/api/extensions" \
    --retry 60 \
    --retry-delay 1 \
    --retry-all-errors \
    | jq -r 'keys[]'

  # --- the three nodes, each from its config. The partner joins the peer network through the
  #     platform, its bootstrap peer, whose peer ID is known once the platform has started ---
  nohup dirctl daemon start --config nodes/platform.yaml --data-dir platform > platform.log 2>&1 &
  until grep -q "Daemon ready" platform.log; do sleep 1; done
  PLATFORM_PEER=$(grep -o 'peerID=[^ ]*' platform.log | head -1 | cut -d= -f2)
  DIRECTORY_DAEMON_SERVER_ROUTING_BOOTSTRAP_PEERS="/ip4/127.0.0.1/tcp/18999/p2p/$PLATFORM_PEER" \
    nohup dirctl daemon start --config nodes/partner.yaml --data-dir partner > partner.log 2>&1 &
  nohup dirctl daemon start --config nodes/laptop.yaml --data-dir laptop > laptop.log 2>&1 &
  for node in platform partner laptop; do
    until grep -q "Daemon ready" "$node.log"; do sleep 1; done
    echo "$node ready"
  done
)

# Checked on its own line: inside an || or if, the subshell would not stop at its first failure
if [ $? -ne 0 ]; then
  echo "The setup failed. Fix the cause, then source setup.sh again" >&2
  return 1
fi

cd "$LAB"
