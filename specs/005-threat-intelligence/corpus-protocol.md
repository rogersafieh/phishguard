# Feature 005 — corpus protocol and annotator guide (M1, T521)

**Status, 2026-11-25 (round 8):** the owner authorised public-evidence collection and a
first pass was run: **11 curated records and 153,030 unannotated CrUX candidates,
insufficient for a holdout** (see [corpus-sources.md](corpus-sources.md); nothing was
split or sealed). Earlier status: protocol for owner review, under the G1 text gate. **No corpus had
been collected** (T522). Owner instruction of 2026-11-25: local development
uses synthetic data only. The split-and-seal procedure exists as tested
tooling, `server/src/intel/eval/partition.ts`, and has been exercised on
synthetic corpora only.

This protocol puts [evaluation-plan.md](evaluation-plan.md) into practice. Where
the two differ, the evaluation plan governs.

---

## 1. What an item is

One **link as a user would receive it**, with its label and provenance:

| Field | Meaning | Rule |
|---|---|---|
| `id` | Stable identifier | Opaque; reveals nothing about the item |
| `label` | `phishing` or `legitimate` | Only from an eligible ground-truth channel (§3) |
| `url` | The link | **Stored defanged** (`hxxps://evil[.]example/…`), never clickable (NFR-13) |
| `reportedAt` (t₀) | When the item was **independently** reported (phishing) or collected (legitimate) | From the reporting channel's own timestamp. Never from a feed being evaluated |
| `labelChannel` | Which channel established the label | One of §3.1's channels, named |
| `campaignId` | Annotator-assigned campaign | §4 |
| `sector` | `bank`, `delivery`, `government`, `utility`, `telecom`, `retail`, `other` | evaluation-plan §3.1 |
| `language` | Language of the lure: `he`, `ar`, `en`, `other` | ≥ 25% of phishing items in Arabic |
| `pathSpecific` | `true` if the threat sits at a path on a **shared** host | §5. Reported as its own stratum under hostname-only matching (D10) |
| `notes` | Annotator rationale | Required for any adjudicated item |

Feature 005 collects **no user data**. Items come from public advisories, brand
owners' published warnings, and our own M1/M2a corpora (evaluation-plan §7).

---

## 2. Rules every collector follows

1. **Never visit a suspicious destination.** No click, no fetch, no preview, no
   screenshot service. The link is recorded as published in the advisory.
2. **No passive lookup on user-derived indicators**, whether RDAP, DNS, CT,
   WHOIS or anything else. For indicators from *public* advisories, a passive
   observation may be recorded as context only, never as the basis of a label
   (evaluation-plan §5.2).
3. **No submission of any item to any external service.**
4. **Defang on entry.** Raw links exist only in memory during processing.
5. **Restricted storage, time-limited, outside the public repository (D5).**
   Only the holdout *seal* (a SHA-256) is committed; manifests contain ids,
   labels and groups, never links.

---

## 3. Ground truth

### 3.1 Eligible label channels

| Channel | Label | Notes |
|---|---|---|
| INCD public advisory naming the domain or URL | phishing | Upstream of nothing we evaluate, as far as known; **unknown dependency is treated as dependency** (evaluation-plan §5.3) |
| A brand owner's own published warning naming the indicator | phishing | The warning must name the indicator, not merely describe a campaign |
| A legitimate service's own published domain or link format | legitimate | E.g. a bank's official notification domain, as the bank states it |
| CrUX origins (CC BY 4.0, with attribution) | legitimate **candidate** | Popular is not the same as legitimate: each candidate is annotated (§6) before it counts |

### 3.2 Never a label

- A listing in **any feed under evaluation**, or in any aggregator that
  includes it (the provenance graph decides; see
  [provenance-graph.md](provenance-graph.md)).
- RDAP or CT observations, domain age, or a certificate alone.
- Our own FR-24 findings or AI analysis.
- Majestic Million (licence unresolved; §6) and Tranco (CC BY-NC input).

---

## 4. Campaigns: the grouping annotators assign

A **campaign** is one lure operation. Annotators assign the same `campaignId`
when items share **two or more** of:

- the same lure template (wording that differs only in names, amounts or codes);
- the same impersonated brand;
- the same delivery channel and sender pattern;
- reports within the same **14-day** window;
- infrastructure reuse visible in the link itself, such as the same path
  structure or kit fingerprint.

Hosts themselves are never resolved (§2). In doubt, **join**, because a joined
group can only make the holdout harder. The tooling additionally joins items
by registrable domain and by near-duplicate link, so annotators needn't do
that by hand.

---

## 5. The path-specific stratum (hostname-only consequence)

Mark `pathSpecific: true` when the malicious content sits at a path on a host
**shared by unrelated parties**: a shared-hosting tenant path, a form-builder
or document-sharing link, or a compromised page on a genuine site.

FR-25 can't detect these by design (D10). They're excluded from headline
coverage, and their count is reported beside it (evaluation-plan §1.1).

---

## 6. Annotation and adjudication

1. **Two annotators** label each item independently from the channel's own
   text.
2. Agreement is measured with **Cohen's κ** per batch. A batch with κ below
   **0.8** is re-briefed and re-annotated before use.
3. Disagreements go to an **adjudicator**, who is never one of the two
   annotators. The adjudicated label and the rationale go in `notes`.
4. Legitimate candidates from CrUX are annotated too. An origin with any
   phishing signal in an eligible channel is **removed** from the legitimate
   set, not relabelled.
5. **Licences:** CrUX is CC BY 4.0, *"CrUX datasets by Google are licensed
   under a Creative Commons Attribution 4.0 International License"*
   (developer.chrome.com/docs/crux/methodology, read 2026-11-25). Attribution
   is recorded with the corpus. Majestic Million is CC BY 3.0 on its list page,
   but Majestic's site terms state *"You must not use any part of the materials
   on our sites for commercial purposes without obtaining a licence"*. **It's
   excluded unless Majestic confirms in writing** (T524).

---

## 7. Splitting, holdout requirements and the seal

| Requirement | Value | Enforced by |
|---|---|---|
| Unit of splitting | **The group**, never the row | `partition()`: union-find over registrable domain, campaign and near-duplicate link |
| Temporal rule | A group goes to the holdout only if **every** item was reported after the cutoff; a group straddling the cutoff goes wholly to development | `partition()` |
| Holdout minimum, legitimate | **≥ 400** in the holdout itself (owner correction) | `reportSplit()` |
| Holdout minimum, phishing | **≥ 100** (proposed) | `reportSplit()` |
| The same minimums in development | ≥ 400 / ≥ 100 | `reportSplit()` |
| Strata | Every sector and language present in both splits, or the gap reported | `reportSplit().missingStrata` |
| Path-specific stratum | Counted per split | `reportSplit().pathSpecific` |
| Seal | SHA-256 of the canonical holdout manifest (sorted ids, labels, groups, the cutoff), **committed before any source is evaluated against it**; approved at G7 | `holdoutManifest()`, `sealManifest()` |
| Access | Until G7 the holdout is used by no one for tuning. Retuning after a holdout run requires a **new** holdout | Procedure (evaluation-plan §6) |

**The cutoff is chosen before collection ends**, and recorded with the seal. It
must be late enough that the holdout meets its minimums.

---

## 8. Readiness checklist for T522 (real collection, not yet authorised)

- [ ] Owner authorisation to collect from public advisories (outside the
      synthetic-only scope of 2026-11-25)
- [ ] Restricted storage location and retention period agreed (D5)
- [ ] Annotators and an adjudicator named
- [ ] Provenance graph reviewed ([provenance-graph.md](provenance-graph.md))
- [ ] Cutoff date fixed

### 8.1 T522 work package (prepared 2026-11-25, round 6; no collection done)

**Purpose:** an evaluation **independent of every source under evaluation**.
Ingestion tests (local-staging.md §2 and §4) say nothing about detection.

**Scope:** **public evidence only.** No private user data, user reports or
consented user content without a separate authorisation (privacy-review §5).

**Steps, in order. Each needs your sign-off where marked:**

1. **Corpus-source register.** For every channel in §3.1, record its terms and
   licence, quoted, before anything is collected from it. That's the same
   discipline as licence-register.md, as a new "Corpus sources" section. A
   channel whose terms can't be verified isn't used. Known so far:
   - **CrUX:** CC BY 4.0, with attribution. Legitimate *candidates* only.
   - **INCD advisories, and brand owners' published warnings:** their terms
     aren't yet read. Only the indicator and a citation to the advisory are
     recorded, never the advisory's text.
   - **Majestic and Tranco:** excluded (§6, §3.2).

   *Your approval per channel.*
2. **Storage.** Use `phishguard-eval/corpus/`, outside the repository, through
   `server/staging/eval/storage.ts`. Items are defanged on entry (§2). Set a
   retention period. *Your approval of the period.*
3. **Collect** by hand from the published pages. Record each item to the §1
   schema with its citation and its `reportedAt` from the advisory. **Never
   visit, resolve or submit an indicator** (§2).
4. **Annotate:** two annotators and an adjudicator (§6), with a recorded
   inter-annotator agreement.
5. **Fix the cutoff before collection ends,** then run `partition()` and
   `reportSplit()`. Check the minimums: at least 400 legitimate and at least 100
   phishing items per split.
6. **Seal:** commit the `sealManifest()` hash **only**, never items. From then
   on, `holdoutAccess()` refuses the holdout until the thresholds are frozen
   and G7 is approved. The development split is used for tuning; **the
   holdout is used once** (G8).

**Authorised 2026-11-25 (round 8)** for public, appropriately licensed evidence. Steps 1 and 3 were run
within that limit ([corpus-sources.md](corpus-sources.md)); steps 2 (retention: proposed in local-staging §13), 4 (annotators), 5 and 6 are open.

**Superseded wording:** collection itself (step 3 onwards) was "not yet authorised". This work package
makes it ready to start the day you authorise it.
