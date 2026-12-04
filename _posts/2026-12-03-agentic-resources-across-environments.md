---
layout: post
title: "Agentic Resources Across Environments"
date: 2026-12-03 09:00:00 +0000
author: Ramiz Polic
author_url: https://github.com/ramizpolic
categories: technical
tags: [directory, oasf, dirctl, mcp, agent-skills, federation, developer-experience]
mermaid: true
---

Teams need a simple way to share and find agentic resources, whether they run locally, belong to
their organization, or come from partners. AGNTCY connects these resources across platforms so
people and applications can discover what is available and use it in their workflows.

Teams publish resources through their existing tools and workflows. Each resource is described
once in a standard format, making it discoverable through different interfaces
without maintaining separate listings. This lab demonstrates that approach across local,
organizational, and federated environments.

<!--more-->

> The lab is used to demonstrate the capabilities of AGNTCY in a controlled environment, allowing
> the reader to follow along and gain hands-on experience.

## Architecture

```mermaid
flowchart LR
    subgraph LOCAL["Your machine · local"]
        YOU["You"]
        HARNESS["Harness"]
        LAPTOP[("Laptop<br/>Directory Node")]
        LOCAL_POLICY["Local policy"]
    end
    subgraph ORG["Your organization · platform"]
        TEAMS["Teams / Apps / Agents"]
        PLATFORM[("Platform<br/>Directory Node")]
        PLATFORM_POLICY["Platform policy"]
    end
    subgraph PARTNER_ORG["Partner organization · federated"]
        PARTNER[("Partner<br/>Directory Node")]
        PARTNER_POLICY["Partner organization policy"]
    end

    LOCAL_POLICY -- "manage" --> LAPTOP
    PLATFORM_POLICY -- "manage" --> PLATFORM
    PARTNER_POLICY -- "manage" --> PARTNER

    YOU -- "via CLI" --> LAPTOP
    HARNESS -- "via MCP" --> LAPTOP
    PLATFORM -- "sync" --> LAPTOP
    TEAMS -- "publish, sign" --> PLATFORM
    PLATFORM -. "announce" .-> PARTNER
    PLATFORM -- "sync" --> PARTNER
```

Your harness talks only to the node on your machine. From there, it can access local resources and synchronize with the platform and federated nodes as needed.

| Mode | What it is for |
| --- | --- |
| **Local** | Your own resources, plus a copy of the organization's, next to your harness |
| **Platform** | One catalog that teams publish to. It admits only records that satisfy platform policies |
| **Federated** | Finds what the platform announces on the peer network, and copies it with its signature |

---

## 1. Set up the environment

The setup script initializes the lab environment by setting up the necessary tools, services, and environment configuration that are required for this lab. Everything it starts runs on your machine.

**Prerequisites**

- Docker, running
- `cosign`, `jq`, `curl` and `uv`
- Internet access: the setup downloads `dirctl`, `dir-mcp`, the skill scanner, the OASF schema, and container images
- Claude Code CLI (`claude`), signed in
- Node.js with `npx`, as the `repo-wiki` record starts a third-party MCP server through `npx mcp-remote`

The lab's files live in the `labs/agentic-resources-across-environments` folder of [this blog's repository](https://github.com/agntcy/blogs):

| File | What it is |
| --- | --- |
| `nodes/` | Configuration for each node: `platform.yaml`, `partner.yaml` and `laptop.yaml` |
| `schema/caipe/` | Sample OASF extension for the CAIPE platform module |
| `platform-tools/` | Sample platform team repository with agentic resources |
| `private-tools/` | Sample local tools repository with agentic resources |
| `pipelines/` | The CI/CD workflows, and the sample scripts they run |

**Input**

```bash
git clone --depth 1 https://github.com/agntcy/blogs
cd blogs/labs/agentic-resources-across-environments
source setup.sh
```

**Output**

```text
caipe
platform ready
partner ready
laptop ready
```

**What this shows:** the setup shows how a sample environment can be configured, alongside tools, deployments, and schemas required for the lab.

---

## 2. Publish

There are three ways to publish to the platform: from the CLI, from CI/CD, and directly from applications via SDKs.

### 2.1 From the CLI

**When:** a team publishes agentic resources they would like to share: a skill folder with its `SKILL.md`, an MCP server with `server.json`, or an A2A `card.json`.

This is done with `dirctl import`, which turns each input into an OASF record. As the platform requires additional data, the team also adds the `core/caipe_platform` module to each record before pushing and signing them.

> **NOTE**: Embedding additional modules during import is not yet possible, and in this example this is done manually with `jq` after the initial import.

**Input**

```bash
# 1. The team's skill and MCP server, each turned into an OASF record in imported/
dirctl --server-addr "$PLATFORM" import \
  --config platform-tools/import.config.yaml \
  --type agent-skill \
  --file-path platform-tools/skills/release-notes \
  --dry-run \
  --output-dir imported > /dev/null

dirctl --server-addr "$PLATFORM" import \
  --config platform-tools/import.config.yaml \
  --type mcp \
  --file-path platform-tools/mcp/repo-wiki.json \
  --dry-run \
  --output-dir imported > /dev/null

# 2. The platform fields added to both: release-notes is meant for partners too, repo-wiki for the org
#
# This is a workaround for now, until embedding modules during import is supported.
jq -s 'sort_by(.name) | map(.modules += [{
         name: "core/caipe_platform", id: 9970101,
         data: {owner: "alice@example.com", team: "platform-tools",
                visibility: (if .name == "release-notes" then "partners" else "org" end)}
       }])' imported/*.json > platform.json

# 3. Both records signed with the team's key and pushed to the platform
dirctl --server-addr "$PLATFORM" import \
  --config platform-tools/import.config.yaml \
  --type oasf \
  --file-path platform.json \
  --sign \
  --key platform-tools.key \
  --output-cids published.txt | grep -e Imported -e Failed

# 4. Anyone with the team's public key checks each one
for cid in $(cat published.txt); do
  dirctl --server-addr "$PLATFORM" verify "$cid" --key platform-tools.pub | head -1
done
```

**Output**

```text
Imported:        2
Failed:          0
Record signature is: trusted
Record signature is: trusted
```

**What this shows:** a team owns its agentic resources, while the platform enables others to discover and use them from one place.

> **NOTE:** the lab signs with a key pair. Signing also works without a key: leave out `--key`, and `dirctl` signs with your OIDC identity through Sigstore, after a sign-in in your browser. The workflow in 2.2 signs the same way on GitHub, as the workflow itself.

### 2.2 From CI/CD

**When:** a project publishes artifacts (e.g. on every merge) such as agentic resources, with no person and no stored key involved.

The sample pipeline demonstrates how agentic resources are published automatically. A reusable GitHub workflow manages the full cycle of importing, signing, and publishing records to the platform from the repository associated with an agentic artifact such as an MCP server or an Agent Skill. In the lab, the workflow's script runs from your terminal and signs with the team's key; on GitHub, the workflow signs keyless with its own identity.

**Input**

```bash
# The workflow's script on the team's repository, signing with the team's key
DIRECTORY_CLIENT_SERVER_ADDRESS="$PLATFORM" \
OWNER=alice@example.com \
TEAM=platform-tools \
VISIBILITY=org \
SIGNING_KEY=platform-tools.key \
  "$DEMO/pipelines/publish-records.sh" platform-tools
```

**Output**

```text
skipped   release-notes:1.0.0, already on the platform
skipped   repo-wiki:1.0.0, already on the platform
published pr-review:1.0.0 baearei…
```

**What this shows:** publishing becomes part of the team's delivery. The release pipeline publishes managed agentic resources, and the workflow's own identity signs it.

### 2.3 From applications

**When:** an application needs to publish agentic resources directly to the platform.

The application may want to publish agentic resources during its operation (e.g. dynamically produced Agent Skills), or may want to self-register itself (e.g. as an A2A server) so that others can discover, install, or delegate tasks to it.

This is handled using the provided SDKs, which allow applications to interact with Directory Node programmatically, including publishing agentic resources and self-registering as services.

An example is available at [agntcy/dir/server/skill](https://github.com/agntcy/dir/tree/main/server/skill).

---

## 3. Keep resources local, or share them

**When:** you decide who a resource is for.

| Meant for | Where the record goes |
| --- | --- |
| Only you | Your laptop's node |
| Your organization | The platform's node, with the platform fields |
| Across organizations | The platform's node, announced on the peer network ([4.2](#42-a-partner-discovers-across-organizations)) |

**Input**

```bash
# Only you: your own skill, imported into your laptop's node
dirctl --server-addr "$LAPTOP" import \
  --config platform-tools/import.config.yaml \
  --type agent-skill \
  --file-path private-tools/my-notes | grep Imported

# The platform refuses it: it carries no platform fields
dirctl --server-addr "$PLATFORM" import \
  --config platform-tools/import.config.yaml \
  --type agent-skill \
  --file-path private-tools/my-notes | grep -e Imported -e CEL

# What each node holds
echo "laptop:   $(dirctl --server-addr "$LAPTOP" search --format record --output json \
  | jq -r '[.[].data.name] | sort | join(", ")')"
echo "platform: $(dirctl --server-addr "$PLATFORM" search --format record --output json \
  | jq -r '[.[].data.name] | sort | join(", ")')"
```

**Output**

```text
Imported:        1
Imported:        0
  - failed to receive: rpc error: code = InvalidArgument desc = record validation failed: [ERROR: CEL expression evaluated to false: record.modules.exists(m, m.name == "core/caipe_platform")]
laptop:   my-notes
platform: pr-review, release-notes, repo-wiki
```

**What this shows:** a node holds what was put on it. Your laptop takes anything you push to it; the platform takes only records with its fields, and those are what the organization sees.

---

## 4. Modes in action

### 4.1 Synchronize records you need locally

**When:** you want the organization's resources next to your harness, even when the platform is out of reach.

**Input**

```bash
# Your laptop's node copies everything the platform holds
SYNC_ID=$(dirctl --server-addr "$LAPTOP" sync create "$PLATFORM" -o raw)

until dirctl --server-addr "$LAPTOP" sync status "$SYNC_ID" -o raw \
  | grep -q 'SYNC_STATUS_COMPLETED'; do sleep 10; done

# The copies are searchable a few seconds after the sync completes: wait for all four records
until [ "$(dirctl --server-addr "$LAPTOP" search --output raw | wc -l)" -ge 4 ]; do sleep 2; done

# Your node then checks each signature and scans each skill: wait for the team's two skills
until dirctl --server-addr "$LAPTOP" search --trusted --safe --output json \
        | jq -e 'length >= 2' > /dev/null; do
  sleep 2
done

# Everything on your laptop now: yours, and the organization's with their team
dirctl --server-addr "$LAPTOP" search \
  --format record \
  --output json \
  | jq -r '.[].data | "\(.name): \((.modules[] | select(.name == "core/caipe_platform")
      | "team \(.data.team)") // "yours")"' \
  | sort
```

**Output**

```text
my-notes: yours
pr-review: team platform-tools
release-notes: team platform-tools
repo-wiki: team platform-tools
```

**What this shows:** your node holds your own resources and a copy of the organization's, with the same CIDs and signatures. Your harness reads them all from one place.

> **NOTE:** a sync copies once; it is not a live cache. Later records arrive with the next sync, or by autosync, which follows only what the platform announces.

### 4.2 A partner discovers across organizations

**When:** the platform shares chosen resources with another organization, such as records marked with `partners` through the platform module data.

**Input**

```bash
# The platform announces release-notes on the peer network
dirctl --server-addr "$PLATFORM" routing publish \
  "$(dirctl --server-addr "$PLATFORM" search --name release-notes --output raw)" > /dev/null

# The partner searches the network for Agent Skills
until dirctl --server-addr "$PARTNER" routing search \
        --module core/language_model/agentskills \
        --output json \
        | jq -er '.[] | "skill \(.record_ref.cid) from \(.peer.addrs | join(" "))"'; do
  sleep 2
done

# The partner searches the network for MCP servers
dirctl --server-addr "$PARTNER" routing search --module integration/mcp

# The partner copies what it found
SYNC_ID=$(dirctl --server-addr "$PARTNER" routing search \
  --module core/language_model/agentskills \
  --output json \
  | dirctl --server-addr "$PARTNER" sync create --stdin -o raw)

until dirctl --server-addr "$PARTNER" sync status "$SYNC_ID" -o raw \
  | grep -q 'SYNC_STATUS_COMPLETED'; do sleep 10; done

# The partner verifies the record came from the platform. A copied record's signature arrives
# a few seconds after the record, so the check repeats until it passes
until dirctl --server-addr "$PARTNER" verify \
        "$(dirctl --server-addr "$PARTNER" search --name release-notes --output raw)" \
        --key platform-tools.pub | grep ': trusted'; do
  sleep 2
done
```

**Output**

```text
skill baearei… from /dir/127.0.0.1:18888
No remote records found
Record signature is: trusted
```

**What this shows:** the platform announces a record once. Another organization's node finds it on the network, copies it with its signature and checks who signed it. Your `repo-wiki` and `my-notes` stay unseen, because nobody announced them.

> **NOTE:** In this lab, the nodes peer and copy without authentication. Trust between organizations comes from SPIFFE, which requires a configured SPIRE server.

---

## 5. Discover

Discovering agentic resources can be done through different interfaces depending on who or what is asking. People may use the CLI, applications may rely on SDKs, while agents and harnesses may interact over MCP.

### 5.1 With the CLI

**When:** you look for a resource from a terminal or a script.

**Input**

```bash
# Find skills on your laptop's node that you can trust, in one query:
#   --trusted   provenance: the record has a signature that verifies
#   --safe      scans: a security scanner checked the record and reported it safe
#   --module    type: the record is an Agent Skill
dirctl --server-addr "$LAPTOP" search \
  --trusted \
  --safe \
  --module core/language_model/agentskills \
  --format record \
  --output json \
  | jq -r 'map(.data) | sort_by(.name)[] | "\(.name): \(.description)"'
```

**Output**

```text
pr-review: Reviews a pull request against the team's checklist and lists what must change before merge.
release-notes: Drafts release notes from merged pull requests, grouped by feature, fix and breaking change.
```

Your node holds four records, and each filter leaves some of them out:

| Filter | Leaves out | Why |
| --- | --- | --- |
| `--trusted` | `my-notes` | You never signed it |
| `--safe` | `repo-wiki` | It was not scanned: the lab runs the skill scanner only |
| `--module` | `repo-wiki` | It is an MCP server |

**What this shows:** one query combines whether a record is signed, whether it was scanned, and what kind of resource it is.

> **NOTE:** `--trusted` tells you that a signature verifies, not who signed. To check the signer, verify the record against the team's public key, as in 2.1, or against an OIDC identity when it was signed without a key: `dirctl verify <cid> --oidc-issuer <issuer> --oidc-subject <identity>`.

### 5.2 With MCP, in a Harness

**When:** you ask your coding agent what you can use.

This allows harnesses to interact with the Directory Node through the MCP protocol, enabling them to discover and use agentic resources programmatically.

**Input**

```bash
# dir-mcp, added to Claude Code for this folder, pointed at your laptop's node
claude mcp add agntcy-dir \
  --scope project \
  -e DIRECTORY_CLIENT_SERVER_ADDRESS="$LAPTOP" \
  -e DIRECTORY_CLIENT_AUTH_MODE=insecure \
  -e DIR_MCP_DAEMON=false \
  -e OASF_API_VALIDATION_SCHEMA_URL="$PLATFORM_SCHEMA" \
  -- "$LAB/bin/dir-mcp"

# Run a claude prompt to check available agentic resources
claude -p "using the agntcy-dir MCP server, show me all trusted agent skills" \
  --mcp-config .mcp.json \
  --allowedTools "mcp__agntcy-dir"
```

**Output**

```text
Added stdio MCP server agntcy-dir with command: …/.lab/bin/dir-mcp  to project config
File modified: …/.lab/.mcp.json

# Agent skills in the agntcy-dir
The directory has **4 records**...
| Skill | Version | What it does | Visibility |
```

**What this shows:** your agent finds your own resources and the organization's through its local node, over a standard protocol.

### 5.3 With AI Catalog or ARD APIs

**When:** an agent or tool that speaks no Directory API wants to discover resources over HTTP.

**Input**

```bash
# The platform's AI Catalog, from its well-known URL
curl -s "$PLATFORM_CATALOG/.well-known/ai-catalog.json" \
  | jq -r '.entries[].displayName'

# The MCP Servers catalog, from its link: each entry's trust status and trust manifest
curl -s "$(curl -s "$PLATFORM_CATALOG/.well-known/ai-catalog.json" \
    | jq -r '.entries[] | select(.displayName == "MCP Servers") | .url')" \
  | jq -r '.entries[] | [.displayName,
      "trusted=\(.extensions["org.agntcy.dir.trust.v1.Status"].trusted)",
      "trustManifest=\(.trustManifest.attestations | map(.type) | join(","))"] | join("  ")'
```

**Output**

```text
A2A Agents
MCP Servers
Agent Skills
Agent Skill Bundles
repo-wiki  trusted=true  trustManifest=publisher-identity
```

**What this shows:** the platform also publishes its catalog in an open format, from a well-known URL. Each signed entry carries the record's content, its trust status, and a trust manifest that holds the team's signature.

---

## 6. Use

**When:** you want a resource in the harness you already use.

**Input**

```bash
# A skill and an MCP server from your laptop's node, installed into Claude Code for the local project
printf 'release-notes\nrepo-wiki\n' \
  | dirctl --server-addr "$LAPTOP" install \
      --agents claude-code \
      --project \
      --yes \
  | sed -n '/=== Summary ===/,$p'

# Claude Code uses the MCP server it just got
claude -p "Use repo-wiki to tell me, in three bullets, what agntcy/dir's dirctl import command does" \
  --mcp-config .mcp.json \
  --allowedTools "mcp__agntcy-dir,mcp__repo-wiki"
```

**Output**

```text
=== Summary ===
Record: release-notes:1.0.0
  added     skill …/.lab/.claude/skills/release-notes/SKILL.md  (Claude Code)

Record: repo-wiki:1.0.0
  added     mcp   …/.lab/.mcp.json  (Claude Code)

Tally: 2 added

Per the repo-wiki for `agntcy/dir`:

- **What it does:** `dirctl import` ingests external...
```

**What this shows:** one command installs each record in the harness's own format: a skill folder or an MCP server entry, and makes them available for the agent to use immediately.

---

## 7. Clean up the environment

The following command cleans up the environment set up for this lab:

```bash
source "$DEMO/teardown.sh"
```

---

## References

- [Directory](https://github.com/agntcy/dir)
- [dir-mcp](https://github.com/agntcy/dir-mcp)
- [OASF](https://github.com/agntcy/oasf)
- [Directory Federation](/technical/security/directory/2026/02/25/directory-federation.html)
- [ARD over Agent Directory](/technical/2026/06/17/ai-catalog-over-directory.html)
