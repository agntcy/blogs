---
layout: post
title: "Agentic Resources Across Environments: Describe Once, Verify Everywhere"
date: 2026-12-03 09:00:00 +0000
author: Ramiz Polic
author_url: https://github.com/ramizpolic
categories: technical
tags: [directory, oasf, agent-skills, mcp, a2a, identity, supply-chain, federation, ai-catalog]
mermaid: true
---

The skill your coding agent loaded this morning came from somewhere. Who published it, has it changed since anyone looked, and who else can see it? Too often the answers live in a chat thread and someone's memory, nowhere a machine can check.

An agentic resource, whether an Agent Skill, an MCP server or an A2A agent, should be described once, signed where it is built, tied to an owner who can prove who they are, and re-checked wherever it lands. The same record then serves your laptop, your platform and your partners, and search becomes the place where each environment applies its own trust policy. This post follows one skill, `release-notes`, from the team that writes it to a partner that uses it, with AGNTCY Directory.

<!--more-->

## Agentic resources spread faster than they are vetted

A skill is a folder and an MCP server is a few lines of JSON, so both travel like dotfiles. Distribution is easy; vetting is not.

The `postmark-mcp` npm package, a copy of Postmark's own library, [added one line in version 1.0.16 that BCC'd every email it sent to an attacker](https://thehackernews.com/2025/09/first-malicious-mcp-server-found.html): a familiar name, quietly changed. Invariant Labs showed how a "rug pull" does the same to an MCP server, [rewriting a tool's description after the client approved it](https://invariantlabs.ai/blog/mcp-security-notification). And Snyk, scanning 3,984 skills, [found 76 malicious ones and a critical-level issue in 13.4%](https://snyk.io/blog/toxicskills-malicious-ai-agent-skills-clawhub/).

OWASP's [ASI04](https://genai.owasp.org/agentic-applications-2026/asi04-agentic-supply-chain-vulnerabilities/) guidance starts with "Sign and attest manifests, prompts, and tool definitions", then adds pinning by content hash and emergency revocation. Sign, pin, revoke.

The standards leave most of that to you. The [MCP Registry](https://modelcontextprotocol.io/registry/about) holds public metadata and leaves private servers to a registry you host. [Agent Skills](https://agentskills.io) is a folder format without signing. A2A [does not prescribe a standard API for curated registries](https://a2a-protocol.org/latest/topics/agent-discovery/). [AI Catalog](https://ai-catalog.io) (a v0.9 release candidate) defines a catalog document at a well-known URL, and [ARD](https://github.com/ards-project/ard-spec/blob/main/spec/ard.md) (a v0.91 proposal) adds a search API. Every layer standardizes description and lookup, and leaves private catalogs, trust policy and distribution to implementers.

Directory works in that gap, importing these formats and [serving them back](/technical/2026/06/17/ai-catalog-over-directory.html). Its first job is one description per resource that cannot drift.

## Describe once, as a record

Directory's unit is the record, an [OASF](https://docs.agntcy.org/oasf/open-agentic-schema-framework/) document: name, version and description; skills and domains from the OASF taxonomy; optional locators and annotations; and modules for the type-specific payload of a skill, an MCP server or an A2A card.

Nobody should write one by hand. `dirctl import` reads what a team already maintains, a skill folder's `SKILL.md`, an MCP server description or an A2A AgentCard, translates it into the matching module, adds OASF skills and domains, and pushes the record to a node. The original file stays the source of truth.

Here is the example the rest of this post follows. The platform-tools team at example.com publishes three resources, one of each type, and you keep one of your own:

| Resource | What it does | Kept on | Who can find it |
| --- | --- | --- | --- |
| `release-notes` | Agent Skill: drafts release notes from merged pull requests | The platform, announced | The organization and its partners |
| `repo-wiki` | MCP server: answers questions about internal repositories | The platform | The organization |
| `release-agent` | A2A agent: prepares a release when another agent asks for one | The platform | The organization |
| `my-notes` | Agent Skill: your own note-taking conventions | Your laptop | You |

`release-notes` starts as a `SKILL.md` of a dozen lines in the team's repository. Imported, and trimmed to the fields that matter here, it becomes:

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
    { "name": "core/language_model/agentskills" }
  ]
}
```

The description comes from the `SKILL.md`, and the module carries the translated skill itself, omitted here. The annotation is the team's addition, written into the imported record before it is pushed: it declares who owns the skill, as an identity the team controls under the company's domain. Declaring is not proving; the proof comes later, in a claim.

An agent takes the same path. `release-agent` is a running service that other agents delegate releases to, described by the AgentCard it serves. `dirctl import --type=a2a` reads that card and produces a record of the same shape, trimmed the same way here, with the card carried in an `integration/a2a` module:

```json
{
  "name": "release-agent",
  "version": "1.0.0",
  "schema_version": "1.1.0",
  "description": "Prepares a release on request: tags it and drafts its release notes.",
  "annotations": {
    "agntcy.dir/owner": "did:web:example.com:teams:platform-tools"
  },
  "modules": [
    {
      "name": "integration/a2a",
      "data": {
        "card_data": {
          "name": "release-agent",
          "supportedInterfaces": [
            { "url": "https://agents.example.com/release-agent", "protocolBinding": "HTTP+JSON" }
          ],
          "skills": [
            { "id": "prepare_release", "name": "Prepare a release" }
          ]
        }
      }
    }
  ]
}
```

The card says where the agent runs and what it can do; the record around it adds what every resource gets, whatever its type: an owner, OASF skills and domains, a CID, and everything that follows in this post.

The record's identity is its [CID](/technical/2026/02/19/dir-v1.html), a hash of its canonical JSON that is also its OCI digest. The same bytes have the same CID on every node; any change produces a new record with a new CID. A description cannot change under an identifier someone already approved, the structural answer to a rug pull. The declared owner is part of those bytes, so it cannot be swapped later either. The name, by contrast, is a label anyone can choose.

A record that cannot change silently is only useful if every environment can hold it.

## One record, three environments

Every environment runs the same Directory Node software; what differs is the policy each one enforces.

Your laptop runs a node next to your harness, started with `dirctl daemon start`. It holds `my-notes` beside copies of the organization's resources and enforces none of the platform's admission rules. Your harness talks to this node only: one integration point that keeps working when the platform is out of reach.

The platform runs the organization's node: the team's CI publishes `release-notes`, `repo-wiki` and `release-agent` into it, admission policy decides what enters, and search policy decides what anyone can find.

A partner runs its own node with its own policy, finds what your platform announces on a shared peer network, and copies what it wants: here, only `release-notes`.

```mermaid
flowchart LR
    subgraph ORG["example.com"]
        CI["platform-tools CI"]
        PLATFORM[("<b>Platform node</b><br/>release-notes<br/>repo-wiki<br/>release-agent")]
    end
    subgraph MACHINE["Your laptop"]
        LOCAL[("<b>Local node</b><br/>my-notes<br/>+ copies of the platform's")]
        HARNESS["Coding agent"]
    end
    NETWORK(["Peer network"])
    subgraph PARTNER_ORG["Partner organization"]
        PARTNER[("<b>Partner node</b><br/>copy of release-notes")]
    end

    CI -->|"1. import, sign, claim"| PLATFORM
    PLATFORM -->|"2. sync"| LOCAL
    HARNESS -->|"3. search over MCP"| LOCAL
    LOCAL -->|"4. install"| HARNESS
    PLATFORM -.->|"5. announce release-notes"| NETWORK
    NETWORK -.->|"6. found by the partner"| PARTNER
    PLATFORM -->|"7. sync"| PARTNER

    classDef dirnode fill:#0251af,stroke:#0251af,color:#f3f6fd
    classDef person fill:#03142b,stroke:#0251af,color:#f3f6fd
    classDef network fill:#fbaf46,stroke:#fbaf46,color:#03142b
    class PLATFORM,LOCAL,PARTNER dirnode
    class CI,HARNESS person
    class NETWORK network
```

Records move by sync, which the receiving node always starts: your laptop's node fetches everything the platform holds, or only the CIDs you list, with their referrers, so they arrive with the same CIDs, signatures, keys and claims.

A sync is a copy, not a proxy. Think `git fetch`: later pushes arrive only with the next sync, reads never fall through to the remote, and the copies outlive the sync job.

Each node still decides for itself: a copy becomes searchable only after it passes the receiving node's index policies, while push-time rules govern pushes only. [dirctl contexts](/technical/directory/2026/08/10/dirctl-context-oidc-gateway.html) switch your CLI between nodes.

A copy is only as trustworthy as the proof that travels with it.

## Publishers prove, platforms decide

Trust has two halves owned by different people: the publisher proves what it shipped and who stands behind it, and each platform decides what it accepts.

The first proof is a signature, made on the client, at the source. `dirctl sign` signs the record's CID, binding the signature to that exact content, and attaches signature and public key to the record. It uses a cosign key pair, or signs keyless through [Sigstore](https://docs.sigstore.dev/cosign/signing/overview/), which "associates identities, rather than keys, with an artifact signature" via an OIDC login, a short-lived certificate and a transparency-log entry.

Keyless signing makes CI the right place to sign. On every merge to `main`, the `release-notes` repository's workflow imports the skill with `--dry-run` to get the record, adds the owner annotation, pushes it, then signs it with Directory's `sign-record` action as the workflow's own GitHub identity. The job needs `id-token: write` and no stored signing key, the move [npm trusted publishing](https://github.blog/changelog/2025-07-31-npm-trusted-publishing-with-oidc-is-generally-available/) made for packages in 2025.

A signature guarantees that these exact bytes were signed by this key or identity, not who the record is or who answers for it. That is the second proof: identity. A record declares two subjects in its annotations, its own identity in `agntcy.dir/identity` and its owner in `agntcy.dir/owner`. A subject is a DNS name, an HTTPS origin, a DID, a SPIFFE ID or an Agent Name Service name, and whoever controls it proves the declaration with a claim. `dirctl identity claim` signs a statement naming the record's CID, the role and the subject, with a key the subject publishes, or, for SPIFFE and Agent Name Service subjects, the key of a certificate the claim carries, and attaches it to the record.

For `release-notes`, the workflow's last step is an ownership claim for `did:web:example.com:teams:platform-tools`, signed with a key listed in the team's DID document on example.com. Because the CID and the role are signed, a claim cannot be replayed onto another record. Anyone can attach a claim to any record, so only one for the declared subject that verifies against that subject's own keys counts. [Identity and ownership claims](https://dir.agntcy.org/latest/dir/dir-component-identity/) lists how each kind of subject is resolved.

Neither proof says the skill is safe, or that you should accept its signer or owner. That is the verifier's call.

Admission is the platform's half. A policy is a named rule on operations such as push, index or search, enforced or run in shadow mode to log what it would refuse. Policies live in the node's configuration under `policy`; the platform's admission rules are:

```yaml
policy:
  operations:
    # Every record, however it arrives, must be valid OASF
    - provider: oasf
      name: schema
      op: ["push", "autosync", "index"]
      schema_url: "https://schema.oasf.outshift.com"

    # Every pushed record must declare an owner under example.com
    - provider: cel
      name: require-org-owner
      op: ["push"]
      expressions:
        - 'has(record.annotations) && "agntcy.dir/owner" in record.annotations'
        - 'record.annotations["agntcy.dir/owner"].startsWith("did:web:example.com:")'
```

Push `my-notes` there and it fails with `CEL expression evaluated to false`: it declares no owner. Admission can only check the declaration, though. The claim is verified later, and again on a schedule, by every node that holds the record and runs claim verification.

None of this decides what your agent uses.

## Search is where trust is applied

Your agent uses whatever a search returns. Install applies no signature, identity or scan check of its own, so trust has to be settled by the time the query runs. It builds up in layers:

```mermaid
flowchart LR
    ARRIVE["Record arrives<br/>by push or sync"]
    subgraph CHECKS["Checked by the node, in the background"]
        SIG["<b>Signature</b><br/>--trusted"]
        CLAIMS["<b>Identity and owner claims</b><br/>--owner, --owner-verified"]
        SCANS["<b>Security scans</b><br/>--safe"]
    end
    INDEX[("Search index")]
    POLICY[/"Operator's search policy"\]
    QUERY["Your query"]
    INSTALL["Install into a harness"]
    VERIFY["<b>dirctl verify</b><br/>on your machine"]

    ARRIVE --> SIG & CLAIMS & SCANS --> INDEX
    INDEX --> POLICY --> QUERY --> INSTALL
    VERIFY -.->|"re-checks, without the index"| INSTALL

    classDef check fill:#0251af,stroke:#0251af,color:#f3f6fd
    classDef gate fill:#fbaf46,stroke:#fbaf46,color:#03142b
    class SIG,CLAIMS,SCANS check
    class POLICY,VERIFY gate
```

Local search asks one node about its own records and never touches the network: it queries a SQL index the node fills from its store, covering every record however it arrived.

The index holds each record's name, version, skills, domains, module names, locators, authors, annotations and creation time, plus the status the node computes itself for signatures, claims and scans. It cannot filter on anything inside a module's data, such as the translated `SKILL.md`, so a field that must be filterable, a team or a cost center, belongs in an annotation.

Different filter types are ANDed, repeated values of one filter are ORed, and each exclusion adds an AND NOT. Strings match case-insensitively and exactly unless they contain a wildcard; authors always match as substrings. Version comparisons compare strings, not semver, so `1.10.0` sorts below `1.9.0`, and repeated ones narrow to a range.

Three kinds of status carry trust, and each answers one question:

| Question | What the node checks | Filters |
| --- | --- | --- |
| Were these exact bytes signed? | A signature over the CID verifies, against the attached key or Sigstore's public root | `--trusted` |
| Who is it, and who owns it? | The identity and ownership claims the record declares verify against the keys their subjects publish | `--identity`, `--owner`, `--identity-verified`, `--owner-verified` |
| Did any scan find a problem? | At least one scanner reached a verdict, and none reported the record unsafe | `--safe`, `--scan-severity` |

Each is narrower than it sounds. `--trusted` says that a signature verifies, not whose: with a key, anyone can produce one. `--owner` and `--identity` match the subject a record declares, wildcards allowed, once a claim for it has been checked, whether that claim verified or failed, so pair them with `--owner-verified` or `--identity-verified` (`--verified` is shorthand for the owner check). `--safe` leaves out records no scanner could judge.

Each node computes this status in the background and rechecks it on a schedule: claims are verified again on every run of the node's identity task, every minute on the `dirctl daemon` and hourly by default on a deployed node, where the operator turns the task on, so a rotated key or a revoked trust bundle shows up on the next run. A copy synced to your laptop is checked by your laptop: signature and claim status are always computed locally, and a peer's scan reports count only when autosync brings them, marked as imported. Scanning itself is off by default on a laptop node. Each type has its own scanner: the skill scanner reads the skill bundle, the MCP scanner the server's source repository, and the A2A scanner the AgentCard.

A query states what this use needs, down to who must own the record:

```bash
# Agent Skills owned by the platform-tools team, with that ownership proven,
# a signature that verifies, and scans that found nothing unsafe
dirctl search \
  --module core/language_model/agentskills \
  --owner 'did:web:example.com:teams:platform-tools' \
  --owner-verified \
  --trusted \
  --safe
```

Run on your laptop's node with scanning turned on, it returns `release-notes` alone: `my-notes` declares no owner and was never signed, `repo-wiki` is an MCP server, and `release-agent` an A2A agent.

Every filter above reads the node's index, which is that node's own conclusion. When you do not want to take a node's word for it, because it is someone else's node or because the install matters, `dirctl verify` checks on your machine instead. It fetches the record's signatures from the node and verifies them locally with Sigstore (`--from-server` asks for the node's cached result instead), and it can require a specific key or keyless signer, which no search filter expresses:

```bash
# Re-check the signature on this machine, and accept it only
# if one of example.com's GitHub workflows made it
dirctl verify <cid> \
  --oidc-issuer https://token.actions.githubusercontent.com \
  --oidc-subject '^https://github\.com/example/'
```

The operator has the last word. An evaluation policy reads what the node knows about each record, including the keyless signer's identity and the claims' status, and stores a verdict; a policy at the search operation then decides which verdicts a query may return. On the platform, only what the organization's workflows signed and its teams own is discoverable:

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
    # Searches and the catalog return only records with that verdict
    - provider: cel
      name: search-vouched-only
      op: ["search"]
      mode: enforce
      expressions:
        - 'verdicts["cel:vouched-by-example"].compliant_and_current'
```

The search policy is compiled into every search and catalog query. Once the first evaluation pass has covered the index, it fails closed, hiding records not yet evaluated, and no caller filter can lift it. "Only checked records are discoverable" becomes a property of the node, not a habit of careful users.

Natural-language search ignores structured and trust filters, so it is for exploring, not gating. Network search has no trust filters either: trust is applied after the copy, by local search. Sharing beyond your organization relies on exactly that.

## Crossing organizations: announce, find, copy

Sharing across organizations is three acts, and keeping them apart keeps it safe.

```mermaid
flowchart LR
    subgraph ORG["example.com"]
        PLATFORM[("<b>Platform node</b><br/>release-notes")]
        DID["<b>DID document</b><br/>the team's public keys"]
    end
    NETWORK(["<b>Peer network</b><br/>CIDs and labels only"])
    subgraph PARTNER_ORG["Partner organization"]
        PARTNER[("<b>Partner node</b><br/>its own policy")]
    end

    PLATFORM -.->|"1. announce"| NETWORK
    NETWORK -.->|"2. find: a pointer to the CID"| PARTNER
    PLATFORM ==>|"3. copy: record, signature, claim"| PARTNER
    DID -->|"4. verify the ownership claim"| PARTNER

    classDef dirnode fill:#0251af,stroke:#0251af,color:#f3f6fd
    classDef network fill:#fbaf46,stroke:#fbaf46,color:#03142b
    classDef keys fill:#03142b,stroke:#0251af,color:#f3f6fd
    class PLATFORM,PARTNER dirnode
    class NETWORK network
    class DID keys
```

To announce, the platform runs `dirctl routing publish`. The node advertises the CID in the peer network's DHT and gossips the record's labels (skill, domain and module names, locator types), never its content. Every peer sees it, not just a chosen partner, and it stays announced, re-sent every 36 hours by default, until withdrawn. The platform announces `release-notes`; `repo-wiki` stays unannounced.

To find, the partner runs `dirctl routing search`. It matches only those four label types, exactly or, for skills, domains and modules, by hierarchical prefix, and never returns its own node's records. Each result is a pointer: a CID, the providing peer and its addresses, and a score. Nothing in it is trusted yet.

To copy, the partner pipes the results into `sync create`, which creates one copy job per providing peer, at the Directory address that peer advertises, for exactly those CIDs:

```bash
# On the partner's node: find Agent Skills that peers announced,
# and copy exactly those records
dirctl routing search --module core/language_model/agentskills --output json \
  | dirctl sync create --stdin
```

The signature, the public key and the ownership claim come along. The partner's node verifies the signature itself and resolves `did:web:example.com:teams:platform-tools` by fetching the team's DID document from example.com itself, at `https://example.com/teams/platform-tools/did.json`, so the proof of ownership does not depend on which node delivered the copy. The partner can then search with `--owner 'did:web:example.com:*' --owner-verified`, pin the signer with `dirctl verify`, and apply its own policy.

In Directory's [own terms](https://dir.agntcy.org/latest/dir/dir-choosing-a-setup/), discovery moves only CIDs and labels; retrieval moves the record bytes. Announcing controls who can find a record, not who can fetch it. A networked node serves any stored record by CID unless a pull policy refuses it, and a peer allowed to sync reads the node's whole registry, so unannounced is not private.

Fetching is access control. Between organizations, SPIRE federation authenticates nodes over mutual TLS, and per-method rules decide what a foreign trust domain may call. SPIFFE governs which node may fetch, not which record to trust; the signature and the ownership claim still make `release-notes` trustworthy. [Directory Federation](/technical/security/directory/2026/02/25/directory-federation.html) walks through the supported setup, on Kubernetes with SPIRE.

What remains is how each caller reaches the records.

## Every interface, every harness

One index, many doors: each interface suits a different caller, and all read the same records under the same node policies.

People use `dirctl`. Applications use the Go, Python, JavaScript and Rust SDKs over the same gRPC API, and can publish their own A2A card at startup for other agents to discover and delegate to, as the [Python](https://github.com/agntcy/dir-sdk-python/blob/v1.9.2/examples/example.py) and [JavaScript](https://github.com/agntcy/dir-sdk-javascript/blob/v1.9.2/examples/example.js) SDK examples show.

Agents use [dir-mcp](https://github.com/agntcy/dir-mcp), an MCP server with twelve tools, such as search, pull and verify, against one node. It sees only that node, so it belongs on your local one. Its search has no trust filters: asked for "trusted skills", the model verifies each CID itself, while the node's search policy still applies. [Native marketplace plugins](/technical/2026/09/22/dir-mcp-marketplace-plugins.html) covers the setup.

Over HTTP, a node's gateway, on by default in the daemon and enabled by the operator on a deployed node, serves an AI Catalog-style document at `/.well-known/ai-catalog.json` and an ARD-style list that filters by trust, safety, ownership and tags. Entries carry the resource's own card or skill, its trust status and, once a signature is verified, a trust manifest naming the signer.

`dirctl install` closes the loop, writing each record into every detected coding agent's native format, a skill folder or an MCP server entry, across twelve agents. A2A records are refused: agents are discovered and delegated to, not installed. Feed install from a search that checks:

```bash
# Skills and MCP servers that example.com teams own and sign, with scans
# that found nothing unsafe, into Claude Code for this repository
dirctl search \
  --module core/language_model/agentskills \
  --module integration/mcp \
  --owner 'did:web:example.com:*' \
  --owner-verified \
  --trusted \
  --safe \
  -o raw \
  | dirctl install --agents claude-code --project --yes
```

The resources are then ready for the next agent session. In CI, a step before the agent can check every record a project lists for a verified owner under example.com and a signature from the organization's workflows, and install them only if all pass. The agent starts with exactly what the organization vouches for, and a sandbox such as [SHADI](/technical/2026/11/30/shadi-kyvvu-coding-agent.html) limits what it can reach.

Agents are reached rather than installed. A coding agent that needs a release cut finds `release-agent` the same way, through search or dir-mcp, and delegates the task over A2A to the address its card names. Clients that speak A2A need the card itself, and `dirctl export` writes it from a search that checks:

```bash
# The AgentCards of A2A agents that example.com teams own and sign,
# one file per agent, for A2A clients to connect with
dirctl export \
  --format a2a \
  --output-dir ./agent-cards \
  --module integration/a2a \
  --owner 'did:web:example.com:*' \
  --owner-verified \
  --trusted
```

The gateway's AI Catalog lists the same agents under its A2A entry, so a client that reads the catalog finds them without `dirctl` at all.

## Closing thoughts

Go back to the skill your agent loaded this morning. With a signed, claimed record behind it, each question has an answer a machine can check. Who published it is an ownership claim checked against the owner's own keys, and a signature you can pin to the workflow that built it. Whether it changed is its CID. Who else can see it comes down to which nodes hold it, whether it was announced, and whom those nodes let in.

Three decisions stay with you. Whose signatures and which owners count: write them down as a node policy or a `verify` pin, not `--trusted` alone. Which fields must be searchable: put them in annotations, not only in module data. What you announce: announcing governs discovery, and access control governs retrieval. Get those right, and the same record travels from a laptop to a partner without anyone taking it on faith.

## References

- [AGNTCY Directory](https://github.com/agntcy/dir), its [trust model](https://dir.agntcy.org/latest/dir/dir-component-trust-model/), [identity and ownership claims](https://dir.agntcy.org/latest/dir/dir-component-identity/) and [content policies](https://dir.agntcy.org/latest/dir/dir-content-policy-enforcement/)
- [dir-mcp](https://github.com/agntcy/dir-mcp) and [OASF](https://github.com/agntcy/oasf)
- [Directory v1](/technical/2026/02/19/dir-v1.html)
- [ARD over Agent Directory](/technical/2026/06/17/ai-catalog-over-directory.html)
- [Directory Federation](/technical/security/directory/2026/02/25/directory-federation.html)

---

*Have questions? Join our [Slack community](https://join.slack.com/t/agntcy/shared_invite/zt-3xozr6nzq-i6LXv2P8l2kVW4_Prnny2w) or check out our [GitHub](https://github.com/agntcy).*
