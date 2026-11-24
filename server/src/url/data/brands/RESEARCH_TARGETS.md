# Research targets — what each record still needs

**Nothing in the registry is usable today.** Three domains have now cleared
gate 1 (independent corroboration), on a Bank of Israel publication plus the
bank's own securities filing. **No record has cleared gate 2, human review**,
and that is the owner's to give. All fifteen domains are therefore
**provisional**: listed so they are protected from being flagged, and silent
otherwise.

So this file covers two different gaps:

- **§0** — what the *already-collected* records need to become usable. This is
  the critical path, and for twelve of fifteen domains it is still one missing
  thing.
- **§1–5** — organisations with no usable domain evidence at all.

Nothing in this file is a claim that any domain belongs to anyone. Where no
domain is named, that is deliberate: no authoritative source consulted
published one.

---

## 0. The fifteen collected domains

### Cleared gate 1, waiting only on review (3)

Each has a Bank of Israel publication (third party) plus the bank's own
securities filing (first party, a second institution), which satisfies both
1a and 1b.

| Domain | Third party | First party | Note |
|---|---|---|---|
| `bankhapoalim.co.il` | 2 BOI publications | ת121 filing, 2022-05-12 | Strongest record in the registry |
| `leumi.co.il` | Zahav page | ת087 filing, 2024-04-25 | Most recent evidence |
| `fibi.co.il` | 2 BOI publications | ת091 filing, **2010-10-19** | **Sixteen years old.** The build warns; treat it as a reason to find something newer, not as settled |

**What these need: nothing further researched — only the owner's review.**
A newer First International filing would materially strengthen `fibi.co.il`
without changing its publisher count, and is the one cheap improvement here.

### Still blocked on independence, then review (12)

| Domain | Named by | What would clear gate 1 |
|---|---|---|
| `discountbank.co.il` | 2 BOI publications | one non-BOI source |
| `mercantile.co.il` | 2 BOI publications | one non-BOI source |
| `bankjerusalem.co.il` | 2 BOI publications | one non-BOI source |
| `bank-yahav.co.il` | 2 BOI publications | one non-BOI source |
| `onezerobank.com` | 2 BOI publications | one non-BOI source |
| `bankleumi.co.il` | 1 BOI publication | a non-BOI source naming **this** domain — see §4; **blocks AC-M2-3** |
| `bankhapoalim.com`, `mizrahi-tefahot.co.il`, `israelpost.co.il`, `bankhadoar.co.il`, `bankmassad.co.il`, `hsbc.co.il` | 1 BOI publication | a second publisher for that exact domain |

The same single addition still helps most: **one source published by an
institution other than the Bank of Israel**, naming the five
two-BOI-publication domains, would move all five past gate 1 at once.

Each of these banks files with the ISA too, so the same method that worked for
three domains should work for the rest — this is a search for the right filing
rather than for a new kind of source. It is deliberately left as a research
target rather than done here, because the owner scoped this round to reviewing
the three URLs they supplied.

### Independent publishers attempted, and the outcome

| Candidate | Outcome |
|---|---|
| **Israel Securities Authority / MAGNA** (`magna.isa.gov.il`) | **Yielded three sources** — but note the publisher is the *filing company*, not the ISA, so these are first-party. Verified via a `windows-1255` decode; a UTF-8 fetch makes the field labels unreadable |
| **Tel Aviv Stock Exchange / MAYA** | Issuer directory HTTP **403**; `api.tase.co.il` HTTP **403**; company pages are JavaScript shells returning only "Loading…". No company-website field found in anything readable. A browser-rendered session, or TASE's Data Services documentation, would be needed |
| **Certificate Transparency (crt.sh)** | **Unavailable** — four queries timed out at 60 s, four retries returned HTTP **502**. Also insufficient alone by nature: CAs may decline to log OV certificates (absence proves nothing) and `O=` reflects validation *at issuance*, not current control |
| **Israeli Companies Registrar** (data.gov.il) | Daily open dataset exists, but reportedly carries **no website field**. Worth confirming against the resource schema directly |

### Third-party publishers not yet attempted

Gate 1b means more first-party filings cannot substitute for these.

- **Ministry of Communications** licensing publications — relevant for Israel
  Post and for `net.il` holders.
- **Official app-store listings**, whose developer-website field the store
  verified. Independent of both the company and the regulator.
- **Bank of Israel Hebrew-language supervision pages**, which may carry
  addresses the English pages omit — but these share `publisherId`
  `bank-of-israel` and so add no independence, however useful for the
  acquirers in §1.

### Then: review

Independence alone is not enough. Each record also needs
`review.status: "approved"` with a named reviewer and
`evidenceInspected: true`. **The owner has reserved this to themselves and no
approval has been recorded on their behalf.** The evidence to inspect is in
`brands.source.json`: every item carries the source, the exact
`publishedValue` as published, and the retrieval date.

---

## 1. Merchant acquirers — Cal, Max, Isracard

**Status: entity verified, no domain evidence whatsoever.**

All three appear on the Bank of Israel's Supervised Banking Corporations and
Merchant Acquirers list, with reporting symbols (Cal – Israel Credit Cards
Ltd. 10023, Max It Finance Ltd. 10033, Isracard Ltd. 12002). That list
publishes **no addresses**.

They are also absent from both sources that do publish addresses: the Zahav
participants page lists banks, clearing houses and non-bank bodies but no
acquirers, and the open-data banking dataset's eighteen records contain none
of them.

**What is needed:** one authoritative publication that names an acquirer *and*
its address. Candidates not yet checked:
- the Hebrew-language Banking Supervision pages, which may differ from the
  English list;
- the Bank of Israel's credit-card-fee or comparison publications, which may
  cite each company's site;
- an official app-store listing, whose developer-website field the store
  verified.

This is the largest gap by exposure: card-fraud lures are a dominant Israeli
SMS-fraud pretext.

## 2. Israel Post — `israelpost.co.il` (listed, single source)

**Status: listed for protection only. Produces no attribution, anchors
nothing.**

The one source is the English Zahav page, and it is about the **Postal Bank**
rather than the postal operator: that row is labelled "Postal Bank" and links
`israelpost.co.il`, while the Hebrew version labels the same row "בנק הדואר"
and links `bankhadoar.co.il`. Using a banking-system participation list as
evidence for the national delivery brand would overreach, and the two
versions disagree about which domain the row even refers to.

**What is needed:** a source whose subject is Israel Post itself — the
Ministry of Communications' licensing publications, the Government Companies
Authority, or the Universal Postal Union's member directory.

**Highest-value target in this file.** "A parcel is waiting for you" is the
single most common Israeli smishing pretext, so this is the brand users most
need protected — and the one we currently cannot anchor.

## 3. DHL and Cainiao

**Status: no evidence from any source consulted.**

Neither appears in any Israeli regulatory source, which is expected: they are
not regulated financial entities. No domain is recorded for either.

**What is needed:** a primary source appropriate to a foreign carrier — the
Universal Postal Union directory, a corporate filing, or an OV/EV certificate
whose Subject organisation matches (see §5).

## 4. Bank Leumi and Mizrahi-Tefahot — listed, single source each

**Status: listed for protection only. These two are the reason acceptance
test AC-M2-3 is still outstanding.**

**Bank Leumi** is the sharpest case in the registry: three authoritative
sources attest its web presence, and they do not agree on the domain.

| Source | Publisher | Published value | Registrable domain |
|---|---|---|---|
| `boi-zahav` | Bank of Israel | `https://www.leumi.co.il/he` | `leumi.co.il` |
| `magna-leumi-2024` | Bank Leumi itself | `www.leumi.co.il` | `leumi.co.il` |
| `datagov-boi-banks` | Bank of Israel | `http://www.bankleumi.co.il` | `bankleumi.co.il` |

So `leumi.co.il` now has two institutions behind it and has cleared gate 1.
`bankleumi.co.il` still has one.

**This does not fix AC-M2-3, and the reason is specific.** The skeleton of
`bankleumi` is `bankleurni` (UTS-39 maps `m` to the sequence `rn`), so the
attack domain `bankleurni.co.il` collides with **`bankleumi.co.il`** — the
domain still short of an independent publisher. `leumi` and `bankleurni` are
different skeletons, so `leumi.co.il` clearing gate 1 does not help.

**What AC-M2-3 needs is a non-Bank-of-Israel source naming
`bankleumi.co.il` specifically.** Both domains remain listed, so both are
protected from being flagged.

**Mizrahi-Tefahot** has one usable source (`mizrahi-tefahot.co.il`, from the
Zahav page). The second source's value is the truncated
`http://www.mizrahi-tefahot`, which is not evidence for anything.

**What is needed — this is a decision, not research.** Three options, in
descending preference:

1. **Record a source that names `bankleumi.co.il`** published by someone other
   than the Bank of Israel. Smallest change, no rule relaxed. A Leumi filing
   that happens to print the longer domain would do it.
2. **Declare the Hebrew and English Zahav pages separate sources.** Cheap, but
   wrong in our judgement: they are one list in two languages, and they
   disagree with each other, which is evidence they are not independent.
3. **Change the anchoring rule** so a domain may anchor when the *brand* has
   two independent publishers and the *domain* has at least one, while
   attribution keeps the stricter per-domain bar. Defensible — the two claims
   carry different consequences, and Bank Leumi's brand now has two
   institutions behind it — but it is a governance change and the owner's
   call.

## 5. Global brands — Apple, Google, Microsoft, PayPal

**Status: no evidence recorded. Blocks acceptance test AC-M2-1.**

These were approved as research targets specifically because the owner's known
gap 1 is `аррӏе.com`, a homograph of a global brand: an Israel-only registry
provably cannot close it.

The intended source was Certificate Transparency — an OV/EV certificate whose
Subject `O=` is the legally validated organisation name, which is independent
of the company's own publications. **crt.sh was unavailable** at verification
time: four queries timed out at 60 s, and four retries returned HTTP 502. No
domain was recorded rather than filling one in from memory.

Two caveats to carry forward when this is retried, both verified:

- CAs may choose **not** to log OV certificates, so absence from CT proves
  nothing;
- `O=` records what the CA validated **at issuance**, not current control.

So CT is corroboration, never sufficient alone. A second source — an official
app-store listing, or a corporate filing — is needed alongside it.

**The MAGNA method does not transfer here.** These four are not Israeli
issuers and do not file with the Israel Securities Authority. The equivalent
would be an SEC filing (EDGAR) or the company's own annual report — and under
gate 1b those are first-party, so one of them cannot be the only source
either.

**Retry is cheap**: re-run the CT queries, and `test/url/brand.test.ts`
already proves the matching works for `apple.com` via an injected registry, so
only data is missing.

---

## Summary

| Target | Entity verified | Domain evidence | Publishers | Third party | Gate 1 | Reviewed | Blocks |
|---|---|---|---|---|---|---|---|
| Bank Hapoalim (`bankhapoalim.co.il`) | Yes (BOI) | 2 BOI + own ת121 filing | **2** | 1 | **Cleared** | No | — |
| Bank Leumi (`leumi.co.il`) | Yes (BOI) | Zahav + own ת087 filing | **2** | 1 | **Cleared** | No | — |
| First International (`fibi.co.il`) | Yes (BOI) | 2 BOI + own ת091 filing (2010) | **2** | 1 | **Cleared** | No | — |
| Discount, Mercantile, Jerusalem, Yahav, One Zero | Yes (BOI) | 2 BOI publications each | 1 | 1 | No | No | all detection |
| Bank Leumi (`bankleumi.co.il`) | Yes (BOI) | 1 BOI publication | 1 | 1 | No | No | **AC-M2-3** |
| Mizrahi-Tefahot | Yes (BOI) | 1 usable (second truncated) | 1 | 1 | No | No | — |
| Israel Post | — | 1, and about the Postal Bank | 1 | 1 | No | No | — |
| Cal, Max, Isracard | Yes (BOI) | **None** | 0 | 0 | No | No | — |
| DHL, Cainiao | — | **None** | 0 | 0 | No | No | — |
| Apple, Google, Microsoft, PayPal | — | **None** (crt.sh 502) | 0 | 0 | No | No | **AC-M2-1** |

**The binding constraint is now review, not research.** Three domains are
fully sourced and wait only on the owner's inspection. For the remaining
twelve, one non-BOI source naming the five two-BOI-publication domains clears
gate 1 for all five at once; `bankleumi.co.il` needs its own, and the global
brands need any source at all.
