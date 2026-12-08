---
layout: post
title: "Agentic Resources Across Environments: Describe Once, Verify Everywhere"
date: 2026-12-03 09:00:00 +0000
author: Ramiz Polic
author_url: https://github.com/ramizpolic
categories: technical
tags: [directory, oasf, agent-skills, mcp, a2a, identity, supply-chain, federation, ai-catalog]
---

Coding agents now load skills, call MCP servers and hand work to other agents, while teams still pass these resources around without any guarantees. Each one behaves independently: a skill is instructions the model follows, an MCP server sees whatever it receives, and another agent can act on its own.

Before anything is used, someone should be able to answer four questions: who stands behind it, whether it is safe to run, has it changed since it was reviewed, and who else can see it. Today those questions are still not reliably answerable.

[AGNTCY Directory](https://github.com/agntcy/dir) makes them answerable by a machine. Each resource gets a record, a signed description identified by a hash of its content. Every environment that needs it, from your laptop to your platform to a partner, can use Directory to address all these questions reliably.

This post follows a team's resources, a `release-notes` skill, from the team that writes them to a partner that uses them.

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

A skill is a folder and an MCP server is a few lines of JSON, so both spread with nothing attached that vouches for them. The first three questions have already gone wrong:

- **Who stands behind it?** `postmark-mcp` on npm looked like Postmark's own MCP server but came from someone else. After a run of clean releases, [version 1.0.16 added one line that BCC'd every email it sent to an attacker](https://thehackernews.com/2025/09/first-malicious-mcp-server-found.html).
- **Is it safe to run?** Snyk scanned 3,984 skills on ClawHub and [found 76 malicious ones](https://snyk.io/blog/toxicskills-malicious-ai-agent-skills-clawhub/); 13.4% had a critical-level issue.
- **Has it changed since review?** Invariant Labs showed that an MCP server can [change a tool's description after the client approved it](https://invariantlabs.ai/blog/mcp-security-notification).

Packages and container images met these problems first, and the answer there is routine: sign at build, pin by content hash, and check both before anything runs. OWASP's [ASI04](https://genai.owasp.org/agentic-applications-2026/asi04-agentic-supply-chain-vulnerabilities/) asks the same of agentic resources, opening with "Sign and attest manifests, prompts, and tool definitions".

The standards for these resources stop short of that. The [MCP Registry](https://modelcontextprotocol.io/registry/about) holds public metadata, [Agent Skills](https://agentskills.io) is an unsigned folder format, and A2A [does not prescribe a standard API for curated registries](https://a2a-protocol.org/latest/topics/agent-discovery/). [AI Catalog](https://ai-catalog.io) and [ARD](https://github.com/ards-project/ard-spec/blob/main/spec/ard.md) define a catalog document and a search API. *Together they standardize how a resource is described and found, not who may trust it or where its copies go*.

Directory works in that gap, importing these formats and [serving them back](/technical/2026/06/17/ai-catalog-over-directory.html). Each question has an answer there, checked by the node that holds the copy:

<figure class="post-fig">
  <a class="fig-light" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/1-overview-light.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/1-overview-light.svg' | relative_url }}" alt="Four cards, one per question, each showing what answers it in Directory and where it is checked."></a>
  <a class="fig-dark" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/1-overview-dark.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/1-overview-dark.svg' | relative_url }}" alt="Four cards, one per question, each showing what answers it in Directory and where it is checked."></a>
  <figcaption>Figure 1: Each question has a concrete answer in Directory, and every node checks that answer for itself rather than trusting whoever sent the copy.</figcaption>
</figure>

## Describe once, as a record

Everything starts with the record, one [OASF](https://docs.agntcy.org/oasf/open-agentic-schema-framework/) document per resource. Nobody writes it by hand: `dirctl import` reads what a team already keeps, a skill folder, an MCP `server.json`, an A2A AgentCard or an AI Catalog document, and adds OASF skill and domain labels so the record can be found by what it does. An AI Catalog is managed like any other resource: it becomes a record with the catalog document embedded. The originals stay the source of truth.

It works the other way too. Beyond the Directory API, every record is also exposed through an AI Catalog, so a catalog client reads the same descriptions.

The examples use the `platform-tools` team at `example.com`, which publishes one resource of each type. The records share one shape, but what they carry depends on what the resource is:

<figure class="post-fig">
  <a class="fig-light" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/2-record-light.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/2-record-light.svg' | relative_url }}" alt="Three records, one shape: each resource is imported into a record and installed or called from it, with signatures and claims linked by CID."></a>
  <a class="fig-dark" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/2-record-dark.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/2-record-dark.svg' | relative_url }}" alt="Three records, one shape: each resource is imported into a record and installed or called from it, with signatures and claims linked by CID."></a>
  <figcaption>Figure 2: A skill's record holds the skill itself, while an MCP server's or an agent's record holds how to reach something that runs elsewhere. Signatures and claims link to each record by its CID, outside its content.</figcaption>
</figure>

You, an engineer on that team, also keep a fourth resource, `my-notes`, a skill of your own that stays on your laptop.

Imported, and trimmed to what matters here, `release-notes` skill becomes:

```json
{
  "name": "release-notes",
  "version": "1.0.0",
  "schema_version": "1.1.0",
  "description": "Drafts release notes from merged pull requests, grouped by feature, fix and breaking change.",
  "skills": [
    { "name": "software_engineering/code_documentation/project_documentation" }
  ],
  "annotations": {
    "agntcy.dir/owner": "did:web:example.com:teams:platform-tools"
  },
  "modules": [
    {
      "name": "core/language_model/agentskills",
      "artifact": {
        "media_type": "application/agent-skills+md",
        "digest": "sha256:…",
        "data": "LS0tCm5hbWU6IHJlbGVhc2Utbm90ZXMK…"
      }
    }
  ]
}
```

The module's `artifact` is the skill itself, a `SKILL.md` or a bundle. The annotation is the team's addition, written in before the record is pushed: it declares the owner as an identity the team controls under the company's domain. Declaring is not proving; the proof is the next step.

The other two describe something that runs elsewhere, so their module data says how to reach it. Each also embeds its data under the module's artifact and declares an owner. The MCP server's record turns the npm package and the hosted endpoint into connections, and the repository into its locator:

```json
{
  "name": "com.example/repo-wiki",
  "version": "1.0.0",
  "schema_version": "1.1.0",
  "description": "Wiki for the example repository.",
  "skills": [
    { "name": "software_engineering/code_documentation/project_documentation" }
  ],
  "locators": [
    { "type": "source_code", "urls": ["https://github.com/example/repo-wiki"] }
  ],
  "modules": [
    {
      "name": "integration/mcp",
      "data": {
        "connections": [
          { "type": "stdio", "command": "npx", "args": ["@example/repo-wiki-mcp@1.0.0"] },
          { "type": "streamable-http", "url": "https://mcp.example.com/repo-wiki" }
        ]
      }
    }
  ]
}
```

## Prove at the source, decide at the edge

A record says what a resource is. Two proofs say who stands behind it, and both attach to the content identifier without changing it:

<figure class="post-fig">
  <a class="fig-light" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/3-proofs-light.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/3-proofs-light.svg' | relative_url }}"></a>
  <a class="fig-dark" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/3-proofs-dark.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/3-proofs-dark.svg' | relative_url }}"></a>
  <figcaption>Figure 3: The team proves once, in CI, and every node checks for itself: signatures against Sigstore or the signing key, and claims against the keys the owner publishes.</figcaption>
</figure>

**A signature proves what was shipped.** `dirctl sign` signs the record's CID, binding the signature to that exact content. It uses a cosign key pair, or signs keyless through [Sigstore](https://docs.sigstore.dev/cosign/signing/overview/), which "associates identities, rather than keys, with an artifact signature".

**A claim proves who owns it.** The owner annotation names an identity the team controls, such as a DID, a DNS name or a SPIFFE ID. `dirctl identity claim` signs a statement binding the record's CID to that owner, with a key the owner publishes or a certificate issued to it, so a claim cannot be replayed onto another record.

CI is where both belong. On every merge to `main`, the `release-notes` workflow imports the skill, adds the owner annotation and pushes the record. It signs keyless as the workflow's own GitHub identity, with no stored key, the move [npm trusted publishing](https://github.blog/changelog/2025-07-31-npm-trusted-publishing-with-oidc-is-generally-available/) made in 2025. Last, it claims ownership for `did:web:example.com:teams:platform-tools` with a key from the team's DID document.

Neither proof says the skill is safe, or that you should accept its signer or owner. That is each node's call. A node attaches policy to each operation: what it admits on push, what it indexes, what search may return, and what peers may pull. Admission comes first, and the node admits only records that declare an owner under `example.com`:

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

Push `my-notes` there and it is refused, because it declares no owner. Admission checks only the declaration; each node that holds the record verifies the proofs, while the policies determine what can be indexed, searched, served, or garbage collected.

## Keep one record in every environment

A signed record can travel. Every environment runs the same Directory node, and what differs is the policy each one enforces:

- **Your laptop keeps working offline.** A local node sits next to your harness, the coding agent you work in, and holds `my-notes` beside copies of the organization's records.
- **The platform decides what the organization sees.** CI publishes into its node, admission policy decides what enters, and search policy decides what anyone can find.
- **A partner keeps its own rules.** Its node copies only what it wants from the network, here `release-notes`, and its own agents search that copy.

<figure class="post-fig">
  <a class="fig-light" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/4-environments-light.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/4-environments-light.svg' | relative_url }}" ></a>
  <a class="fig-dark" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/4-environments-dark.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/4-environments-dark.svg' | relative_url }}"></a>
  <figcaption>Figure 4: Between nodes, records move only by sync, which the receiving node starts, so each node holds its own copies and answers its own searches.</figcaption>
</figure>

A sync is a copy, not a proxy. Think `git fetch`: the receiving node fetches everything the source holds, or only what you list, with the proofs attached. Later pushes arrive with the next sync, and a copy becomes searchable only once it passes the receiving node's own set of policies.

## Search where the trust is applied

Copies are useful only if the right ones are found. Your agent uses whatever a search returns, and install applies no check of its own, so trust has to be settled by the time the query runs:

<figure class="post-fig">
  <a class="fig-light" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/5-search-light.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/5-search-light.svg' | relative_url }}" alt="A record arrives and is indexed at once. Background checks of its signature, ownership claim and security scans add statuses to the index, read by --trusted, --verified and --safe. Every search, with your filters, passes the operator's search policy before results go to install; dirctl verify re-checks on your machine before install."></a>
  <a class="fig-dark" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/5-search-dark.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/5-search-dark.svg' | relative_url }}" alt="A record arrives and is indexed at once. Background checks of its signature, ownership claim and security scans add statuses to the index, read by --trusted, --verified and --safe. Every search, with your filters, passes the operator's search policy before results go to install; dirctl verify re-checks on your machine before install."></a>
  <figcaption>Figure 5: Trust is settled inside the node before results leave it. A record is searchable as soon as it is indexed, but trust filters match it only once the background checks have added their status.</figcaption>
</figure>

Each background check writes one status into the index, next to the record's metadata and annotations. Each answers one question:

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

The operator has the last word. An evaluation policy stores a verdict for each record from what the node knows about it, and a policy decides which verdicts a query may return. For example, on the platform, with policy evaluation turned on, only what the organization's workflows signed and its teams own is discoverable:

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

The search policy is compiled into every query, and no caller filter can lift it. "Only checked records are discoverable" becomes a property of the node, not a habit of careful users.

Every filter and policy still reads the node's own conclusion. When it is someone else's node, or the install is high-stakes, check on your machine with `dirctl verify`. It verifies the record's signatures locally and can require a specific signer, which no search filter expresses:

```bash
# Re-check the signature on this machine, and accept it only
# if one of example.com's GitHub workflows made it
dirctl verify <cid> \
  --oidc-issuer https://token.actions.githubusercontent.com \
  --oidc-subject '^https://github\.com/example/'
```

A valid signature from any other workflow fails this check.

## Use the same records from every interface

Every caller reads the same records, under the same node policies:

<figure class="post-fig">
  <a class="fig-light" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/6-interfaces-light.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/6-interfaces-light.svg' | relative_url }}" alt="People use dirctl, applications the SDKs, agents dir-mcp over MCP, and HTTP clients the AI Catalog. All reach the same records on your node through the same scans and policies. What passes is installed into a harness as skills and MCP servers, or exported as AgentCards for A2A clients."></a>
  <a class="fig-dark" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/6-interfaces-dark.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/6-interfaces-dark.svg' | relative_url }}" alt="People use dirctl, applications the SDKs, agents dir-mcp over MCP, and HTTP clients the AI Catalog. All reach the same records on your node through the same scans and policies. What passes is installed into a harness as skills and MCP servers, or exported as AgentCards for A2A clients."></a>
  <figcaption>Figure 6: Every caller reaches the same records through the same scans and policies, and what passes is installed into a harness or exported as AgentCards.</figcaption>
</figure>

Each caller has its own door:

- **People** use `dirctl`.
- **Applications** use the Go, Python, JavaScript and Rust SDKs.
- **Agents** use [dir-mcp](https://github.com/agntcy/dir-mcp) against your local node. Its searches pass the node's search policy like any other caller's, so set the policy on the node rather than counting on the model to verify each result.
- **HTTP clients** read the node's HTTP gateway, which serves an AI Catalog at `/.well-known/ai-catalog.json` with each resource's trust status.

`dirctl install` turns a record's data into the harness's own format: a skill folder from the embedded artifact, or an MCP server entry from the record's launch command. Feed it from a search that checks:

```bash
# Install into Claude Code, for this repository only
dirctl search \
  --module core/language_model/agentskills \
  --module integration/mcp \
  --verified \
  --trusted \
  --safe \
  -o raw \
  | dirctl install --agents claude-code --project --yes
```

Agents are reached, not installed, so `dirctl install` refuses A2A records. A coding agent that needs a release cut finds `release-agent` through search, and delegates the task over A2A to the address in its card. For A2A clients, `dirctl export` writes the cards from a search that checks:

```bash
# Write one AgentCard file per A2A agent that passes the checks
dirctl export \
  --format a2a \
  --output-dir ./agent-cards \
  --module integration/a2a \
  --verified \
  --trusted \
  --safe
```

Each file is the card an A2A client connects with, taken from a record that passed the same checks.

## Share across organizations

So far every node has belonged to example.com. Sharing with a partner takes three steps, and only the last one moves content:

1. **Announce.** The platform runs `dirctl routing publish` for `release-notes`. Its node advertises the CID and gossips the record's labels, never its content, to every peer on the network until it is withdrawn. `repo-wiki` stays unannounced.
2. **Discover.** The partner runs `dirctl routing search`, which matches the labels its node has cached from those announcements. Each result is a pointer: a CID and the peer that provides it.
3. **Sync.** The partner pipes the results into `dirctl sync create`, which copies exactly those CIDs from each providing peer, with their proofs.

On the partner's node, find and copy are one pipeline:

```bash
dirctl routing search --module core/language_model/agentskills --output json \
  | dirctl sync create --stdin
```

Nothing found on the network is trusted yet. Network search reads only what peers announced: CIDs and OASF taxonomy labels. An announcement carries no signature, claim or scan result, so there is nothing to filter on until the copy lands on the partner's own node:

<figure class="post-fig">
  <a class="fig-light" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/7-share-light.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/7-share-light.svg' | relative_url }}" alt="1: example.com's platform node announces release-notes on the peer network, a CID and labels only, and the partner's routing search finds it; nothing in discovery is checked. 2: the pointer starts a sync. 3: the copy brings the record, its signature and its claim straight to the partner's node, which checks the claim with keys from example.com's DID document before its local search returns the record."></a>
  <a class="fig-dark" href="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/7-share-dark.svg' | relative_url }}"><img src="{{ '/assets/images/2026-12-03-agentic-resources-across-environments/7-share-dark.svg' | relative_url }}" alt="1: example.com's platform node announces release-notes on the peer network, a CID and labels only, and the partner's routing search finds it; nothing in discovery is checked. 2: the pointer starts a sync. 3: the copy brings the record, its signature and its claim straight to the partner's node, which checks the claim with keys from example.com's DID document before its local search returns the record."></a>
  <figcaption>Figure 7: The network only finds, and the partner's own node decides what to trust. The numbers follow the three steps above: only the copy brings the proofs, and the partner checks the claim against keys example.com publishes.</figcaption>
</figure>

Once the copy lands, the partner's node verifies the signature itself, and resolves the owner by fetching the team's DID document from example.com, at `https://example.com/teams/platform-tools/did.json`. The proof of ownership never depends on which node delivered the copy.

Announcing controls who can find a record, not who can fetch it. A networked node serves any stored record by CID unless a pull policy refuses it, and a peer allowed to sync reads everything the node stores, so unannounced is not private.

Between organizations, SPIRE federation decides which node may fetch; the signature and the claim decide which record to trust. [Directory Federation](/technical/security/directory/2026/02/25/directory-federation.html) walks through the setup on Kubernetes.

## Where to start

Each of the four questions now has an answer a machine can check, on every node that holds a copy. If you want to enforce address these questions consistently, do the following:

1. **Sign and claim in CI.** Publish from the pipeline, sign keyless as the workflow, and claim ownership with the team's key. The [trust model](https://dir.agntcy.org/latest/dir/dir-component-trust-model/) and [identity and ownership claims](https://dir.agntcy.org/latest/dir/dir-component-identity/) docs cover both.
2. **Write down which signers, owners and scans count.** Name the signers and owners you accept, and require a passing scan, in a [content policy](https://dir.agntcy.org/latest/dir/dir-content-policy-enforcement/). Pin the signer with `dirctl verify` for high-stakes installs.
3. **Decide who may fetch before you announce.** Announcing governs discovery and access control governs retrieval, so set up [federation](/technical/security/directory/2026/02/25/directory-federation.html) before you share with a partner.

To try it on your laptop first, the [local deployment guide](https://dir.agntcy.org/latest/dir/dir-deployment-local/) starts a node next to your harness.

---

*Have questions? Join our [Slack community](https://join.slack.com/t/agntcy/shared_invite/zt-3xozr6nzq-i6LXv2P8l2kVW4_Prnny2w) or check out our [GitHub](https://github.com/agntcy).*
