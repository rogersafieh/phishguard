# Feature 005 — licence register

**Rule (Constitution v2.3.0, "Threat-intelligence sources"):** no source may be
downloaded — even for evaluation — or synchronised without an entry here and a
recorded owner approval **for that use**. Approving one source approves no
other.

**Status, 2026-11-25:** entry 1 (CERT Polska) has **final G4 approval for
evaluation only**, and its evaluation-download authorisation (G6) is
**effective**, both recorded by the owner on 2026-11-25. The owner's separate
real-feed authorisation limits it to **local staging** and the approved
`evaluationUseLimits`. **No source is approved for production** (G8/G9).

In 005-M2 this register gains a machine-readable mirror
(`server/src/intel/register/`) and a build gate that refuses any source whose
entry is missing, unapproved or past review — the same pattern as the M2a brand
registry.

---

## Entry fields

| Field | Meaning |
|---|---|
| `id` | Stable source id |
| `operator` | Who publishes it |
| `termsUrl` | Where the governing terms live |
| `governingQuotes` | The exact wording relied on |
| `verifiedOn` / `verifiedHow` | When and how the terms were read |
| `commercialUse` | What the terms say, quoted, not inferred |
| `attribution` | Required or not; any naming restrictions |
| `semantics` | Exact matching granularity, as the source defines it |
| `refreshGuidance` / `retention` | As the source states them |
| `knownLimits` | Coverage, warranty, anything that limits what a match means |
| `ownerDecisions` | Decisions actually given, with dates |
| `g4LicenceApproval` | **Recorded only when the owner gives it** |
| `g6EvaluationAuthorisation` | **Recorded only when the owner gives it** |
| `reviewDueOn` | Re-verification date; once passed, the source is unavailable |

---

## Entry 1 — CERT Polska Warning List

| Field | Value |
|---|---|
| `id` | `cert-pl-warning-list` |
| `operator` | CERT Polska, NASK-PIB (Poland's national CSIRT) |
| `termsUrl` | https://cert.pl/en/warning-list/ (section "Data usage policy") |
| `verifiedOn` | 2026-11-24; **re-verified 2026-11-25** |
| `verifiedHow` | Direct automated read of the English page and, on 2026-11-25, of the Polish original (https://cert.pl/lista-ostrzezen/, section "Zasady korzystania z danych"). Documentation only: **no list file was requested**. Short quotations only; the rest paraphrased and marked as such. Neither page shows a "last updated" date |
| `reverification2026_11_25` | All five governing statements are **unchanged**: commercial use, *"Attribution of the data source is not required."*, the warranty disclaimer, *"every 5 minutes"* and *"6 months"*. **Newly quoted:** *"Users are not entitled to use the names, designations, logos or other visual identifiers of NASK-PIB"*; where a source is named, it *"must not imply any cooperation, partnership, endorsement, certification or support"*. Polish: *"Wskazanie źródła danych nie jest wymagane."* **Not stated anywhere:** a redistribution restriction, a rate limit, or a registration requirement for users. A separate agreement exists only for telecom operators (with UKE, the Ministry of Digitization and NASK). Our own `evaluationUseLimits` still forbid redistribution |
| `commercialUse` | ✅ *"The Warning List may be used by any user for any purpose, including commercial purposes"* |
| `attribution` | *"Attribution of the data source is not required."* **Naming restriction (paraphrased):** users may not use the NASK-PIB or CERT Polska names or logos in a way that implies endorsement, certification or partnership. Hence the UI's non-affiliation statement ([consent-wording.md](consent-wording.md)) |
| `warranty` | Provided *"without any representation or warranty as to its completeness, accuracy or the malicious nature of the domains."* Users block *"at their own risk"*; NASK-PIB and CERT Polska accept no liability (paraphrased) |
| `semantics` | **Domains.** *"subdomains of domains present on the List should be also blocked"*. The page's example: if `a.example.com` is listed, `a.example.com` and `b.a.example.com` are blocked, **but not `example.com`** (re-read 2026-11-25). So entries ingest as `domain_and_subdomains`, which is exactly the upward-only rule of spec §5. The text format is *"single domain per line"*. URL-level entries: none. **Fully compatible with hostname-only transmission (D10)** |
| `refreshGuidance` | *"list of blocked domains should be updated every 5 minutes"* |
| `retention` | Domains remain listed for *"6 months"* |
| `deliveryFormats` | **As stated on the page (2026-11-25), not followed:** under `https://hole.cert.pl`, `/domains/v2/domains.txt` (active domains, one per line), `.csv` (TSV), `.json`, `.xml`, `_adblock.txt`, `_hosts.txt`, `_mikrotik.rsc` and `_rpz.db`. There's also an `actions.log` stream of additions and removals, *"grouped by year"*. **Correction:** the page states only v2 paths, and says nothing about v1. The earlier "v1 deprecated" note came from search results. A10 is answered on paper; T552 confirms it by an authorised fetch |
| `perEntryListingTime` | **Still unknown** (plan A8). Neither page states a per-entry timestamp. The published specification (`/schema/certpl_lista_ostrzezen_api_v2.pdf`) was retrieved on 2026-11-25 but **couldn't be read**: it isn't extractable as text, and no PDF tool is installed. Either read it as text, or settle A8 in T552. If no timestamp exists, only `first_observed_at` exists, and source latency can't be measured |
| `knownLimits` | Built to protect **Polish** users; ISPs use it under an agreement with Poland's regulator (UKE). **Israeli coverage is unknown and likely limited**; the evaluation decides |
| `quarantine` | Applies. Additions in the high-impact set become pending holds (plan §5). A CERT Polska listing of an official Israeli host is held for review, never dropped and never whitelisted |
| `ownerDecisions` | 2026-11-24: *"CERT Polska is approved as a candidate for evaluation, not yet for production integration."* 2026-11-24: *"CERT Polska as the first evaluation candidate."* 2026-11-24 (G4): approved **in principle for evaluation**, *"subject to the final licence-register entry."* 2026-11-24 (D6): evaluation-only downloads authorised **once the required governance gates are complete**. 2026-11-25 (round 6): G6 is effective once G1, G2a, G3a and final G4 are recorded. **2026-11-25 (round 7), verbatim:** *"I give final approval to licence-register entry 1 (CERT Polska), with its evaluationUseLimits, on 2026-11-25. The next licence review is due on 2027-02-23."* and *"I authorise real-feed evaluation of CERT Polska. This authorization is limited to local staging and the approved evaluation-use limits."* |
| `g4LicenceApproval` | **Final, for evaluation only (owner, 2026-11-25)**. Production use needs a separate approval at G8/G9 |
| `g6EvaluationAuthorisation` | **Effective 2026-11-25**: G1, G2a, G3a and final G4 are recorded (tasks.md, round 7). Real-feed evaluation separately authorised the same day, **local staging only** |
| `evaluationUseLimits` (approved with final G4, 2026-11-25) | **Staging only**, which the owner's authorisation narrows to **local staging on the operator machine**. At most one download per 5 minutes, and by default one per 30 minutes during evaluation. Downloaded copies are never redistributed or published. No user data in any request. The copy is deleted at the end of evaluation unless production use is approved |
| `reviewDueOn` | **2027-02-23** (final G4 on 2026-11-25 + 90 days, as the owner stated). From 2027-02-24 the gate refuses every use until the terms are re-verified and a new date is recorded |

### Entry 1 — final G4: completed 2026-11-25

1. Terms re-read on the day of finalisation (2026-11-25), with no change found.
2. `evaluationUseLimits` approved as stated above.
3. `reviewDueOn` set to 2027-02-23.
4. Owner approval recorded, by date, in tasks.md (round 7).

Deferred to G6 or later, by design: the v2 download endpoints (A10), and whether
per-entry listing times exist (A8). Both are learned only by reading the live
service, which this register doesn't authorise before G6 is effective.

---

## Deferred or excluded — not eligible in Feature 005

Recorded so that they aren't re-researched, and so that the reason travels with
the decision. Per your instruction, none of these blocks progress.

| Source | Reason | Basis |
|---|---|---|
| Google Web Risk | **Deferred by owner decision.** Owner-confirmed pricing: Lookup 100,000/month free, then $0.50 per 1,000; `hashes.search` $50 per 1,000; `computeDiff` free, but calling it reprices `uris.search` at the `hashes.search` rate | Owner-confirmed, 2026-11-24 |
| Google Safe Browsing | Non-commercial only | *"may not use the Safe Browsing API for commercial purposes"* (Terms) |
| VirusTotal (public API) | Non-commercial; queries join the community dataset | *"must not be used in commercial products or services"*; *"Any IoC submitted or queried… accessible to the community"* |
| OpenPhish community feed | Commercial use prohibited | Terms bar business use, *"including security operations and threat intelligence"* |
| Spamhaus DBL (free) | Non-commercial, low-volume only | Fair-use terms |
| URLhaus | Malware, not phishing; commercial use may need a Spamhaus subscription | *"Phishing is not Malware"*; Terms §4.1 |
| PhishTank | New registrations reportedly closed since 2020 (secondary source); current Cisco EULA unread | Wikipedia; phishtank.org |
| phishunt.io | **Licensing-ambiguous until the live ToS is read.** CC0 per a ~214-day-old index; SANS-derived fields are CC BY-NC-SA | Search index of phishunt.io/tos |
| PhishDestroy | Licence conflict: MIT, CC-BY and CC0 statements | Hugging Face card, GitHub, its FAQ |
| Phishing.Database | MIT on the repository, but **no upstream sources named** | README |
| Phishing Army | Contradictory statements (CC BY-NC 4.0, and "no additional restriction"); upstream conditions apply | phishing.army |
| Hagezi TIF | A GPL-3.0 aggregator that includes CERT Polska and others | GitHub |
| PhishStats | Licence *"for lawful security research, threat intelligence, and related purposes"*; raw redistribution forbidden; commercial rights unstated | phishstats.info/terms |
| APWG eCX | Paid membership | apwg.org/membership |
| INCD (סייבר-נט) | Inquiry drafted, **not sent** ([incd-inquiry-draft.md](incd-inquiry-draft.md)) | — |

### Evaluation-corpus sources (not threat feeds)

| Source | Status |
|---|---|
| Tranco | **Not usable**: inherits CC BY-NC from one of its inputs |
| **CrUX** | **Usable for legitimate candidates, with attribution** (verified at source on 2026-11-25, T524). The licence is CC BY 4.0, not CC BY-SA as earlier noted from a secondary source: *"CrUX datasets by Google are licensed under a Creative Commons Attribution 4.0 International License"* (developer.chrome.com/docs/crux/methodology). Popular isn't the same as legitimate, so each candidate is annotated (corpus-protocol §6). Whether the licence covers the `rank` field isn't stated; the corpus doesn't rely on rank |
| **Majestic Million** | **Excluded unless Majestic confirms in writing** (T524). The list page says *"Licensed under a Creative Commons Attribution 3.0 Unported License"*, but Majestic's site terms (13 April 2026) say *"You must not use any part of the materials on our sites for commercial purposes without obtaining a licence to do so from us."* The conflict is unresolved |
| M1 / M2a legitimate corpora | Usable: our own |
