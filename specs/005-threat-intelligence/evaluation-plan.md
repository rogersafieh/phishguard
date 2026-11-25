# Feature 005 — independent evaluation plan

**Purpose:** measure whether a threat-intelligence source protects **Israeli**
users, honestly enough that a negative answer is accepted.
**Status:** protocol draft for 005-M1. **No data has been collected, no feed
downloaded, and no threshold frozen.** Thresholds are frozen at **G7**, before
any holdout evaluation.

---

## 1. What is measured, in priority order

| Priority | Metric | Definition |
|---|---|---|
| **1** | **Coverage at report time** | Share of holdout phishing items matched by the source *at `t₀`*, the moment the item was independently reported |
| **2** | **Coverage within one hour** | The same, at `t₀ + 1 h` |
| 3 | Coverage at +6 h and +24 h | Reported for shape; **not** a release criterion on its own |
| 4 | **False-positive rate** | Share of holdout legitimate items matched |
| 5 | **Granularity errors** | Matches outside the source's defined scope. **Target: 0** |
| 6 | Latency distributions | §4 |

Report time and the first hour come first because SMS campaigns are short-lived:
a link that is listed a day later protected nobody who received it that morning.

**Two kinds of result, never mixed (owner instruction, 2026-11-25):**

- **Ingestion success:** the store answers exactly what the feed says. This is
  measured by `server/staging/eval/run_eval.ts` against the feed's own entries
  ([local-staging.md](local-staging.md)).
- **Detection effectiveness:** the metrics above, measured only against the
  **independent** corpus (T522, [corpus-protocol.md](corpus-protocol.md)
  §8.1).

A source matching its own indicators proves the first. It is never reported
as recall, coverage or precision.

### 1.1 Measuring a hostname-only check (D10)

FR-25 sends only the hostname, so every item is evaluated **as the client
would submit it**: the corpus link → the client normaliser → the hostname →
lookup. Four consequences:

1. **A separate path-specific stratum.** Phishing hosted at a specific path on
   a *shared* legitimate host (shared hosting, form builders, file-sharing,
   compromised pages on genuine sites) is labelled at annotation time and
   **reported separately**. FR-25 can't detect it by design. It's excluded from
   the headline coverage figures, and its size is shown next to them, so the
   gap stays visible rather than diluted.
2. **Legitimate shared hosts.** A listing that matches a legitimate
   shared-hosting hostname counts as a false positive in the ordinary way. The
   hostname-only design doesn't excuse it.
3. **Unsupported and malformed outcomes** (IP literals, unlisted suffixes, and
   so on) are counted and reported per stratum. They're never scored as a
   no-match or as a match.
4. **Pending review.** When the evaluation pipeline runs with quarantine
   enabled, an item whose hostname hits a pending hold is reported as
   `pending_review`. It's never counted as covered or as missed. Coverage is
   also reported with holds counted as released, so the cost of quarantine can
   be measured.

---

## 2. Two kinds of threshold — they are not interchangeable

| | **Feasibility threshold** | **Production acceptance thresholds** |
|---|---|---|
| Purpose | Decide whether a source is worth further work | Decide whether a source may be **enabled for users** |
| Value | Israeli coverage at +24 h **≥ 10%**, with a lower 95% bound above 0 | **Derived from development-set measurement**, then approved and frozen at G7 |
| Status | Experimental. **Passing it does not qualify a source for commercial release** | Binding. A source must pass every one on the sealed holdout |
| Applies to | Development set | Holdout only |

The production thresholds will cover, at minimum: coverage at `t₀`, coverage at
`t₀ + 1 h`, the false-positive rate's upper 95% bound, and granularity errors
(fixed at zero). Their numeric values are **not set in this document**. Setting
them before the development data exists would be choosing numbers without
evidence.

---

## 3. Corpus

### 3.1 Composition

| Stratum | Phishing | Legitimate |
|---|---|---|
| Banks | Hebrew and Arabic lures | Real notification links and domains |
| Delivery (Israel Post, couriers) | "חבילה ממתינה" and fee pretexts | Real tracking-link formats |
| Government (Tax Authority, Police, National Insurance, tolls, parking) | Fine and refund pretexts | `gov.il` services and subdomains |
| Other (utilities, telecoms, retail) | Mixed | Mixed, including legitimate shortened links |
| Cross-cutting | ≥25% Arabic-language phishing | Hebrew IDN domains; legitimate shared-hosting sites; **legitimate messages, not just URLs** |

### 3.2 Minimum sizes — per split, not combined

| Split | Legitimate | Phishing |
|---|---|---|
| **Holdout** | **≥ 400** | ≥ 100 (proposed) |
| Development | ≥ 400 | ≥ 100 |

**The holdout itself must contain at least 400 legitimate examples.** Zero false
positives in 400 gives a 95% upper bound of about 0.75% (the rule of three).
The phishing minimum of 100 per split is my proposal, so that recall has an
interval of roughly ±10% in the split that decides.

### 3.3 Splitting without leakage

Items are split **by group, never by row**, and the holdout is drawn
**later in time** than the development set.

1. **Build groups** with union-find. Two items share a group if they share any of:
   - a **registrable domain** (PSL, including private suffixes), so two URLs on
     `evil.example` can never straddle the split;
   - a **campaign**, as assigned by annotators from the lure template, target
     brand, delivery channel and time window;
   - a **near-duplicate canonical URL**, differing only in query, fragment or a
     token-like path segment;
   - for legitimate items, the same registrable domain, so a site used to tune
     the matcher can't be used to judge it.
2. **Temporal cutoff.** Every group whose first item is reported after the
   cutoff date goes to the holdout; groups straddling the cutoff go wholly to
   development.
3. **Stratify** within the time constraint, so both splits cover every sector
   and both languages.
4. **Seal** the holdout: record the SHA-256 of its manifest in the repository
   **before any source is evaluated against it**, and approve the seal at G7.

---

## 4. Timestamps and latency

Two times describe when an entry appeared, and they answer different questions:

| Time | Meaning |
|---|---|
| `sourceListedAt` | When the **source** says it listed the entry — only if the source publishes one |
| `firstObservedAt` | The earliest time **our synchronisation** activated a generation containing it |

| Latency | Formula | Answers |
|---|---|---|
| **Source latency** | `sourceListedAt − t₀` | How fast does the source list it? Available only where `sourceListedAt` is |
| **PhishGuard availability latency** | `firstObservedAt − t₀` | How fast could a PhishGuard user have been warned? Includes our sync lag |
| Sync lag | `firstObservedAt − sourceListedAt` | How much do we add? |

Rules:

- The two times are **never substituted** for each other. Where a source
  publishes no listing time, source latency is reported as *unavailable*, not
  approximated.
- Entries **present at bootstrap** are excluded from every latency metric: their
  `firstObservedAt` is when we started, not when they were listed.
- Items never listed within the observation window are **censored**, and are
  reported as such rather than dropped.

---

## 5. Ground truth

### 5.1 What may establish a label

A phishing label requires **an attributable, independent source that names the
indicator itself**:

- an INCD public advisory naming the domain or URL;
- a brand owner's own published warning naming it;
- *(future, separately approved)* a consented user report, labelled by two
  independent annotators and adjudicated.

### 5.2 What may not

- **RDAP or certificate-transparency observations alone are never ground
  truth.** A recently registered domain or a fresh certificate is consistent with
  phishing and with a legitimate launch.
- **No external passive lookup — RDAP, CT, DNS or anything else — may be run on
  a user-derived indicator** in Feature 005. Any such lookup needs its own privacy
  assessment and owner approval. For indicators taken from *public* advisories,
  passive observations may be recorded as **supporting context only**, never as a
  label's basis.
- **No suspicious destination is ever visited.**

### 5.3 Independence

- **Provenance graph.** Before evaluation, record which sources draw from which.
  Hagezi, for example, includes CERT Polska.
- **Leave-one-source-out.** A label may judge source *X* only if its channel is
  neither upstream nor downstream of *X*. A feed's own entries are never its own
  ground truth.
- **Unknown dependency is treated as dependency** until shown otherwise. For
  example, whether CERT Polska ingests INCD advisories is unknown; until it is
  known, INCD-sourced labels are reported separately for CERT Polska.

---

## 6. Procedure

1. **005-M1:** build the corpus and splits; seal the holdout; record the
   provenance graph. The protocol is in [corpus-protocol.md](corpus-protocol.md),
   the graph in [provenance-graph.md](provenance-graph.md). The split and seal
   are implemented and tested on synthetic corpora
   (`server/src/intel/eval/partition.ts`). **Real collection (T522) awaits
   separate authorisation;** 2026-11-25 authorised synthetic data only.
2. **Development:** measure each source on the development set; tune matching
   logic only, never the labels; fix any granularity error at its root.
3. **G7:** propose production thresholds from development measurement; you
   approve them and the seal; they are frozen.
4. **Holdout:** run once per source. Report every metric, stratified by sector
   and language, with **one-sided exact (Clopper–Pearson) 95% bounds**, cluster-
   adjusted for campaign dependence ([g7-proposal.md](g7-proposal.md) §1; this
   replaces the earlier "Wilson 95% intervals", round 9).
5. **G8:** per-source go/no-go against the frozen thresholds. A source that fails
   is not enabled, and **the result is reported, not re-run**.

**Retuning after holdout requires a new holdout.** Otherwise the holdout has
become a development set.

---

## 7. Data handling

- Indicators are stored **defanged** (`hxxps://evil[.]example`) and rendered
  non-clickable (NFR-13).
- Corpus data from real users stays in restricted storage with a retention limit
  and is excluded from the public repository (D5). Feature 005 collects no new
  user data.
- The corpus never enters the production indicator databases.
- No corpus item is ever submitted to any external service.
