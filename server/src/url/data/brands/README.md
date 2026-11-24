# The PhishGuard brand registry

**What this is:** a hand-verified, versioned record of which registrable
domains authoritative publishers associate with which organisations.

**What it is not:** a list of safe websites. Nothing in this directory asserts
that any URL, domain or page is safe. A real bank's real domain can serve a
compromised page, a vulnerable form, or a redirect somewhere else entirely.
The engine therefore emits `attribution` — *whose domain is this* — and never
a safety claim, and a test asserts that every attribution's text says so.

---

## Why this is the most dangerous file in the repository

Every other data file here is self-checking. The Public Suffix List ships its
own published test vectors; the Unicode confusables table is a mechanical
mapping. This file holds **claims about who owns what**, and a wrong claim
does not produce a failing test. It produces one of two harms:

1. **A false accusation.** The engine publicly names an organisation and says
   another domain is imitating it. If the registry is wrong, a real company is
   accused on the strength of our data.
2. **A false reassurance in reverse.** If a bank's real domain is missing, the
   engine can report that real domain as an imitation of the bank itself, and
   tell that bank's customers their real website is fake.

Both are worse than missing a phishing site. The rules below exist for that
reason, and the build enforces them rather than relying on review discipline.

---

## The two gates

A domain becomes **usable** — able to produce attribution or to anchor an
impersonation finding — only when **both** gates pass. Either one alone leaves
it provisional, and a test asserts that.

### Gate 1 — corroboration

Two requirements, both counted over publishing **institutions**.

#### 1a — independence: publishers, not publications

At least **two sources with distinct `publisherId`** must name that exact
registrable domain. `REQUIRED_PUBLISHERS` in `scripts/build_brands.mjs` is the
single place the number lives.

#### 1b — at least one third party

At least one of those publishers must not be the organisation the claim is
about (`REQUIRED_THIRD_PARTY_PUBLISHERS`). An organisation's own statement
about its own domain is self-attestation, and the "no circular evidence" rule
below exists for that reason.

This is not a dismissal of such a source. A statutory securities filing is far
stronger than a claim on a web page: it is signed by named authorised
signatories, dated, filed under a legal duty, and carries liability for a
misstatement. The bank is also the party that knows its own domain best, and
has no motive to get it wrong. So a company's own filings **may corroborate**
a third party — they are a genuinely different institution, and therefore a
different error path — but they may never be the only voices.

One third party is enough: paired with a first-party filing it gives two
institutions whose errors are independent, which is the whole purpose of
gate 1.

The word doing the work in 1a is *independent*. **Two publications of one
institution are not independent corroboration.** They can repeat the same
internal record, inherit the same error, and go stale together. So
independence is counted over institutions:

| Source | `publisherId` | `attestation` |
|---|---|---|
| `boi-zahav` | `bank-of-israel` | third party |
| `datagov-boi-banks` | `bank-of-israel` | third party |
| `boi-supervised-list` | `bank-of-israel` | third party |
| `magna-hapoalim-2022` | `bank-hapoalim` | **first party** |
| `magna-leumi-2024` | `bank-leumi` | **first party** |
| `magna-fibi-2010` | `first-international-bank` | **first party** |

`discountbank.co.il` is named by two separate Bank of Israel publications and
still has `publisherCount: 1`. That the two publications *disagree with each
other* (below) is evidence they share an upstream record rather than being two
observations.

Two notes on who counts as the publisher, both decided against the obvious
reading of the URL:

- `datagov-boi-banks` is distributed through data.gov.il, operated by the
  National Digital Agency. **The distribution channel is not the publisher.**
  The data is the Bank of Israel's, so it shares that `publisherId`.
- the `magna-*` sources are hosted on `magna.isa.gov.il`, the Israel
  Securities Authority's electronic filing system. **The ISA is the addressee,
  not the author**: each document reads `לכבוד: רשות ניירות ערך` — "To: the
  Israel Securities Authority" — and `אתר החברה` ("the company's website") is
  a cover-page field the *filer* completes. So the publisher is the bank, and
  the attestation is first-party. Attributing these to the ISA would have been
  the more flattering reading and the wrong one: all three would have
  collapsed into a single publisher and corroborated nothing. A test pins
  this.

**Current state: three domains have cleared gate 1** — `bankhapoalim.co.il`,
`leumi.co.il` and `fibi.co.il`, each on a Bank of Israel publication plus the
bank's own securities filing. The other twelve rest on Bank of Israel
publications alone. **No domain has cleared gate 2, so nothing is usable.**

Further counting rules, all enforced by the build:

- **Two language versions of one page are one source** — and ours demonstrably
  disagree with each other (below).
- **A source that publishes no addresses can never attest a domain.** The
  supervised-banking list is authoritative for which entities are regulated and
  contains no addresses at all. It is declared
  `countsAs: "entity existence only — NEVER a domain"` and the build refuses to
  count it towards any domain.
- **Each evidence item records `publishedValue`** — the string the source
  actually printed, before a registrable domain was derived from it. This is
  what makes a claim auditable rather than merely asserted.
- **No circular evidence.** A domain may not be evidence for itself. "The site
  says it is the bank" proves nothing about the site.

### Gate 2 — human review

`review.status` must be `approved`, and the build will not accept an approval
that lacks **a named reviewer**, **`evidenceInspected: true`**, a
`reviewedOn` date and a `reviewDueOn` date. Approval therefore cannot be
implied, inherited from a template, or filled in on someone's behalf.

> **Never set `status: "approved"` for someone else.** An earlier version of
> this registry recorded `reviewedBy: "project owner"` on thirteen records the
> owner had never seen. That is simulated approval, and it is precisely what
> the gate exists to prevent. Records are prepared as `pending`; only the
> reviewer changes that, after looking at the sources.

Every shipped record is currently `pending`.

`reviewDueOn` is `null` until an approval sets it, so a pending record cannot
be reported as stale — it is reported as *unreviewed*, which is the accurate
statement. Once approved, past-due records emit `brand_registry_stale` when a
caller supplies a clock, and a test fails if any approved record is past due
today, so staleness surfaces in CI without the engine reading a clock (which
would break its purity).

### Why a domain can be listed but not usable

Provisional domains are **still listed**, with `usable: false` and a
`blockedBy` reason. This is deliberate and **fail-safe**:

- Listing a domain stops it being reported as an imitation of its own brand
  (guard G1). Listing more owned domains can only *reduce* false positives.
- A provisional record produces **no attribution at all** and anchors **no
  finding**, per the owner's rule that unverified or provisional records must
  never produce authoritative public-facing attribution.

The cost of listing a domain we are unsure of is bounded: at worst we fail to
flag an impersonation of it. The cost of *omitting* a domain that really is the
brand's is that we accuse it. That asymmetry is why the registry is generous
about listing and strict about using.

---

## Declared sources, and what each can and cannot prove

| Source | `publisherId` | Proves | Does not prove |
|---|---|---|---|
| `boi-zahav` — Bank of Israel, Zahav (RTGS) Participants' Websites | `bank-of-israel` | That the Bank of Israel published this address for this participant | Completeness, currency, or that the site is safe. The page carries no disclaimer and does not say whether the list is exhaustive |
| `datagov-boi-banks` — Bank of Israel banking dataset via data.gov.il, field `Internet_Address` | `bank-of-israel` | The same, from a separate publication of **the same institution** | Independence from `boi-zahav`. **Contains a known defect** (below) |
| `boi-supervised-list` — Supervised Banking Corporations and Merchant Acquirers | `bank-of-israel` | That an entity exists and is regulated, with its reporting symbol | **Nothing about any domain.** The page has no hyperlinks and no addresses |
| `magna-hapoalim-2022` — Bank Hapoalim's own immediate report, MAGNA form ת121 | `bank-hapoalim` | That the bank stated `http://www.bankhapoalim.co.il` was its website in a document filed under a statutory duty on 2022-05-12 | That it controls the domain **today**. A filing is a dated statement, not a live check |
| `magna-leumi-2024` — Bank Leumi's own capital-register report, MAGNA form ת087 | `bank-leumi` | The same, for `www.leumi.co.il`, on 2024-04-25 | The same — and note it names `leumi.co.il` only, **not** `bankleumi.co.il` |
| `magna-fibi-2010` — First International Bank's own appointment report, MAGNA form ת091 | `first-international-bank` | The same, for `www.fibi.co.il`, on 2010-10-19 | The same, and **this one is sixteen years old**. The build warns on it |

The three Bank of Israel entries are one institution. The three `magna-*`
entries are three further institutions, but each is first-party and so cannot
satisfy gate 1b alone.

### What a securities filing does and does not establish

Worth stating plainly, because the temptation is to treat a government-hosted
regulatory document as proof:

- It establishes **what the organisation said, when, under what duty.** That is
  materially stronger than a claim on a web page.
- It does **not** establish current control of the domain. Domains change
  hands, lapse, or move to a subsidiary. Every item therefore carries
  `publishedOn`, the build warns above `EVIDENCE_WARN_AFTER_YEARS`, and the
  attribution text says in words that it is "not a live ownership check".
- It is **not** third-party verification. The ISA receives the filing; it does
  not check the website field.

### Reading the encoding correctly matters

The MAGNA pages declare `windows-1255`. Fetched as UTF-8 the Hebrew becomes
mojibake and the field **labels** are unreadable — which is the entire
evidentiary question, since an unlabelled `www.fibi.co.il` on a page that also
carries `www.isa.gov.il` and `www.tase.co.il` could be any incidental link.
Every value in this registry was read from a windows-1255 decode, and each
source records the digest of the bytes it was read from.

### Personal data in these sources

MAGNA filings also contain officers' full names, national ID numbers, dates of
birth and home addresses. **None of that is transcribed into this registry and
none of it belongs here.** Record only the corporate identity, the website
field and the document metadata.

### Independent publishers attempted without success

- **Tel Aviv Stock Exchange / MAYA.** The issuer directory returns HTTP 403,
  the API returns 403, and company pages are JavaScript shells. No
  company-website field was found in anything readable.
- **Certificate Transparency (crt.sh).** Unavailable — four queries timed out,
  four retries returned HTTP 502. In any case it is corroboration only, never
  sufficient alone: CAs may decline to log OV certificates, so absence proves
  nothing, and `O=` records what was validated *at issuance*, not current
  control.

Candidates not yet tried are listed in
[RESEARCH_TARGETS.md](RESEARCH_TARGETS.md).

### Known defects in authoritative sources

These are recorded because they are the reason the build validates. An
authoritative publisher is not a correct publisher.

1. **A truncated domain.** The open-data record for Mizrahi Tefahot stores
   `http://www.mizrahi-tefahot` — no public suffix at all. It is therefore not
   usable as evidence for any domain, and is deliberately **not** completed
   from the Zahav page, because completing it would be manufacturing agreement
   between two sources. Mizrahi Tefahot is consequently single-source.
   - Note this defect needs *two* build checks to catch. The Public Suffix
     List's implicit `*` rule would otherwise accept `mizrahi-tefahot` as a
     top-level domain, so the build requires a **listed** suffix, not merely a
     derivable one.
2. **The two language versions disagree.** The English Zahav page links Bank
   Hapoalim to `bankhapoalim.com`; the Hebrew page links it to
   `bankhapoalim.co.il`. The English page omits Bank Discount entirely. The
   English page labels a row "Postal Bank" and links `israelpost.co.il` while
   the Hebrew labels it "בנק הדואר" and links `bankhadoar.co.il`.
3. **Missing and malformed values.** Six of the eighteen open-data records
   have an empty `Internet_Address`; three omit the URL scheme.

---

## Adding or changing a record

1. **Establish the organisation** from a regulator or official register — not
   from a search engine. Record the citation.
2. **Collect two evidence items from distinct PUBLISHING INSTITUTIONS, at
   least one of them a third party**, each with the exact `publishedValue` and
   a retrieval date. If a source is not yet declared in `sources`, declare it
   with its `publisherId`, its `publisher`, its `attestation` and what it
   `countsAs`. Two checks before counting it:
   - compare the `publisherId` against the existing ones — a second
     publication of an institution already present adds no independence;
   - ask who **authored** the document, not who hosts it. A government
     platform carrying a company's filing is a channel, not a publisher.
   Add `publishedOn` wherever the source states a date, so the claim stays
   dated and the age warning can fire.
3. **Derive the registrable domain** from the published value; never invent,
   complete or correct a domain. If the published value is malformed, it is
   not evidence.
4. **Enumerate the brand's other owned domains in the same pass.** This is the
   largest false-positive source: a bank holding both a short and a long form,
   or a `.com` beside a `.co.il`, will have its own real domains flagged if
   only one is listed.
5. **Record a negative check** — any genuinely distinct organisation with a
   similar name, so it is a known case rather than a later surprise.
6. **Pick `distinctiveTokens` carefully.** A token must identify *this*
   organisation. Generic words are rejected by the build: without that,
   alias "post" would match `postman.com` and `postgresql.org`.
7. **Leave `review.status` as `pending`.** Preparing a record is not
   approving it. The reviewer sets `approved`, naming themselves and asserting
   `evidenceInspected: true`, after reading the sources.
8. **Bump `registryVersion`**, run `npm run build:brands`, and run the tests.
   The version appears in every finding the registry produces, so an old
   finding stays traceable to the data that produced it.

## Dispute and correction procedure

A wrong entry is a safety incident, not a bug. It is handled as follows.

1. **Intake.** A brand owner, user, or reviewer reports a disputed entry.
   *A public contact channel is to be established before launch* — tracked as
   a release blocker, not an engineering task.
2. **Immediate mitigation, before investigation.** Set the disputed domain's
   evidence to a single item, or drop the record to `usable: false`. This
   takes effect on the next build and stops the engine making any claim about
   it, while leaving it listed so it is still protected from being flagged.
   **Mitigation is never gated on agreeing with the complaint.**
3. **Investigate** against the declared sources. Record what the sources
   actually say, including when they disagree.
4. **Correct**, and append to `CORRECTIONS.md`: the date, entry id, what was
   wrong, who reported it, the evidence consulted, the action taken, and the
   resulting `registryVersion`. The log is **append-only** — a wrong
   accusation should leave a trace, not be quietly edited away.
5. **Respond** to the reporter with the outcome and the version it landed in.

## Files

| File | |
|---|---|
| `brands.source.json` | The reviewed artifact. **Edit this.** |
| `brand_registry.ts` | Generated. Do not edit. `npm run build:brands` |
| `CORRECTIONS.md` | Append-only log of corrections |
| `RESEARCH_TARGETS.md` | Organisations not yet admitted, and what each still needs |
