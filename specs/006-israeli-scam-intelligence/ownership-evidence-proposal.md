# Proposal: verifying official-domain ownership for FR-26's claim-versus-link finding

**Status, 2026-11-25: PROPOSAL ONLY.** Written at the owner's round 11
instruction. **No domain is approved or proposed for approval in this document;
it contains no domain at all.** Nothing here modifies FR-24: the files
`server/src/url/data/brands/brands.source.json` (SHA-256
`2fdb02cecef3e046d151800f30f6a0df4a366c63eade500bfad29158b9a394ae`) and
`brand_registry.ts` (`196f7b3f98115092e6bd6fcd7b38275ce3dc8969878e7c69adb095f263ef73fc`)
are byte-for-byte as committed at `353399c`, and no file under `server/src/url/`
is in any diff.

**Owner decisions, rounds 12 and 13 (2026-11-26):** the shared ownership-evidence
ledger (**Option A**) is approved as the architecture, with **Option C for the first
release** (no claim-versus-link finding; D-006-5). Ledger implementation is deferred
to its own gate (G-006-6). O-1 to O-5 are answered (§8). **No domain or channel-scope
record is approved**; all provisional registry domains remain unverified, and nothing
may be implemented that produces a claim-versus-link finding without approved
ownership and channel-scope evidence.

## 1. The rule this proposal serves (owner, round 11)

1. **Provisional FR-24 registry entries are not verified ownership evidence.**
2. **No claim-versus-link mismatch finding** is produced unless the required
   **domain ownership** and **domain-scope** evidence has been verified.
3. Priority bodies: Israel Police, Israel Post, Highway 6, Israeli banks,
   government services.
4. **No divergent duplicate registry.**
5. **The owner approves every domain.** This project never approves one on the
   owner's behalf.

## 2. Where the registry stands today (counts only)

| Fact | Value (registry version `2026-11-24-3`) |
|---|---|
| Entities | **13**: 11 banks, the Postal Bank, Israel Post |
| Entities with `reviewStatus: approved` | **0** (all 13 are `pending`) |
| Domain records | 15 |
| Domain records with `usable: true` | **0** |
| Domains that cleared the corroboration gate (its README) | 3 (each on a Bank of Israel publication plus the bank's own filing) |
| Gate 2 (owner review, T443) | **not cleared for any domain** |
| Israel Police, Highway 6 operator, any government body | **not in the registry** |

So today FR-26 could use **none** of it. The README's own words: *"No domain has
cleared gate 2, so nothing is usable."*

## 3. What a claim-versus-link finding must be able to assert

The finding says, in effect: *"this message says it is from B, and the link goes
to a host that is not one B uses."* It is wrong, and accuses a genuine message,
if B legitimately sends links to a host the evidence does not list: a payment
provider, a short-link domain, a subdomain delegated to a vendor, a second
registrable domain. A list of **official web domains** does not tell us that.
Two different kinds of evidence are therefore needed, and they are not the same:

| Evidence | Question it answers | Today |
|---|---|---|
| **E1: ownership** | Which registrable domains does B own? | Partly present in FR-24's registry, **unreviewed** |
| **E2: domain scope in messages** | Which hosts does B use in links it sends **by message**, is that list complete, and do subdomains belong to B? | **Absent everywhere** |
| **E3: freshness** | Is the evidence recent and does it expire? | Registry has a `reviewDueOn` field, **null** for all |

## 4. The proposed finding rule (`FR-26-10`, redrafted)

A claim-versus-link finding for a body B is produced **only if all hold**:

1. **E1:** B's record is **`approved`** by the owner (the registry's own gate 2,
   T443) and every domain used is **`usable`** under the registry's existing two
   gates (two distinct publishers, at least one a third party; owner review).
2. **E2:** a **message-channel scope record** for B exists, with one of:
   - `enumerated`: dated sources state the complete, current set of hosts B uses
     in links in the **relevant channel and message type** (O-2); a **partial list
     is insufficient**; every host in the set is typed **`owned`** (a domain the
     organisation owns, E1) or **`authorised_third_party`** (a host run by a vendor
     the organisation's own statement authorises, with that authorisation cited).
     **A third-party host is never recorded or presented as organisation-owned.** A
     link outside the set may produce the finding;
   - `no_links_policy`: B publishes that it never sends links in such messages;
     this is **not** a claim-versus-link finding but a **tier B** rule
     (documented pattern) and follows the tier B admission rules;
   - `unknown` (the default): **no finding**.
3. **E3:** neither record is past its review-due date, which is **at most 180
   days** after its review (O-3), earlier when evidence requires or revokes.
4. The finding's wording is *"the link's host is not among the hosts B's
   published list names for messages. This does not mean the message is
   fraudulent."* It never says fake, fraudulent, malicious or safe.

If any of 1 to 3 is missing, **the condition is unavailable**, not "false": the
result says that the claim-versus-link check could not be made for this body.

## 5. Avoiding two registries: the ledger design

FR-24's `brands.source.json` stays the **only** registry of domains. FR-26 needs
three things FR-24 does not hold: E2, bodies the registry lacks, and a place to
record the verification of each. Options:

| Option | What it is | FR-24 touched? | Verdict |
|---|---|---|---|
| **A. Ownership-evidence ledger (recommended)** | One new file for FR-26 that holds **evidence, not domains**: for each body, the E2 scope record, source citations (URL, publisher, publication date, retrieval date, archive hash), reviewer and review-due date. For a body that **is** in FR-24's registry it refers to the registry's `id`; domains are read from the registry, never copied. A body that is **not** in the registry is recorded as a `candidate` that no code reads. | **No** | Recommended |
| B. Extend FR-24's registry schema with a message-channel section | Adds optional fields to `brands.source.json` and its build and tests | **Yes**: data, build script, pinned digests, tests | Not now: a separate, owner-approved FR-24 change request |
| C. No claim-versus-link in the first release | FR-26 ships with tier A and tier B only | No | The **default fallback**; the first release does not depend on E1 or E2 |

Under A, divergence is made impossible by tests, not by discipline:

- **Reference integrity:** every ledger reference to a registry `id` and domain
  must resolve in the registry at its pinned hash; otherwise the build fails.
- **No copy:** the ledger schema has no free-text domain field for a body the
  registry holds.
- **Promotion is a separate act:** a `candidate` body (police, Highway 6,
  government) can enter the registry only through an FR-24 registry change
  request that the owner approves, with the registry's own gates. FR-26 reads a
  candidate only after that.
- **Zero-capability test:** with the registry as it stands, a test asserts that
  **no claim-versus-link finding can be produced** for any body (no approved
  entity, no usable domain).

## 6. Verification procedure, per body (owner approves each domain)

| Step | Who | Output |
|---|---|---|
| 1. List the sources: an official statement of the body's domains, a third-party publication (a regulator or registry), and the body's statements about links in messages | Claude retrieves what is reachable; **the owner saves by hand** any page that refuses automated reading (gov.il, Israel Post, Israel Police returned 403 or reset on 2026-11-25) | Dated, hashed copies outside the repository |
| 2. Apply the registry's existing independence rule to E1: two distinct publishers, at least one a third party; two language versions of one page count once | Claude drafts | An evidence table per domain, **empty of approval** |
| 3. Record E2 from primary statements; if only the body itself says which hosts it uses, the record says so and the finding's wording is limited to *"differs from the hosts the body itself says it uses"* | Claude drafts | A scope record, status `drafted` |
| 4. **Owner review of each domain and each scope record** | **The owner** | `approved` with name and date, or `rejected`. Nothing is approved by default or by elapsed time |
| 5. Expiry | | A review-due date on each record; past it, the condition is unavailable |

## 7. Priority bodies: what is known and what is missing

| Body | In FR-24's registry? | E1 | E2 | Next step |
|---|---|---|---|---|
| Israeli banks (11) and the Postal Bank | Yes, `pending` | 3 domains cleared gate 1; **none** reviewed | Absent | T443 review by the owner; then E2 per bank |
| Israel Post | Yes, `pending` | Not reviewed | Absent (the site refused automated reading) | Owner saves the pages; T443 review |
| Israel Police | **No** | None | None | Candidate; owner supplies primary pages |
| Highway 6 operator | **No** | None | None | Candidate; the National Cyber Directorate page was unreachable |
| Government services | **No** | None | None | Candidate; per-agency evidence needed |

## 8. Owner decisions (answered 2026-11-26)

- **O-1:** **Option A** (shared ledger) with **Option C for the first release**; ledger
  implementation deferred to G-006-6.
- **O-2:** A body's own authoritative statement **may** support E2 if it explicitly
  establishes a **complete, current** list for the **relevant message channel and
  message type**. Partial lists are insufficient. Wording stays narrowly attributed
  to the body's own statement.
- **O-3:** **180 days** is the maximum E1 and E2 review interval, with earlier expiry
  or revocation when evidence requires it.
- **O-4:** Manual retrieval of inaccessible official sources is approved. The exact
  URLs and instructions are prepared only when necessary (see
  [source-register.md](source-register.md)).
- **O-5:** Candidate organisations may be proposed to the shared registry through
  **separately approved FR-24 change requests**.
- **Distinction required:** organisation-owned domains and authorised third-party
  message hosts are separate record types (§4).
- **Not approved here:** any domain, any channel-scope record.

Tasks: [tasks.md](tasks.md), Phase 6 (T660 to T665), gate **G-006-6**. All pending.
