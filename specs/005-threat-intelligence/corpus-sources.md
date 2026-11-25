# Feature 005 — corpus-source register (T522, step 1)

**Status, 2026-11-25:** collection authorised by the owner ("public,
appropriately licensed evidence only"). This is the register that
[corpus-protocol.md](corpus-protocol.md) §8.1 step 1 requires, with what
**actually** happened on the day. It holds **no indicator**: the collected items
sit in `%LOCALAPPDATA%\phishguard-eval\corpus\`, outside the repository, as the
protocol requires (§2, D5).

**How pages were read.** Only the public advisory or article pages listed below,
by a fetch-only helper. **No suspicious destination was visited, resolved or
submitted.** For every page only the *indicator* and a *citation* were recorded;
no article text was copied. Each site's reuse terms are quoted so the choice is
checkable. Where a page prints no date, the item's observation time is
**unknown**, never filled in.

## 1. Channels used

| Channel | What was read | Terms found, quoted | Use |
|---|---|---|---|
| **Press reports** (ice.co.il, 2022-08-24; Jerusalem Post, 2023-08-23) | A reader's Israel Post SMS case; a National Digital Agency warning | ice.co.il, `Terms/UseTerms`: copying or publishing any part needs the company's *"prior written consent"*. Jerusalem Post terms: nothing in them licenses use of copyrighted material *"except where specifically permitted"* | **Facts only**: a hostname, the date, the publisher. No text is copied or redistributed. Terms don't restrict recording a fact and a citation. Owner to confirm |
| **Security-vendor research** (Cato Networks via GBHackers, undated; Check Point Research, 2019-08-12) | Indicators of compromise named in reports | GBHackers: *"All Rights Reserved"*, no terms page found. Check Point: *"©1994– Check Point Software Technologies Ltd. All rights reserved."* (checkpoint.com/copyright) | **Facts only**, as above. Both name hosts as indicators of an Israeli-targeted campaign |
| **Owner-published official domain** (Route 6 operator's own warning page; the National Digital Agency's statement of `gov.il` hosts, via the Jerusalem Post) | An operator's own notice; an agency's statement of its hosts | Route 6: terms page exists (`ContentPage.aspx?Id=5756`), **not read**. | **Legitimate** label, the domain only, as its owner states it |
| **CrUX, Israel country list, October 2026** | A 1.1 MB CSV of origins with rank buckets, mirrored on GitHub | Google: *"CrUX datasets by Google are licensed under a Creative Commons Attribution 4.0 International License"* (developer.chrome.com/docs/crux/methodology, read 2026-11-25). The mirror (`zakird/crux-top-lists`) states it caches *"public data posted by Google"* but **carries no licence file of its own** | **Legitimate CANDIDATES only**, with attribution: *Chrome UX Report, Google, CC BY 4.0*. A popular origin is not a label until annotated (§6). The mirror's missing licence file is recorded as a provenance risk: the Google dataset is the licensed source |

## 2. Channels sought and not usable today

| Channel | What happened | Consequence |
|---|---|---|
| gov.il and the National Cyber Directorate's warning pages | Every automated request returned **HTTP 403** | Not used. The owner could add items by hand from a browser, citing the page |
| Israel Post's site | **HTTP 403** | Same |
| Israel Police's site | **Connection reset** twice | Same |
| National Insurance Institute (`btl.gov.il`) warning pages | Three URLs found by search returned **HTTP 404** | Not used |
| Israel Hayom | **HTTP 403** | Not used |
| Bank warnings (Leumi, Discount, Mizrahi-Tefahot, Bank of Israel) | Search results describe campaigns but **name no fake domain** | No items |
| Kvish 6 / Highway 6 toll SMS | The operator's notice and the Cyber Directorate's alert of 2026-06-17 (via Srugim) **name no domain** | No items |

## 3. Considered and excluded, with the reason

| Item | Reason |
|---|---|
| A sender domain from CERT-IL's 2022 Israel Post email alert (Cymulate repost) | A **sender address**, not a link a user would be asked to check, and its name suggests a compromised legitimate site. Not a hostname-level item |
| A Moroccan news site redirect named in the Check Point report | The report says it was **not** a phishing host |
| Group-IB's Middle East postal campaign, Polish KNF's postal report | Israel is one of many countries and **no Israel-specific indicator** is named |
| Sender names (for example "IsraelPost", a fictitious "traffic authority") | Not hostnames: nothing FR-25 can match |
| Anything listed by CERT Polska, or by any aggregator that includes it | **Never a label** (corpus-protocol §3.2). No collected item was selected by looking at the feed |

## 4. What was collected (counts only)

| | |
|---|---|
| Curated records | **11**: 8 phishing, 3 legitimate |
| Phishing, **hostname-level** | **6** (path-specific: **2**, a link shortener and a compromised site) |
| Phishing campaigns | 3 (Israel Post SMS 2022; Tax Authority / gov.il email, undated; a bank smishing wave 2019) |
| Observation time **known** (day precision) | 6 of 11. **5 are undated** and cannot enter the holdout |
| Sector | government 6, bank 2, delivery 2, toll/traffic 1 |
| Language | Hebrew 9, other 2. **Arabic: 0** (the protocol needs ≥ 25% of phishing items) |
| Label status | all `single_source`; **none double-annotated**, κ not measured |
| Confidence | high 5, medium 6 |
| CrUX legitimate **candidates** | **153,030** accepted, 21 rejected by the hostname validator; 124,805 distinct registrable domains; rank buckets 1 k: 1,000, 5 k: 4,000, 10 k: 5,000, 50 k: 39,996, 100 k: 49,995, 500 k: 53,039. **None annotated** |

**The corpus cannot support a holdout.** The protocol needs ≥ 100 phishing items
and ≥ 400 confirmed legitimate items **per split** (200 and 800 for both). There
are **6** hostname-level phishing items (shortfall **194**) and **3** confirmed
legitimate items (shortfall **797**). The 153,030 candidates would cover the
legitimate side once annotated, but annotation needs two human annotators and
an adjudicator. This is reported as a limitation. **Nothing was manufactured,
no split was made and no seal was committed.**

Public advisories almost never name the indicator: they describe the campaign.
Reaching 100 hostname-level phishing items would need either a longer
prospective collection (say, a month of public reports, with each item dated
the day it is first seen) or an authorised data source that does name
indicators (a brand owner's takedown list, a CERT's IOC feed that is not an
evaluated source, or consented user reports under a separate authorisation).

## 5. Historical coverage is not prospective detection

A **current** snapshot cannot say what a source listed on a past date. The six
phishing hostnames were looked up **by set membership only** in the current
CERT Polska snapshot: **0** are present. That is uninformative, not a miss:

- the dated items are from 2019 and 2022, outside the list's stated retention
  (six months), so absence is expected;
- the four undated items have no observation time at all.

No coverage figure is therefore reported. Detection effectiveness will be
measured **prospectively**: an item is recorded with its observation time the
day it is first seen, and its source listing time is read later from the
source's own `InsertDate` (`listing_times.ts`, `timeToListing`). Items never
listed in the window are censored, not dropped (evaluation-plan §4).

The Israel CrUX candidates were also set against the current snapshot, as a
**false-positive screen only**, never as a score: **4** candidates are listed
exactly, **0** sit under a listed ancestor, and **3** are the parent of a
listed entry (the granularity case FR-25 must not turn into an accusation).
These are candidates for human review, not findings: a popular origin on a
phishing list may be a genuinely compromised site or a shared platform.
