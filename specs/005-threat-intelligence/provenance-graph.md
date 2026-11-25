# Feature 005 — provenance graph (M1, T520)

**Purpose:** a label may judge a source only if its channel is neither
upstream nor downstream of that source (evaluation-plan §5.3). This file
records what is known about who draws from whom, and, as importantly, what
isn't known.

**Rule: an unknown dependency is treated as a dependency** until shown
otherwise.

**Status:** built from the facts already recorded in
[licence-register.md](licence-register.md) and the research of 2026-11-24. **No
new research was done for this file.** Feature 005 must not wait on
alternative-feed research (owner instruction, 2026-11-25).

---

## 1. Edges

`A → B` means B ingests or republishes A's data.

| Edge | Status | Basis |
|---|---|---|
| CERT Polska Warning List → Hagezi TIF | **Known** | Hagezi's repository lists CERT Polska among its sources (licence register) |
| CERT Polska → other aggregators (Phishing Army, PhishDestroy, Phishing.Database, …) | **Unknown → assumed** | Their upstream lists are incomplete or unstated (licence register) |
| INCD advisories → CERT Polska | **Unknown → assumed** | Whether CERT Polska ingests INCD advisories is unknown |
| CERT Polska → INCD | **Unknown → assumed** | — |
| Brand-owner warnings → CERT Polska | **Unknown → assumed** | Public reports reach CERT Polska; whether Israeli brand warnings do is unknown |
| Any public reporting form → CERT Polska | **Known in kind** | CERT Polska accepts public reports; their origin is unrecorded per entry |
| CrUX → any feed | **Not applicable** | CrUX is a popularity dataset, used only for legitimate candidates |

---

## 2. Consequences for evaluating CERT Polska

| Label channel | May judge CERT Polska? | Why |
|---|---|---|
| A CERT Polska listing | **Never** | A feed is never its own ground truth |
| Hagezi TIF, or any aggregator assumed downstream | **Never** | Downstream |
| INCD advisories | **Reported separately** | Dependency unknown → assumed. CERT Polska's coverage on INCD-labelled items is a separate figure, never pooled with independent channels |
| Brand-owner warnings | **Reported separately** until the dependency is resolved | Same reason |
| Legitimate items (CrUX, after annotation) | Yes, for false positives | Not derived from any threat feed |

**Implication:** until a dependency is resolved, every coverage figure for
CERT Polska is reported **per label channel**. A pooled figure is shown only
alongside the per-channel figures, and marked as resting on assumed
independence.

---

## 3. Open questions (none blocks Feature 005)

1. Does CERT Polska ingest INCD advisories, or Israeli brand-owner warnings?
   This could be answered by its documentation or by asking it. **Not
   researched now.**
2. The upstream sources of the aggregators in the licence register. They're
   deferred anyway, as licensing-ambiguous.
3. The INCD inquiry (draft, **not sent**) would also clarify INCD's own
   upstream sources.
