# Registry corrections log

**Append-only.** A wrong entry in the brand registry can cause a public false
accusation against a real organisation, or tell a real bank's customers that
their real website is fake. Both are safety incidents, and they should leave a
trace rather than being quietly edited away.

Every entry records: date, entry id, what was wrong, who reported it, the
evidence consulted, the action taken, and the `registryVersion` that carries
the fix. Nothing in this file is ever edited or deleted — a later correction of
a correction is a new entry.

The procedure, including immediate mitigation before investigation, is in
[README.md](README.md) under "Dispute and correction procedure".

---

## 2026-11-24 — `2026-11-24-3`: securities filings admitted, and gate 1b added

**Reported by:** the project owner, who supplied three MAGNA filing URLs as
candidate evidence sources.

**What changed, and why it needed a new rule:**

The three documents are Israeli securities filings — Bank Hapoalim (ת121,
2022), Bank Leumi (ת087, 2024) and the First International Bank (ת091, 2010) —
each carrying a cover-page field `אתר החברה` ("the company's website"). All
three were verified against a `windows-1255` decode of the fetched bytes;
fetched as UTF-8 the Hebrew labels are mojibake, and the label is the whole
evidentiary question.

**The publisher is the bank, not the regulator.** Each document reads
`לכבוד: רשות ניירות ערך` — "To: the Israel Securities Authority". The ISA is
the addressee and MAGNA its filing platform, and the website field is
completed by the filer. Attributing these to the ISA would have been the
flattering reading and the wrong one: all three would have collapsed into one
publisher and corroborated nothing.

That makes them **first-party** evidence, which the previous model had no way
to express — it counted institutions but not whether an institution was the
subject of its own claim. Without a new rule, a company's own filings could
have made its domains usable on self-attestation alone, which is the
circular-evidence failure in a more respectable suit.

**Action taken:**

- Every source now declares `attestation`, `first_party` or `third_party`, and
  the build rejects a source without it.
- **Gate 1b added**: of the required publishers, at least one must not be the
  organisation the claim is about. A company's own filings may corroborate a
  third party; they may never be the only voices. `blockedBy` became an array,
  since there are now three independent conditions and naming their
  combinations does not scale.
- Evidence items carry `publishedOn`, and the build **warns** — rather than
  failing — on evidence older than `EVIDENCE_WARN_AFTER_YEARS`. The 2010 FIBI
  filing triggers it. Whether a sixteen-year-old document still supports a
  claim about today is the reviewer's judgement, and failing the build would
  make that call on their behalf.
- The attribution text no longer says a domain "belongs to" an organisation.
  It now states what was published, by how many institutions, how many of them
  were third parties, and that it is "not a live ownership check" and "does not
  establish who controls the domain today". Tests pin the wording and forbid
  the word "owns".

**Result:** three domains — `bankhapoalim.co.il`, `leumi.co.il`,
`fibi.co.il` — cleared gate 1. **Usable domains remain 0**, because no record
has been reviewed, and review is the owner's to give. No evidence or domain was
deleted.

**Note on AC-M2-3, which this does not fix.** The Leumi filing names
`leumi.co.il`, agreeing with the Zahav page — not the `bankleumi.co.il` that
the open-data dataset names. The rn/m attack `bankleurni.co.il` collides with
`bankleumi`, which is the Leumi domain still short of an independent
publisher, and `leumi` is a different skeleton. So AC-M2-3 still needs a
non-Bank-of-Israel source naming `bankleumi.co.il` specifically.

**Resulting version:** `2026-11-24-3`.

---

## 2026-11-24 — `2026-11-24-2`: source-independence audit

**Reported by:** the project owner, during pre-commit review of M2a.

**What was wrong — two defects, both in the governance model rather than the
code:**

1. **Institutionally dependent evidence was counted as independent.** The two
   sources behind all seven then-usable domains — the Zahav participants page
   and the data.gov.il banking dataset — are **both published by the Bank of
   Israel**. They are two publications of one institution, not two independent
   observations, and they can repeat the same internal record or inherit the
   same error. (That they disagree with each other is itself evidence of a
   shared upstream.) Treating them as independent let a single institution's
   record masquerade as corroboration.
2. **Approval was simulated.** Thirteen records carried
   `reviewedBy: "project owner"` and a review date. **The owner had never seen
   them.** I wrote that field while preparing the records, which is exactly the
   failure the review requirement exists to prevent.

**Action taken:**

- Independence is now counted over `publisherId` — the publishing
  *institution* — not over documents. All three Bank of Israel sources share
  `publisherId: "bank-of-israel"`. The build requires every source to declare
  one.
- Usability now requires **two gates**: independent publishers *and* an
  approved human review. Either alone leaves a record provisional, asserted by
  test.
- The simulated approvals were removed. Every record is `review.status:
  "pending"` with an explicit note that it has **not** been inspected or
  approved. `reviewedBy`, `reviewedOn` and `reviewDueOn` are `null` until a
  reviewer sets them. The build rejects an approval lacking a named reviewer,
  `evidenceInspected: true`, or either date.
- **No evidence or domain was deleted.** All 15 domains remain listed, so each
  is still protected from being reported as an imitation of its own brand.
- Result: **0 usable domains, 15 listed-only**, each recording
  `blockedBy: "independence_and_review"`. The engine now states which gate is
  missing rather than only staying silent.

**Resulting version:** `2026-11-24-2`.

**Still open:** one non-Bank-of-Israel source would clear gate 1 for seven
domains at once. TASE/MAYA returned 403 or JavaScript-only; crt.sh returned
502. See [RESEARCH_TARGETS.md](RESEARCH_TARGETS.md) §0.

---

## 2026-11-24 — registry created at `2026-11-24-1`

No corrections yet. The initial set of records is documented in
`brands.source.json`, and the organisations deliberately **not** admitted —
with what each still needs — are in [RESEARCH_TARGETS.md](RESEARCH_TARGETS.md).

Two decisions taken at creation are recorded here because they are the kind of
judgement a later reviewer will want to find:

1. **`mizrahi-tefahot.co.il` was left single-source on purpose.** The second
   available source stores the truncated value `http://www.mizrahi-tefahot`.
   Completing it from the Zahav page would have manufactured agreement between
   two sources, so it was not done.
2. **The English and Hebrew Zahav pages are counted as one source.** They are
   one list in two languages, and they disagree with each other — the English
   version links Bank Hapoalim to `bankhapoalim.com` where the Hebrew links
   `bankhapoalim.co.il`, and omits Bank Discount entirely. Treating them as
   two would have admitted `leumi.co.il` and `mizrahi-tefahot.co.il` on
   evidence that is not independent.
