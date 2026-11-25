# Feature 005 — proposed G7 acceptance thresholds (for owner review)

**Status, 2026-11-25 (round 10):** a **proposal**. Nothing here is frozen,
approved or measured against a holdout. **G7 stays pending.** The coverage
numbers are **experimental candidates, not approved commercial release
criteria** (owner, round 9). The evaluation plan
([evaluation-plan.md](evaluation-plan.md) §2) says numeric production thresholds
must be *derived from development-set measurement*. **No development
measurement exists**: the independent corpus has 6 hostname-level phishing
items ([corpus-sources.md](corpus-sources.md), [corpus-feasibility.md](corpus-feasibility.md)).
So there are **no campaign-level or item-level results to report**, and this
document fixes the **method, the decision rules, the preconditions and the
sample sizes**. **The protocol is not weakened because data is hard to obtain**
(owner, round 10): every minimum below stands.

## 0. Corrections

- **Round 9.** The round 8 text said "Wilson 95% lower bound" while its figures
  were one-sided exact. One method now governs; `evaluation-plan.md` §6.3 is
  corrected.
- **Round 10 (owner).** The one-sided exact Clopper–Pearson method is accepted
  **for independent observations**. A bound computed on a design-effect-adjusted
  sample is **an approximation, not an exact Clopper–Pearson interval**, and this
  document no longer calls it one. The code names say so
  (`approxUpperBoundDesignEffect`, `approxLowerBoundDesignEffect` in
  `server/src/intel/eval/intervals.ts`). ρ = 0.5 and the 25% campaign-share cap
  are **provisional assumptions**, reported with a sensitivity range (§1.3).

## 1. Statistical methodology

### 1.1 Independent observations: one-sided exact (Clopper–Pearson)

| Question | Decision |
|---|---|
| Interval | **One-sided exact (Clopper–Pearson)**, α = 0.05 (95% confidence), per claim, **for independent observations** |
| Which side | **Upper** bound for anything that must be low (false positives, granularity errors). **Lower** bound for anything that must reach a level (coverage) |
| Why one-sided | Each rule is a one-direction claim. A two-sided 95% interval spends α/2 per tail, so its one-sided bound is only 97.5% confident and looser (0 of 600: 0.61% against 0.50%) |
| Zero events | Upper bound = 1 − 0.05^(1/n) |
| Multiple claims | Each claim is tested once and **must pass on its own**; an intersection of conditions needs no multiplicity correction. Strata (sector, language) are reported, not gated |
| Repeated looks | The holdout is evaluated **once** |
| Reporting | Always (x, n), the observed proportion and the bound; **the method label is reported with every bound** (exact, or approximate design-effect) |

### 1.2 Dependence: what is exact and what is not

| Figure | Unit | Exact? | Use |
|---|---|---|---|
| **Item level, independent design** | One legitimate origin per registrable domain per split (sampling rule) | **Exact**, because the design makes items independent | **Headline false-positive claim** |
| **Campaign level** | A campaign counts once: *covered at t* if any of its items was listed by *t* | **Exact if campaigns are independent of each other** (an assumption, stated) | **Headline coverage claim** |
| **Item level, design-effect adjusted** | Items, on n / DEFF with DEFF = 1 + (m − 1)·ρ, rounded conservatively | **Approximate. Not Clopper–Pearson** | **Sensitivity only**, never the headline |

So **coverage is judged at campaign level**, where the exact method legitimately
applies, and the item-level adjusted figure is shown beside it as a sensitivity
check. A split in which one campaign supplies more than **25%** of the phishing
items is **not accepted for the coverage claim** (provisional assumption, §1.3).

### 1.3 Provisional assumptions and sensitivity

**ρ (intra-campaign correlation).** Not estimated: no campaign data exists. ρ =
0.5 is a **provisional placeholder**; it is not used to decide anything. The
table shows how the APPROXIMATE item-level requirement moves across assumptions
(hits needed for the floor, from `sensitivityRows`):

| n | mean items per campaign (m) | ρ = 0 | ρ = 0.1 | ρ = 0.3 | ρ = 0.5 | ρ = 1 |
|---|---|---|---|---|---|---|
| **100**, floor 10% | 2 | 16 | 17 | 18 | 19 | 20 |
| | 3 | 16 | 17 | 18 | 20 | 22 |
| | 5 | 16 | 17 | 20 | 22 | 25 |
| | 10 | 16 | 20 | 23 | 28 | 40 |
| **200**, floor 10% | 2 | 28 | 29 | 31 | 31 | 32 |
| | 3 | 28 | 29 | 31 | 32 | 37 |
| | 5 | 28 | 30 | 34 | 37 | 40 |
| | 10 | 28 | 33 | 38 | 45 | 50 |

(At the 15% floor, n = 100: 22 at ρ = 0, rising to 26 to 40 as m and ρ grow; n = 200: 39, rising to 44 to 70.)

**Reading:** with few items per campaign the result is insensitive to ρ; with
large campaigns it is very sensitive. That is why the cap on a single campaign's
share and the campaign-level headline matter more than the value chosen for ρ.

**The 25% campaign-share cap** is likewise provisional. With 100 items it means
at least 4 campaigns; the campaign-level table (§2) shows that so few campaigns
cannot support a coverage claim anyway.

## 2. Acceptance rules (all on the sealed holdout, once)

| Metric | Rule | What it needs |
|---|---|---|
| **Granularity errors** | **0** | Tested on every ingestion run |
| **False-positive rate** | Exact one-sided upper 95% bound ≤ the owner's limit, on an **independent** legitimate sample. Candidate: **≤ 0.5%** | **0 FPs: ≥ 598 items.** 1 FP: ≥ 947. 2 FPs: ≥ 1,258. 400 items show only ≤ 0.75% |
| **Coverage at `t₀`** | **Campaign-level** exact one-sided lower 95% bound ≥ the floor (campaigns assumed independent). Experimental candidate: **≥ 10%** | See below |
| **Coverage at `t₀ + 1 h`** | Same; experimental candidate **≥ 15%** | See below |
| Coverage at +6 h, +24 h | Reported, not a criterion | |
| Item-level coverage | Reported **with its method label** (approximate, design-effect adjusted) across the §1.3 range | |
| Path-specific stratum | Reported beside, excluded from the headline (D10) | |
| Freshness | `checked` for ≥ the owner's share of a rolling window | Longitudinal sync log |

**Campaign-level requirement** (exact if campaigns are independent; covered
campaigns needed):

| Campaigns in the holdout | ≥ 10% floor | ≥ 15% floor |
|---|---|---|
| 10 | 4 | 4 |
| 20 | 5 | 7 |
| 25 | 6 | 8 |
| 30 | 7 | 9 |
| 50 | 10 | 13 |
| 100 | 16 | 22 |

**Proposed minimum:** at least **30 campaigns** in the holdout for any coverage
claim. Today there are **3 campaigns in total**, so no coverage claim can be
made. **Effectiveness claims are limited to what has been measured** (owner,
round 10): the measured statements are about ingestion integrity, granularity,
list behaviour and freshness, not about coverage of Israeli phishing.

**If legitimate items are not independent** (approximate, for sensitivity
only): 0 FPs need about 718 items at DEFF 1.2, 897 at 1.5, 1,196 at 2 and 1,794
at 3. The independent sampling rule avoids relying on these.

## 3. Proposed mass-change values (T553), not frozen

Observed so far, as **single intervals**, not rates ([local-staging.md](local-staging.md) §8).
**No value below is frozen until ≥ 7 days of observation** (owner, round 10).

| Gate | Proposal | Condition |
|---|---|---|
| R and A | At least **10×** the worst observed per-interval fraction, never below **2%** | After P6 |
| **Delisting confirmation** (plan §4.7.2) | **K = 3** counted observations at least 30 minutes apart; persistence **≥ 99%** of the suspected set; JSON corroboration **≥ 99%**, contradiction **≤ 1%**, JSON completeness **≥ 99%**; JSON fetched within 2 h of the TXT, published after the suspicion opened and at most 6 h before its fetch; automatic confirmation only up to **10%** of the list | All **provisional**; implemented and tested locally; values revisited after P6 |
| `maxBytes` / `maxEntries` / `maxLineLength` | About 11 MB / about 380,000 / 253 | |

## 4. Preconditions: nothing is tested until all hold

| # | Precondition | Today |
|---|---|---|
| P1 | ≥ 100 hostname-level phishing items and ≥ 400 confirmed legitimate items per split; **≥ 598 independent legitimate items** and **≥ 30 campaigns** in the holdout | 6 items, 3 campaigns, 3 legitimate. **Not met** |
| P2 | Two annotators and an adjudicator; κ ≥ 0.8 per batch | **Not met** |
| P3 | ≥ 25% of phishing items Arabic; every sector and language in both splits | 0%. **Not met** |
| P4 | Every item dated at its original observation time | 5 of 11 undated |
| P5 | Cutoff fixed; groups never straddle; no campaign above 25% of a split | Tooling exists; not run |
| P6 | ≥ 7 days of feed observation, ideally ≥ 14 with a weekend | [local-staging.md](local-staging.md) §8 |
| P7 | Holdout seal committed before any evaluation against it | None |

## 5. What the owner is asked to decide at G7

1. The false-positive limit (candidate 0.5%) and the independent sampling rule.
2. The campaign-level coverage floors and the 30-campaign minimum (experimental).
3. Whether to keep ρ = 0.5 and the 25% cap as provisional assumptions, or replace
   them once campaign data exists.
4. The delisting-confirmation values, after P6.
5. Annotators and an adjudicator (P2).
