---
layout: post
title: "Agentic Resources Across Environments: Describe Once, Verify Everywhere"
date: 2026-12-03 09:00:00 +0000
author: Ramiz Polic
author_url: https://github.com/ramizpolic
categories: technical
tags: [directory, oasf, agent-skills, mcp, a2a, identity, supply-chain, federation, ai-catalog]
---

Agents now load skills, call MCP servers and hand work to other agents, while teams still pass these resources around without any guarantees. Each one behaves differently: a skill is instructions the model follows, an MCP server sees whatever it receives, and another agent can act on its own.

Before anything is used, it may be useful to address some important questions: who stands behind it, whether it is still safe to run, has it changed since the last review, and who else can see it. Today, these questions are yet to be answered reliably.

[AGNTCY Directory](https://github.com/agntcy/dir) answers these questions by design. Each resource gets a record, a signed description identified by a hash of its content. Every environment that needs it, from your laptop to your platform to a partner peer across the network, can use Directory to address all these questions reliably.

This post follows a team's resources, an `upgrade-runbook` skill for managing service upgrades, from the team that writes them, the agents that run them, to a partner that uses them.

<style>
  .post-fig { margin: 1.75em 0; }
  .post-fig img { display: block; width: 100%; height: auto; border-radius: 18px; }
  .post-fig .fig-dark { display: none; }
  [data-theme="dark"] .post-fig .fig-light { display: none; }
  [data-theme="dark"] .post-fig .fig-dark { display: block; }
  .post-fig figcaption { font-size: 0.95em; margin-top: 0.7em; opacity: 0.8; }
  .post-content td code { white-space: nowrap; }
</style>

## Treat agentic resources as a supply chain

A skill is a folder and an MCP server is a few lines of JSON, so both spread with nothing attached that vouches for them. In the wild, these questions have already gone wrong:

- **Who stands behind it?** `postmark-mcp` on npm looked like Postmark's own MCP server but came from someone else. After a run of clean releases, [version 1.0.16 added one line that BCC'd every email it sent to an attacker](https://thehackernews.com/2025/09/first-malicious-mcp-server-found.html).
- **Is it still safe to run?** Snyk scanned 3,984 skills on ClawHub and [found 76 malicious ones](https://snyk.io/blog/toxicskills-malicious-ai-agent-skills-clawhub/); 13.4% had a critical-level issue.
- **Has it changed since review?** Invariant Labs showed that an MCP server can [change a tool's description after the client approved it](https://invariantlabs.ai/blog/mcp-security-notification).

Packages and container images met these problems already, and addressed them with a standard approach: sign at build, pin by content hash, and check both before anything runs. OWASP's [ASI04](https://genai.owasp.org/agentic-applications-2026/asi04-agentic-supply-chain-vulnerabilities/) asks the same of agentic resources, opening with "Sign and attest manifests, prompts, and tool definitions".

The standards for these resources stop short of that. The [MCP Registry](https://modelcontextprotocol.io/registry/about) holds public metadata, [Agent Skills](https://agentskills.io) is an unsigned folder format, and A2A [does not prescribe a standard API for curated registries](https://a2a-protocol.org/latest/topics/agent-discovery/). [AI Catalog](https://ai-catalog.io) and [ARD](https://github.com/ards-project/ard-spec/blob/main/spec/ard.md) define a catalog document and a search API. *Together they standardize how a resource is described and found, not who may trust it or where its copies go*.

Directory works in that gap, importing these formats and [serving them back](/technical/2026/06/17/ai-catalog-over-directory.html). Its design rests on one rule: describe once, verify everywhere. Trust is never transitive. Each question has an answer, checked by the node that holds the copy:

<figure class="post-fig">
  <a class="fig-light" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/1-overview-light.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/1-overview-light.svg' | relative_url }}" alt="Four cards, one per question, each showing what answers it in Directory and where it is checked."></a>
  <a class="fig-dark" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/1-overview-dark.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/1-overview-dark.svg' | relative_url }}" alt="Four cards, one per question, each showing what answers it in Directory and where it is checked."></a>
  <figcaption>Figure 1: Each question has a concrete answer in Directory, and every node checks that answer for itself rather than trusting whoever sent the copy.</figcaption>
</figure>

## Describe once, as a record

Has it changed since it was reviewed? Nothing can be compared, signed, pinned or found without a fixed identity. Everything starts with the record, one [OASF](https://docs.agntcy.org/oasf/open-agentic-schema-framework/) document per resource. Nobody writes it by hand: `dirctl import` reads what a team already keeps, a skill folder, an MCP `server.json`, an A2A AgentCard or an AI Catalog document, and adds OASF skill and domain labels so the record can be found by what it does.

An AI Catalog is managed like any other resource: it becomes a record with the catalog document embedded. The originals stay the source of truth. It works the other way too. Beyond the Directory API, every record is also exposed through an AI Catalog, so a catalog client reads the same descriptions.

The examples use the `support-engineering` team at `example.com`, which helps customers run the company's self-hosted product and publishes one resource of each type. You, an engineer on that team, also keep a fourth resource, `my-skill`, a skill of your own that stays on your laptop. The records share one shape, but what they carry depends on what the resource is:

<figure class="post-fig">
  <a class="fig-light" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/2-record-light.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/2-record-light.svg' | relative_url }}" alt="Three records, one shape: each resource is imported into a record and installed or called from it, with signatures and claims linked by CID."></a>
  <a class="fig-dark" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/2-record-dark.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/2-record-dark.svg' | relative_url }}" alt="Three records, one shape: each resource is imported into a record and installed or called from it, with signatures and claims linked by CID."></a>
  <figcaption>Figure 2: A skill's record holds the skill itself, while an MCP server's or an agent's record holds how to reach something that runs elsewhere. Signatures and claims link to each record by its CID, outside its content.</figcaption>
</figure>

Imported, and trimmed to what matters here, the `upgrade-runbook` skill becomes:

```json
{
  "name": "upgrade-runbook",
  "version": "1.0.0",
  "schema_version": "1.1.0",
  "description": "Upgrades a self-hosted deployment to the next release, with pre-flight checks, a backup and a rollback path.",
  "skills": [
    { "name": "devops_cloud_infra/deployment_release/deployment_orchestration" }
  ],
  "annotations": {
    "agntcy.dir/owner": "did:web:example.com:teams:support-engineering"
  },
  "modules": [
    {
      "name": "core/language_model/agentskills",
      "artifact": {
        "media_type": "application/agent-skills+md",
        "digest": "sha256:…",
        "url": "https://example.com/skills/upgrade-runbook/SKILL.md"
      }
    }
  ]
}
```

The module's `artifact` is the skill itself, a `SKILL.md` or a bundle. `case-history`, the MCP server, and `support-agent`, the A2A agent, get records of the same shape, but theirs carry how to run or reach something that runs elsewhere: a launch command, an endpoint or an AgentCard.

The CID of the record is a hash of its canonical JSON, the same on every node. Change one byte and the record gets a new CID, with no signatures or claims attached. For a skill, the CID pins what the model reads. For what runs, it pins how to reach it, not what it serves.

A hash cannot say who stands behind the bytes either. The owner only declares it, as an identity the team controls under the company's domain. Declaring is not proving; the proof is the next step.

## Prove at the source, decide at the edge

A record says what a resource is. Two proofs say who stands behind it, and both attach to the content identifier without changing it:

<figure class="post-fig">
  <a class="fig-light" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/3-proofs-light.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/3-proofs-light.svg' | relative_url }}" alt="At the source, CI pushes the record with its signatures and claims. At the edge, every node admits it under its admission policy, verifies the signatures and claims itself, and decides what is indexed, searched and pulled."></a>
  <a class="fig-dark" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/3-proofs-dark.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/3-proofs-dark.svg' | relative_url }}" alt="At the source, CI pushes the record with its signatures and claims. At the edge, every node admits it under its admission policy, verifies the signatures and claims itself, and decides what is indexed, searched and pulled."></a>
  <figcaption>Figure 3: The publisher proves once, at the source. Every node decides at the edge: it admits, verifies and filters for itself.</figcaption>
</figure>

Bound to the hash, neither can be replayed onto another record, and the two answer different questions:

| | Signatures | Claims |
| --- | --- | --- |
| Answer | Who vouches for the resource | Who controls the resource |
| Made with | `dirctl sign`, keyless or with a key pair | `dirctl identity claim`, as a DID, DNS name or SPIFFE ID |
| Verified against | [Sigstore](https://docs.sigstore.dev/cosign/signing/overview/), or the signing key | The keys that identity publishes |

There are two because whoever builds an artifact is rarely who answers for it. A lookalike such as `postmark-mcp` can carry a valid signature from its publisher, but not a claim under Postmark's domain, whose keys only Postmark publishes.

CI is where both belong: on every merge to `main`, the pipeline pushes the record, signs it keyless as the workflow with [no stored secret](https://dir.agntcy.org/latest/dir/dir-component-oidc-authentication/), and claims it as the team.

Neither proof says the skill is safe, or that you should accept its signer or owner. That is each node's call. A node attaches policy to each operation: what it admits on push, what it indexes, what search may return, and what peers may pull. Written once per node, it applies to all of them, which makes policy the main lever of the node's control plane, the part operators set. Admission comes first, and the node admits only records that declare an owner under `example.com`:

```yaml
policy:
  operations:
    # Every pushed record must declare an owner under example.com
    - provider: cel
      name: require-org-owner
      op: ["push"]
      expressions:
        - 'has(record.annotations) && "agntcy.dir/owner" in record.annotations'
        - 'record.annotations["agntcy.dir/owner"].startsWith("did:web:example.com:")'
```

Push `my-notes` there and it is refused, because it declares no owner. Admission checks only the declaration; each node that holds the record verifies the proofs, while the policies determine what can be indexed, searched, served, or garbage collected. Rules are written in [CEL or OPA](https://dir.agntcy.org/latest/dir/dir-content-policy-enforcement/). Proof is made once and judged wherever a copy lands, so where copies go is the next question.

## Keep one record in every environment

Who else can see a resource starts inside your own organization. A signed record can travel. Every environment runs the same Directory node, and what differs is the policy each one enforces:

- **Your laptop keeps working offline.** A local node sits next to your harness, the coding agent you work in, and holds `my-notes` beside copies of the organization's records.
- **The platform decides what the organization sees.** CI publishes into its node, admission policy decides what enters, and search policy decides what anyone can find.
- **A partner keeps its own rules.** Its node copies only what it wants from the network, here `upgrade-runbook`, and its own agents use that copy to make decisions independently.

<figure class="post-fig">
  <a class="fig-light" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/4-environments-light.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/4-environments-light.svg' | relative_url }}" alt="Your laptop, the example.com platform and a partner each run a Directory node; the laptop and the partner sync copies from the platform, and each node answers its own searches."></a>
  <a class="fig-dark" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/4-environments-dark.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/4-environments-dark.svg' | relative_url }}" alt="Your laptop, the example.com platform and a partner each run a Directory node; the laptop and the partner sync copies from the platform, and each node answers its own searches."></a>
  <figcaption>Figure 4: Between nodes, records move only by sync, which the receiving node starts, so each node holds its own copies and answers its own searches.</figcaption>
</figure>

A sync is a copy, not a proxy. The receiving node fetches everything the source holds, or only what you list, with the proofs attached. Later pushes arrive with the next sync, and a copy becomes searchable only once it passes the receiving node's own set of policies. A proxy would be simpler and would break the rule: every answer would be the source's, relayed, and your laptop would go dark with the network. A copy costs freshness instead.

Holding a copy is not trusting it.

## Search where the trust is applied

Search is where a node answers whether a resource is still safe to run. Your agent uses whatever a search returns, and install applies no check of its own, so trust has to be settled by the time the query runs:

<figure class="post-fig">
  <a class="fig-light" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/5-search-light.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/5-search-light.svg' | relative_url }}" alt="A record arrives and is indexed at once. Background checks of its signature, ownership claim and security scans add statuses to the index, read by --trusted, --verified and --safe. Every search, with your filters, passes the operator's search policy before results go to install; dirctl verify re-checks on your machine before install."></a>
  <a class="fig-dark" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/5-search-dark.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/5-search-dark.svg' | relative_url }}" alt="A record arrives and is indexed at once. Background checks of its signature, ownership claim and security scans add statuses to the index, read by --trusted, --verified and --safe. Every search, with your filters, passes the operator's search policy before results go to install; dirctl verify re-checks on your machine before install."></a>
  <figcaption>Figure 5: Trust is settled inside the node before results leave it. A record is searchable as soon as it is indexed, but trust filters match it only once the background checks have added their status.</figcaption>
</figure>

A record that was safe when published does not stay that way: dependencies turn vulnerable, endpoints change what they serve, and scanners learn new patterns. So every node keeps scanning: a skill's files, an MCP server's source and live endpoints, an agent's card. Results expire and records are scanned again periodically, so no status in the index is final.

Each background check writes one status into the index, and each answers one question:

| Question | The node checks | Filter | It does not tell you |
| --- | --- | --- | --- |
| Who signed it? | A signature over the CID verifies | `--trusted` | Whose signature it is |
| Who owns it? | The ownership claim verifies against the owner's published keys | `--verified` | Whether that owner is one you accept |
| Is it safe? | The scanners found no issues | `--safe` | What you can trust about its safety |

A query states what this user needs:

```bash
# Agent Skills with a verified owner, a valid signature,
# and scans that found nothing unsafe
dirctl search \
  --module core/language_model/agentskills \
  --verified \
  --trusted \
  --safe
```

The operator has the last word. An evaluation policy stores a verdict for each record from what the node knows about it, and a policy decides which verdicts a query may return. The search policy is compiled into every query, and no caller filter can lift it. "Only checked records are discoverable" becomes a property of the node, not a habit of careful users.

For example, on the platform, with policy evaluation turned on, only what the organization's workflows signed and its teams own is discoverable:

```yaml
policy:
  evaluations:
    # One verdict per record: signed by example.com's CI, owned by an example.com team
    - provider: cel
      name: vouched-by-example
      expressions:
        - 'meta.signature.status == SignatureStatus.SIGNATURE_STATUS_VERIFIED'
        - 'meta.signature.signer_issuer == "https://token.actions.githubusercontent.com"'
        - 'meta.signature.signer_identity.startsWith("https://github.com/example/")'
        - 'meta.identity.owner.status == ClaimStatus.CLAIM_STATUS_VERIFIED'
        - 'meta.identity.owner.subject.startsWith("did:web:example.com:")'

  operations:
    # Searches return only records with that verdict
    - provider: cel
      name: search-vouched-only
      op: ["search"]
      mode: enforce
      expressions:
        - 'verdicts["cel:vouched-by-example"].compliant_and_current'
```

Every filter and policy still reads the node's own conclusion. When it is someone else's node, or the install is high-stakes, `dirctl verify` re-checks the signatures on your machine and can pin a specific signer:

```bash
# Re-check the signature on this machine, and accept it only
# if one of example.com's GitHub workflows made it
dirctl verify <cid> \
  --oidc-issuer https://token.actions.githubusercontent.com \
  --oidc-subject '^https://github\.com/example/'
```

## Use the same records from every interface

A safety answer one interface skips is no answer. Every caller reads the same records, under the same node policies. Each caller has its own door:

- **People** use [dirctl](https://dir.agntcy.org/latest/dir/dir-cli-reference/) in the terminal.
- **Applications** use [Go, Python, JavaScript or Rust SDKs](https://dir.agntcy.org/latest/dir/dir-sdk/).
- **Agents** use [dir-mcp](https://github.com/agntcy/dir-mcp) against the node.
- **HTTP clients** read the AI Catalog the gateway serves.

<figure class="post-fig">
  <a class="fig-light" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/6-interfaces-light.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/6-interfaces-light.svg' | relative_url }}" alt="People use dirctl, applications the SDKs, agents DIR over MCP, and HTTP clients the AI Catalog. All reach the same records on your node, with the same scans, rules, and policies underneath. With what passes, callers can search by skill, domain or trust, pull a record by its CID, install skills and MCP servers into a harness, or export artifacts like A2A cards and models."></a>
  <a class="fig-dark" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/6-interfaces-dark.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/6-interfaces-dark.svg' | relative_url }}" alt="People use dirctl, applications the SDKs, agents DIR over MCP, and HTTP clients the AI Catalog. All reach the same records on your node, with the same scans, rules, and policies underneath. With what passes, callers can search by skill, domain or trust, pull a record by its CID, install skills and MCP servers into a harness, or export artifacts like A2A cards and models."></a>
  <figcaption>Figure 6: Every caller reaches the same records, under the same scans, rules, and policies, and can search, pull, install or export only what passes them.</figcaption>
</figure>

Those doors are the node's API layer. The control plane is what operators set: how the node is exposed, who may sign and own, the policy on each operation, and what may be fetched. The data plane holds records, proofs and the index, and the network layer announces and syncs records between nodes. Each layer serves both halves, and operators see all: events, metrics, rules, policies, and an audit trail.

`dirctl install` turns a record's data into the harness's own format: a skill folder from the embedded artifact, or an MCP server entry from the record's launch command. Feed it from a search that checks:

```bash
# Install into Claude Code project all agent skills
# that are verified, trusted and safe
dirctl search \
  --module core/language_model/agentskills \
  --verified \
  --trusted \
  --safe \
  -o raw \
  | dirctl install --agents claude-code --project --yes
```

Agents are reached, not installed, so `dirctl install` refuses A2A records. A coding agent whose upgrade fails finds `support-agent` through search, and hands the failure over A2A to the address in its card. For A2A clients, `dirctl export --format a2a` writes the cards from the same checked search, one file per agent.

## Share across organizations

Agents rarely stay inside one company. A partner that runs the product wants `upgrade-runbook` today and may call `support-agent` tomorrow, and neither side should have to trust the other's node or expose everything it holds. So across organizations, who else can see a record splits in two: who can find it, and who can fetch it. Sharing with a partner takes three steps, and only the last one moves content:

1. **Announce.** The platform runs `dirctl routing publish` for `upgrade-runbook`. The node gossips the CID and taxonomy labels, never its content, to every peer on the network until it is withdrawn. The `case-history` MCP server, which holds customers' cases, stays unannounced.
2. **Discover.** The partner runs `dirctl routing search`, which matches the labels its node has cached from those announcements. Each result is a pointer that answers by CID, labels and peers that provides it.
3. **Sync.** The partner copies exactly those CIDs from each providing peer, with their proofs.

On the partner’s node, find and copy are one pipeline:

```
dirctl routing search --module core/language_model/agentskills --output json \
  | dirctl sync create --stdin
```

Nothing found on the network is trusted yet. Network search reads only what peers announced. Beyond OASF taxonomies, an announcement carries no signature, claim or scan result, so there is very little to filter on until the copy lands on the partner's own node:

<figure class="post-fig">
  <a class="fig-light" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/7-share-light.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/7-share-light.svg' | relative_url }}" alt="1: example.com's platform node announces upgrade-runbook on the peer network, a public network or chosen peers, as a CID and labels only, and the partner's routing search finds it. 2: the routing search returns a pointer. 3: the copy brings the record, its signature and its claim straight to the partner's node. The partner's node checks the claim with keys from example.com's DID document, and applies its own rules and policies."></a>
  <a class="fig-dark" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/7-share-dark.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/7-share-dark.svg' | relative_url }}" alt="1: example.com's platform node announces upgrade-runbook on the peer network, a public network or chosen peers, as a CID and labels only, and the partner's routing search finds it. 2: the routing search returns a pointer. 3: the copy brings the record, its signature and its claim straight to the partner's node. The partner's node checks the claim with keys from example.com's DID document, and applies its own rules and policies."></a>
  <figcaption>Figure 7: The network only finds; the partner's own node decides what to trust. The numbers follow the three steps above.</figcaption>
</figure>

Once the copy lands, the partner's node verifies the signature itself, and resolves the owner by fetching the team's DID document. The proof of ownership never depends on which node delivered the copy.

Announcing decides who can find a record, not who can fetch it. Leaving `case-history` unannounced keeps it out of network search, not out of reach. Three layers on the node that holds a record protect it, while the receiving node decides what to trust:

- **Federation: which peers can connect.** Federation lets nodes in different organizations authenticate each other. A node outside it fetches nothing.
- **Access: what peers may call.** Every node manages its own set of rules in terms of what can be accessed and by whom.
- **Policies: which records are served.** The policies decide which records can be discovered, so a partner allowed to pull still gets only what passes.
- **Verification: what the partner trusts.** Its node checks the signature and the claim itself, and its own policies decide what can be kept and served.

Each node chooses its own set of configuration, policies, and federation scopes, from offline deployments, fixed set of partners, to the private or public network.

## Where to start

Each of the four questions now has an answer a machine can check: verified signatures and claims, security policies no caller lifts, and discovery with access control. If you want to address these questions consistently, do the following:

1. **Sign and claim in CI.** Publish from the pipeline, sign keyless as the workflow, and claim ownership with the team's key. The [trust model](https://dir.agntcy.org/latest/dir/dir-component-trust-model/) and [ownership claims](https://dir.agntcy.org/latest/dir/dir-component-identity/) cover both.
2. **Define explicit set of policies.** Name the signers and owners you accept, and require a passing scan, in a [content policy](https://dir.agntcy.org/latest/dir/dir-content-policy-enforcement/). Pin the signer with `dirctl verify` for high-stakes installs.
3. **Decide who may discover and access.** Announcing governs discovery and access control governs retrieval, so set up [federation](/technical/security/directory/2026/02/25/directory-federation.html) and [access policies](https://dir.agntcy.org/latest/dir/dir-component-oidc-authentication) according to your requirements.

To try out, the [local deployment guide](https://dir.agntcy.org/latest/dir/dir-deployment-local/) starts a node next to your harness. The [Kubernetes guide](https://dir.agntcy.org/latest/dir/dir-deployment-kubernetes/) covers the platform node.
