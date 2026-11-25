# Feature 005 — corpus feasibility: independently documented Israeli phishing indicators

**Status, 2026-11-25 (round 9).** A focused feasibility investigation, as the
owner asked, on top of the round 8 register ([corpus-sources.md](corpus-sources.md)).
**Licensing and independence were recorded before any collection.** This round
**collected nothing new**: the feasibility result below shows why. This document
holds **no indicator** (counts and quoted licence text only).

**How it was done.** Only reporting pages, licence pages and repository licence
metadata were read. **No suspicious destination was visited, resolved or
submitted; no list was downloaded.** Where a page could not be read (HTTP 403,
404), that is recorded and the page was not retried.

## 1. Priorities and what the public record offers

| Priority | What was found | Hostname-level indicators named |
|---|---|---|
| **Israel Police / traffic fines** | Police warnings of SMS impersonating the police and a "National Traffic Fines Center"; a press report of a fictitious "Israel Traffic Authority" 100-shekel fine; a vendor study (ReasonLabs, via press) of a network impersonating the police. None of the pages read names the fake hostname | **0** |
| **Israel Post / parcels** | Operation Red Deer (email and malware, 2022 to 2023); a postal-impersonation family in Unit 42's global smishing report (2025-10-23) that lists Israel among the countries | **1** (an Israel Post-branded entry in Unit 42's list) |
| **Banks** | Check Point's 2019 Israeli-bank smishing report (already in the corpus); Bank of Israel's phishing page and fraud warning describe patterns and name no domain | **0 new** |
| **Highway 6 / toll** | National Cyber Directorate alert of 2026-06-17 (via Srugim): an SMS inside an existing GOV.IL thread; names no hostname | **0** |
| **Government impersonation** | Cato Networks on a MuddyWater tax-authority campaign (already in the corpus); a Malmanta report of fake government domains (press only); National Insurance warnings | **0 new** |
| **Hebrew and Arabic campaigns** | The campaign descriptions found are Hebrew. **No Arabic-language Israeli campaign report naming a hostname was found** | **0** |

Across rounds 8 and 9 the public, independently documented record yields about
**8 hostname-level items** in total (6 collected, 2 more identified in Unit 42),
against **200** needed to give two splits.

## 2. Licence and independence register (recorded before collecting)

*Independence* means the label does not derive from CERT Polska or from a feed
that includes it, and the item was not selected by looking at CERT Polska's list.

| Candidate source | Licence or terms found | Independent of CERT Polska? | Israel-targeted? | Verdict |
|---|---|---|---|---|
| **Unit 42 smishing report** (Palo Alto Networks, 2025-10-23) | Page: no reuse sentence found in the text read; its Terms of Use are linked. Repository `PaloAltoNetworks/Unit42-timely-threat-intel`: **GPL-3.0** (GitHub licence metadata) | Yes as to labels (vendor telemetry), selected from a published report | Israel named among countries; **2** entries identified (1 Israel Post-branded, 1 on the `.il` TLD; counts only) | **Usable in principle, 2 items.** GPL-3.0 applies to the repository; whether it reaches a bare hostname recorded as a fact is the owner's call. Not collected: negligible yield |
| **OpenPhish Community feed** | Terms: *"You agree not to use any part of the Services for any commercial purposes, including, but not limited to, security operations, threat intelligence, detection, enrichment, product development ..."* | Unknown | No country label documented | **Excluded.** Product development is named as a prohibited use without prior written consent |
| **OpenPhish academic programme** | *"Applicants are prohibited from using the data for any commercial purposes."* and *"... from sharing the data with third parties."* Access is by approval for 60 days | Unknown | Not documented | **Excluded** unless the project qualifies as non-commercial academic work **and** the owner applies (that is external correspondence: not done) |
| **PhishTank** | Developer and terms page returned **HTTP 403**. Secondary sources conflict (one says Creative Commons Attribution-ShareAlike 2.5, another "restrictive"). Needs registration | Unknown | No country label known | **Unresolved; not used.** The primary terms could not be read |
| **Phishing.Database** (community) | **MIT** (GitHub licence metadata) | **Cannot be established**: it aggregates unspecified community sources and states no per-item provenance | No country label; a `.il` TLD filter would miss Israel-targeted `.com` hosts | **Not used.** MIT covers the compilation, not necessarily upstream data; independence unverifiable |
| **phishunt.io** | States CC0 for its outputs | **No**: describes itself as ingesting OpenPhish and PhishTank | No | **Excluded** (inherits upstream terms) |
| **URLhaus (abuse.ch)** | Not read | n/a | n/a | **Out of scope**: malware distribution, not phishing |
| **Press reports** (Israeli outlets) | Rights reserved; no licence (round 8 register) | Yes | Yes | Facts only, as in round 8: a hostname, a date and a citation, no text |
| **Official advisories** (INCD via press, Israel Police, Bank of Israel, National Insurance) | gov.il, Israel Post and police sites returned 403 or reset; `btl.gov.il` page 404 | Yes | Yes | Usable when readable, but **they almost never name a hostname** |
| **Press count of INCD takedowns** (thousands of phishing infrastructures handled) | A headline figure only; not read | n/a | Yes | Shows the **volume exists**; the **indicators are not public** |

## 3. Conclusion: reliable public data is insufficient

**Public, appropriately licensed and independently documented Israeli
hostname-level phishing indicators are not available in the quantity the
evaluation needs.** The limiting factor is not licensing: official bodies
describe campaigns but do not publish the hostnames, and the large open feeds are
either licensed against product development or have no verifiable provenance.
At the observed yield (a handful of named hostnames per month of reading
advisories), **100 per split would take years of passive reading.** No standard
was weakened, nothing was manufactured, and this is reported as a limitation.

## 4. What this does and does not block

- **Blocked:** a *coverage* claim on an Israeli holdout (G7, G8). It stays
  **unmeasured**, and no product wording may imply coverage. This is consistent
  with FR-25's rule that absence from a list is never safety.
- **Not blocked:** the *false-positive* and *granularity* claims. They need
  legitimate items, and 153,030 CrUX Israel origins (CC BY 4.0) exist as
  candidates; the bottleneck there is annotation (two annotators), not data.
- **Not blocked:** the list-property measurements that need no Israeli phishing
  corpus: freshness, churn, listing latency (`InsertDate`), mass-change behaviour.
- **Roadmap:** Strategic Feature 3, Israeli Scam Intelligence (engineering milestone 006, [../006-israeli-scam-intelligence/spec.md](../006-israeli-scam-intelligence/spec.md))
  does not depend on this corpus, on CERT Polska, or on G7.

## 5. Options for the owner (none taken)

| Option | What it needs | Effect |
|---|---|---|
| **A. Prospective collection** (a month or more) | Time; items dated the day first seen, from public advisories and consented sources | Slow; yield may still be low (§3) |
| **B. An authorised data partner** (INCD, ISOC-IL, a brand owner's fraud team, a takedown vendor) | External correspondence: **not done**, and the INCD inquiry stays unsent | The only route likely to reach 100 per split |
| **C. Consented user reports** | A separate privacy assessment and consent design | Real prevalence data, with its own risks |
| **D. Narrow the claim** | Owner decision at G7 | Release criteria cover false positives, granularity and freshness only; coverage reported as **not measured** |
