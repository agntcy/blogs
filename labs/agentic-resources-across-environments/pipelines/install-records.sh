#!/usr/bin/env bash
# Installs the skills and MCP servers a project lists in records.txt into its checkout, for an AI
# agent that runs later in the same job, but only when every record is owned and signed by a
# signer the job trusts.
#
# Usage: install-records.sh [project folder, default .]
#
# records.txt holds one name:version per line; blank lines and # comments are skipped. The agent
# then finds each skill in .claude/skills/<name>/SKILL.md and each MCP server in .mcp.json.
#
# Environment:
#   DIRECTORY_CLIENT_SERVER_ADDRESS   the platform's Directory Node
#   SIGNER_KEY                        trust records signed with this cosign public key, or
#   SIGNER_ISSUER, SIGNER_SUBJECT     trust records signed keyless by this OIDC issuer and subject
#                                     (regular expressions)
set -euo pipefail

project="${1:-.}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
touch "$work/cids.txt"

# The signer to trust
if [ -n "${SIGNER_KEY:-}" ]; then
  set -- --key "$SIGNER_KEY"
elif [ -n "${SIGNER_ISSUER:-}" ] && [ -n "${SIGNER_SUBJECT:-}" ]; then
  set -- --oidc-issuer "$SIGNER_ISSUER" --oidc-subject "$SIGNER_SUBJECT"
else
  echo "Set SIGNER_KEY, or SIGNER_ISSUER and SIGNER_SUBJECT" >&2
  exit 1
fi

# 1. Each record: on the platform, owned by a team, and signed by the trusted signer
refused=0
while IFS= read -r line <&3 || [ -n "$line" ]; do
  ref="$(printf '%s' "${line%%#*}" | tr -d '[:space:]')"
  [ -n "$ref" ] || continue

  cid="$(dirctl search --name "${ref%%:*}" --version "${ref#*:}" --limit 1 --output json \
    | jq -r '.[0] // empty')"
  if [ -z "$cid" ]; then
    printf '%-8s %-20s %s\n' refused "$ref" "not on the platform"
    refused=$((refused + 1))
    continue
  fi

  team="$(dirctl pull "$cid" --output json \
    | jq -r '.modules[]? | select(.name == "core/caipe_platform") | .data.team // empty')"
  signature="$(dirctl verify "$cid" "$@" --output json \
    | jq -r 'if .success then "trusted" else .errorMessage end')"

  if [ -n "$team" ] && [ "$signature" = trusted ]; then
    printf '%-8s %-20s team=%-15s signature=%s\n' ok "$ref" "$team" "$signature"
    echo "$cid" >> "$work/cids.txt"
  else
    printf '%-8s %-20s team=%-15s signature=%s\n' refused "$ref" "${team:-none}" "$signature"
    refused=$((refused + 1))
  fi
done 3< "$project/records.txt"

if [ "$refused" -gt 0 ]; then
  echo "$refused record(s) refused; nothing installed" >&2
  exit 1
fi

# 2. Each record written into the checkout: a skill as its SKILL.md, an MCP server into .mcp.json
while IFS= read -r cid <&3; do
  record="$(dirctl pull "$cid" --output json)"
  name="$(jq -r .name <<< "$record")"
  if jq -e 'any(.modules[]; .name == "core/language_model/agentskills")' <<< "$record" > /dev/null; then
    mkdir -p "$project/.claude/skills/$name"
    dirctl export "$cid" \
      --format agent-skill \
      --output-file "$project/.claude/skills/$name/SKILL.md" > /dev/null
    echo "installed skill  .claude/skills/$name/SKILL.md"
  fi
  if jq -e 'any(.modules[]; .name == "integration/mcp")' <<< "$record" > /dev/null; then
    dirctl export "$cid" \
      --format mcp-claudecode \
      --output-file "$work/mcp-$name.json" > /dev/null
    echo "installed mcp    .mcp.json: $name"
  fi
done 3< "$work/cids.txt"

# The MCP servers merged into .mcp.json, next to any servers already there
if ls "$work"/mcp-*.json > /dev/null 2>&1; then
  [ -f "$project/.mcp.json" ] || echo '{}' > "$project/.mcp.json"
  jq -s '{mcpServers: (map(.mcpServers // {}) | add)}' \
    "$project/.mcp.json" "$work"/mcp-*.json > "$work/merged.json"
  mv "$work/merged.json" "$project/.mcp.json"
fi
