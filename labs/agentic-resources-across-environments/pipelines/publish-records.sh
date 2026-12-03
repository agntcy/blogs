#!/usr/bin/env bash
# Publishes a team repository's skills and MCP servers to the platform: imports each one as an
# OASF record, adds the platform fields, then pushes the ones the platform does not hold yet,
# signed when a key is given.
#
# Usage: publish-records.sh [repository folder, default .]
#
# The repository holds:
#   import.config.yaml   the authors, and a fixed OASF skill and domain, so no LLM is needed
#   skills/<name>/       one folder per skill, with its SKILL.md
#   mcp/<name>.json      one MCP server.json per server
#
# Environment:
#   DIRECTORY_CLIENT_SERVER_ADDRESS   the platform's Directory Node
#   OWNER, TEAM, VISIBILITY           the platform fields every record carries
#   SIGNING_KEY                       optional cosign key, a file or env://VAR. Without one the
#                                     records are pushed unsigned, for the workflow's keyless step
#   GITHUB_OUTPUT                     set by GitHub Actions; the new CIDs become the step's "cids"
set -euo pipefail

repo="${1:-.}"
config="$repo/import.config.yaml"
: "${OWNER:?set OWNER to the person accountable for the records}"
: "${TEAM:?set TEAM to the team that owns the records}"
: "${VISIBILITY:?set VISIBILITY to team, org or partners}"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# 1. Each skill folder and MCP server.json, imported as an OASF record, without publishing it
for skill in "$repo"/skills/*/; do
  [ -f "$skill/SKILL.md" ] || continue
  dirctl import --config "$config" \
    --type agent-skill \
    --file-path "$skill" \
    --dry-run \
    --output-dir "$work/imported" > /dev/null
done
if [ -d "$repo/mcp" ]; then
  dirctl import --config "$config" \
    --type mcp \
    --file-path "$repo/mcp" \
    --dry-run \
    --output-dir "$work/imported" > /dev/null
fi
if ! ls "$work"/imported/*.json > /dev/null 2>&1; then
  echo "No skills/*/SKILL.md or mcp/*.json in $repo" >&2
  exit 1
fi

# 2. The platform fields, added to every record as the CAIPE module
jq -s \
  --arg owner "$OWNER" \
  --arg team "$TEAM" \
  --arg visibility "$VISIBILITY" \
  'sort_by(.name) | map(.modules += [{
     name: "core/caipe_platform", id: 9970101,
     data: {owner: $owner, team: $team, visibility: $visibility}
   }])' "$work"/imported/*.json > "$work/platform.json"

# 3. Only what is new: a name and version the platform already holds is never replaced
jq -c '.[]' "$work/platform.json" > "$work/all.jsonl"
: > "$work/new.jsonl"
while IFS= read -r record <&3; do
  ref="$(jq -r '"\(.name):\(.version)"' <<< "$record")"
  found="$(dirctl search --name "${ref%%:*}" --version "${ref#*:}" --limit 1 --output json \
    | jq -r '.[0] // empty')"
  if [ -n "$found" ]; then
    echo "skipped   $ref, already on the platform"
  else
    echo "$record" >> "$work/new.jsonl"
  fi
done 3< "$work/all.jsonl"
[ -s "$work/new.jsonl" ] || exit 0
jq -s . "$work/new.jsonl" > "$work/platform.json"

# 4. Every new record pushed, and signed with the key when there is one
if [ -n "${SIGNING_KEY:-}" ]; then
  set -- --sign --key "$SIGNING_KEY"
else
  set --
fi
status=0
dirctl import --config "$config" \
  --type oasf \
  --file-path "$work/platform.json" \
  --output-cids "$work/cids.txt" \
  "$@" > "$work/summary.txt" || status=$?

# 5. What was published, and its CIDs for the keyless signing step
touch "$work/cids.txt"
while IFS= read -r cid <&3; do
  echo "published $(dirctl pull "$cid" --output json | jq -r '"\(.name):\(.version)"') $cid"
done 3< "$work/cids.txt"
if [ -n "${GITHUB_OUTPUT:-}" ]; then
  { echo "cids<<EOF"; cat "$work/cids.txt"; echo "EOF"; } >> "$GITHUB_OUTPUT"
fi

# A record the platform refused fails the job, with the import's own report
if [ "$status" -ne 0 ] || ! grep -q '^Failed: *0$' "$work/summary.txt"; then
  cat "$work/summary.txt" >&2
  echo "The platform refused a record" >&2
  exit 1
fi
