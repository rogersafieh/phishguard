# M2 Research: Brand Impersonation Detection

**Feature:** 003 — Real URL and Domain Verification
**Milestone:** M2 (research and architecture only — nothing implemented)
**Builds on:** M1, commit `4e09271`
**Status:** awaiting owner approval
**Date:** 2026-11-24

---

## 0. How to read this document

Every factual claim below is in one of three states, marked explicitly:

| Mark | Meaning |
|---|---|
| **VERIFIED** | Read from a primary source, cited with a URL and a retrieval date |
| **UNVERIFIED** | Found, but from a secondary source or a partial read; must be confirmed before code depends on it |
| **DESIGN** | A proposal of mine, not a fact about the world |

This matters more in M2 than it did in M1. M1's data was one vendored file whose
correctness is self-evident from its own test vectors. M2's data is **claims
about who owns what**, and a wrong claim here does not produce a failing test —
it produces a confident, sourced, wrong accusation against a real company, or a
real bank's customers being told its real site is a fake.

---

## 1. The sourcing problem, which is the whole problem

Requirement 2 says: *never invent or assume a brand's official domain.* Taking
that seriously changes the shape of the milestone, because of a finding that is
worth stating before anything else:

> **VERIFIED — the authoritative source for *which* Israeli banks exist is not a
> source for *their domains*.**
>
> The Bank of Israel publishes "Supervised Banking Corporations and Merchant
> Acquirers", which lists every supervised entity with its reporting symbol:
> 11 Israeli banks, 4 foreign banks, 1 joint-services company and 7 merchant
> acquirers. The list is authoritative and complete for regulatory status.
> **It contains no hyperlinks and no website addresses for any listed entity**,
> and carries no "last updated" date and no downloadable file.
> Retrieved 2026-11-24 from
> <https://www.boi.org.il/en/economic-roles/supervision-and-regulation/list_supervised>

So the regulator tells us, authoritatively, that "Bank Leumi Le-Israel Ltd."
is a licensed bank with reporting symbol 10001. It does not tell us that
`bankleumi.co.il` is theirs. Nothing in `.il` fills that gap either:

> **VERIFIED (M1, research.md §2)** — `.il` has no RDAP service, so there is no
> machine-readable registration record to consult for a `.co.il` domain.

This is the gap the registry exists to close, and it cannot be closed by
fetching one file. It has to be closed **per organisation, by hand, with
recorded evidence** — which is why §3 is a procedure rather than a download.

A related trap, already present in our own repository: the M1 LEGITIMATE corpus
contains `https://www.bankleumi.co.il/` and
`https://www.tel-aviv.gov.il/Residents/Pages/Arnona.aspx`. Those are test
fixtures asserting *"no indicator should fire"*. **They are not verified
ownership claims and must not be promoted into the registry as if they were.**
The registry starts empty and is filled only by §3.

### 1.1 The one place ownership *is* self-proving

> **VERIFIED** — ISOC-IL Registration Rules, Version 1.9, last updated
> February 2022, retrieved 2026-11-24 from
> <https://www.internic.co.il/assets/pdf/ISOC-IL_Registration_Rules_v1.9_ENGLISH.pdf>
> (text extracted locally; the published PDF stores its text in compressed
> streams that ordinary fetchers cannot read).

§4.1: within `.il`, names are allocated at the **third** level under a limited
set of second-level domains, in the form `<3LD>.<SLD>.IL`. There is no open
second level — `example.il` cannot be registered.

§4.2 — **open to any person or legal entity**:

| Zone | Rule text |
|---|---|
| `co.il` | "primarily intended for entities operating for-profit" |
| `org.il` | "primarily intended for non-profit entities" |

§4.3 — **restricted; allocated to the following entities only**:

| Zone | Who may hold it | Authorising body |
|---|---|---|
| `net.il` | Internet Service Providers holding a valid licence | Israeli Ministry of Communications |
| `ac.il` | Recognised institutions of higher education | Council for Higher Education (MALAG); "only Domain Names authorized by MALAG will be allocated" |
| `gov.il` | "Governmental entities of the State of Israel" | Governmental Internet Committee |
| `idf.il` | IDF entities | IDF Central Computing Facility (MAMRAM) |
| `k12.il` | Kindergartens and schools, as classified by the Ministry of Education; allocated at the **fourth** level as `<institution>.<town>.K12.IL` | Israeli Ministry of Education |
| `muni.il` | Municipal and local authorities, per the Central Bureau of Statistics' official "List of Settlements" | ISOC-IL / CBS list |

**This is the strongest evidence available to this product, and it is free.**
A phishing operator cannot obtain a `gov.il` name, because allocation is
gated by a government committee. So "is this host under `gov.il`?" is a
*policy-backed* ownership question answerable offline, with a citation, for
every government service at once — no per-brand registry entry required.

Two independent official sources corroborate that this is exactly the check
Israeli bodies themselves tell the public to perform:

- **VERIFIED** — the National Insurance Institute (Bituach Leumi) states that
  an address which does not end in `GOV.IL` signals a message that is not from
  it. <https://www.btl.gov.il/English%20Homepage/About/News/Pages/HodatAzhara.aspx>
- **UNVERIFIED (news report)** — the National Digital Agency advised the public
  to reach government services by typing `www.gov.il` or `my.gov.il` directly,
  during a campaign of lookalike government domains that the National Cyber
  Directorate said it had only partly taken down.
  <https://jpost.com/israel-news/crime-in-israel/article-755916>

And our existing vendored data already covers it:

> **VERIFIED locally** — the vendored Public Suffix List contains exactly these
> nine `.il` rules and no others: `il`, `ac.il`, `co.il`, `gov.il`, `idf.il`,
> `k12.il`, `muni.il`, `net.il`, `org.il`.

Those are precisely ISOC-IL's eight SLDs plus the TLD. **The PSL and the
registration rules agree exactly**, so the restricted-zone logic needs no new
data file — only an 8-row policy table with one citation. Note that `health.il`
appears in neither; I had assumed it existed and was wrong, which is the
general case for this milestone.

### 1.2 A second free, citable signal: Hebrew `.il` names are frozen

> **VERIFIED** — ISOC-IL rules §2: *"On May 19, 2020, ISOC-IL has suspended the
> possibility to register Hebrew Domain Names … in the Registry"*. Names
> registered before that date continue to be managed unchanged.

And §5.3 constrains their syntax exactly:

> A Hebrew Domain Name may contain **only** Hebrew letters alef–tav including
> final forms (**U+05D0–U+05EA**), digits 0–9 (U+0030–U+0039), and
> hyphen-minus (U+002D). It must not start with a digit, must not begin or end
> with a hyphen, and is at most 63 characters in A-label form.

Consequences, both deterministic and offline:

1. A Hebrew-script `.il` label containing any character outside
   U+05D0–U+05EA, digits and hyphen — niqqud, a Hebrew *point*, a
   presentation-form ligature, a look-alike from another script — **cannot be a
   valid `.il` registration**. That is a precise, citable, zero-threshold rule.
2. New Hebrew `.il` registrations have been impossible since 2020-05-20, which
   bounds the legitimate population.

This is a better-than-heuristic signal for exactly the audience this product
serves, and I did not expect to find it. It belongs in M2.

### 1.3 Evidence types for the per-organisation work

**DESIGN.** For brands whose ownership is *not* self-proving (every bank,
every delivery company, every private payment brand), the registry requires
**at least two independent evidence items per authoritative domain**, each
recorded with a URL and a retrieval date. Permitted types, strongest first:

| Type | What it proves | Strength / caveat |
|---|---|---|
| `restricted_zone_membership` | The domain is under a zone only that class of body may hold | **Strongest.** Policy-backed, self-proving, no staleness. Government, IDF, academia, municipalities |
| `regulator_publication` | A regulator's own document names the entity *and* its address | Strong where it exists. **BOI's supervised list does not carry addresses**, so this is unavailable for banks from that page |
| `organisation_primary_publication` | The organisation's own canonical publication (printed statement, official app, signed email domain) names the address | Strong, but circular if taken from the site being verified — must come from a channel the attacker does not control |
| `official_app_listing` | The organisation's app in Google Play / App Store, whose developer-website field the store verified | Good independent corroboration; store identity checks are real but not a legal ownership record |
| `certificate_transparency_ov` | An OV/EV certificate for the domain whose Subject `O=` is the legally validated organisation name, publicly logged | Useful corroboration. **Caveats, VERIFIED:** CAs may choose not to log OV certificates, so absence proves nothing; and `O=` records what the CA validated at issuance, not current control. Never sufficient alone |

**Rule: no single type is sufficient, and `restricted_zone_membership` is the
only type that does not expire.** Everything else carries `reviewDueOn`.

A deliberate consequence: **organisations we cannot verify twice are simply
absent from the registry.** Absence then emits a `limitation`, never silence
(§5). I would rather ship 10 verified brands and an honest coverage statement
than 60 brands of which 15 are guesses.

---

## 2. What the detection techniques can and cannot do

### 2.1 Unicode confusables — and a hard limit on gap 3

> **VERIFIED** — the current UTS #39 security data is **version 18.0.0**, dated
> 2026-08-06, published at
> <https://www.unicode.org/Public/security/latest/> (the numbered directories
> stop at 16.0.0; there is no 17.0.0 directory). Files: `confusables.txt`,
> `intentional.txt`. Copyright © 2026 Unicode, Inc.; terms of use at
> <https://www.unicode.org/terms_of_use.html>. Retrieved 2026-11-24.

Line format, **VERIFIED** verbatim:

```
05AD ;	0596 ;	MA	# ( ֭ → ֖ ) HEBREW ACCENT DEHI → HEBREW ACCENT TIPEHA
2A74 ;	003A 003A 003D ;	MA	#* ( ⩴ → ::= ) DOUBLE COLON EQUAL → COLON, COLON, EQUALS SIGN
```

So a **target** may be several code points, but the **source** side is a single
code point in every line read. That produces a finding that directly bears on
the owner's third known gap:

> **VERIFIED (in the portion read) — UTS-39 confusables does NOT map `m` to
> `rn`.** U+006D is not related to U+0072 U+006E in either file. The only
> `rn`-adjacent entry found is U+24A8, the *parenthesized* letter m, mapping to
> `(rn)`. `intentional.txt` maps `m` only to U+217F (SMALL ROMAN NUMERAL ONE
> THOUSAND).

This is structural, not an oversight: UTS-39's skeleton transform substitutes
*per source character*, so a two-glyph-for-one-glyph visual trick (`rn`→`m`,
`vv`→`w`, `cl`→`d`) is outside its model.

**Therefore `bankleurni.co.il` — the owner's gap 3 — is not closed by vendoring
UTS-39.** It needs either edit distance (Damerau-Levenshtein `bankleumi` ↔
`bankleurni` = 2) or a small explicit digraph table. §4.4 argues for the table.

**UNVERIFIED and must be confirmed at vendoring time:** the exact line count,
byte size, proportion of multi-code-point targets, and the m/rn absence across
the *whole* file (only ~40 KB of 682 KB was read verbatim; the rest was a
summary I am not willing to treat as fact). A `grep` at vendoring time settles
all of it — recorded as an explicit task.

**Licence:** the Unicode Terms of Use must be read and confirmed to permit
redistribution before vendoring, and the file's notice preserved, exactly as
done for the PSL's MPL-2.0 header. **UNVERIFIED** — I have not read the terms
page. (The Unicode licence is widely treated as permissive, but "widely
treated as" is not a licence review.)

### 2.2 Edit distance: the published false-positive rates

Two independent results bear directly on requirement 7 (never malicious merely
for resembling a brand):

- **UNVERIFIED (academic, abstract-level)** — the *Squatspotting* study
  generated candidates at Damerau-Levenshtein distance 1 and then had to
  classify intent, because the candidate set contained roughly **230,000
  legitimate services**. <https://par.nsf.gov//servlets/purl/10625084>
- **UNVERIFIED (academic)** — *ConfuGuard* reports reducing a typosquatting
  false-positive rate from **77% to 13%** using metadata signals, in package
  registries. <https://arxiv.org/html/2502.20528v2>

Read conservatively — different domain, package names not hostnames — they
still support one conclusion firmly: **distance-based similarity, used alone,
is predominantly false positives.** It cannot be an indicator by itself. In
this design it is only ever a *candidate generator* whose output must then
survive every guard in §4.5.

No source was found on how thresholds should scale for short labels; §4.5 G4
is therefore **DESIGN**, chosen conservatively.

---

## 3. The brand registry

### 3.1 Format (DESIGN)

Mirrors the PSL pattern that already works: a reviewable source file, a build
script, and a generated TypeScript module carrying version and digest, so the
engine imports data with no parsing at runtime.

```
src/url/data/brands/
  brands.source.json        ← the reviewed artifact; one object per brand
  CORRECTIONS.md            ← append-only log (§3.4)
  README.md                 ← provenance, procedure, governance
  brand_registry.ts         ← GENERATED. Do not edit.
```

```ts
interface BrandEntry {
  readonly id: string;                    // 'bank-leumi' — stable, never reused
  readonly sector: 'bank' | 'payment' | 'government' | 'delivery'
                 | 'telecom' | 'global_tech';
  readonly displayName: { readonly he: string; readonly en: string;
                          readonly ar?: string };

  /// Registrable domains ONLY (never hosts, never paths). Every domain here
  /// must carry >= 2 evidence items.
  readonly authoritativeDomains: readonly string[];

  /// The tokens that make this brand identifiable. A token here must NOT be a
  /// generic word (§4.5 G3): 'leumi', not 'bank'.
  readonly distinctiveTokens: readonly string[];

  /// Spellings as users see them, per script. Used for alias matching only.
  readonly aliases: { readonly he: readonly string[];
                      readonly ar: readonly string[];
                      readonly en: readonly string[] };

  readonly evidence: readonly DomainEvidence[];
  readonly confidence: 'verified' | 'provisional';
  readonly verifiedOn: string;            // ISO 8601 date
  readonly reviewDueOn: string;           // ISO 8601 date
}

interface DomainEvidence {
  readonly domain: string;
  readonly type: 'restricted_zone_membership' | 'regulator_publication'
               | 'organisation_primary_publication' | 'official_app_listing'
               | 'certificate_transparency_ov';
  readonly sourceUrl: string;
  readonly retrievedOn: string;
  readonly note: string;                  // what the source actually said
}
```

The generated module additionally exports `BRAND_REGISTRY_VERSION`,
`BRAND_REGISTRY_DIGEST` and `BRAND_ENTRY_COUNT`, and a build-time check
**fails** if any entry has fewer than two evidence items for any listed domain,
if a `distinctiveTokens` value appears in the generic-token stoplist, or if
`reviewDueOn` precedes `verifiedOn`. Bad data should break the build, not
surface as a wrong accusation.

### 3.2 Initial scope (DESIGN — contents to be filled only by §3.3)

Requirement 3 says start small and verified. I propose **10–15 entries**,
chosen for impersonation frequency against Hebrew-speaking users:

| Sector | Count | Why | Verification route |
|---|---|---|---|
| Government | 1 composite (`gov.il` and the restricted zones) | The most-impersonated Israeli target per §1.1 | `restricted_zone_membership` — self-proving, no staleness |
| Banks | 4–5, drawn **only** from the BOI supervised list | Highest-value credential target | Two independent items each; **BOI gives the name, not the domain** |
| Payment / acquirers | 2–3, from the BOI acquirer list | Card-fraud lures | As above |
| Delivery | 2–3 | The dominant Israeli SMS-scam pretext ("a parcel is waiting") | As above |
| Global tech | 3–4 | Apple/Microsoft/Google/PayPal credential phishing is common in Hebrew — **and gap 1 (`аррӏе.com`) cannot close without `apple.com` in the registry** | Easiest to verify robustly |

Note the last row: the owner's gap 1 is a homograph of a *global* brand, so an
Israeli-only registry provably cannot close it. Including a few global brands
is required by requirement 11, not a scope creep.

Delivery is deliberately the least-populated tier despite being the most
common pretext, because it is where verification is hardest: the ecosystem is
a long tail of private couriers, and misattributing a courier's domain is a
live false-accusation risk against a small business.

### 3.3 The verification procedure (DESIGN)

Per candidate domain, before it may enter the registry:

1. **Establish the organisation** from a regulator or official register, not
   from a search engine. Record the citation. For banks this is the BOI
   supervised list; for government, the restricted-zone rules.
2. **Collect two independent evidence items** of distinct `type` from §1.3,
   recording `sourceUrl`, `retrievedOn` and what the source actually said. Two
   items of the *same* type do not count.
3. **Reject circular evidence.** A domain may not be evidence for itself: "the
   site says it is the bank" proves nothing about the site.
4. **Enumerate the brand's *other* owned domains in the same pass.** This is
   the single largest false-positive source (§4.6 FP-1): a bank that owns both
   a short and a long form, and a separate `.com`, will have its own real
   domains flagged as impersonations of itself if only one is listed.
5. **Record a negative check.** Note any *genuinely distinct* organisation with
   a similar name, so it can be added to the exclusion list rather than
   discovered later as a false positive.
6. **Second-pass review** by a different person than the collector, recorded
   with a date. Unreviewed entries are `provisional` and — **DESIGN decision** —
   may produce `attribution` but **may not produce any `suspicious_indicator`**.
   A guess must never be able to accuse anyone.

### 3.4 Maintenance and correction (DESIGN)

- **Staleness is visible, not silent.** `reviewDueOn` is checked at runtime
  against the engine's clock; past-due entries emit `brand_registry_stale`
  (`limitation`) alongside their findings. A stale registry degrades to a
  stated gap, never to a confident wrong answer.
- **Corrections are append-only.** `CORRECTIONS.md` records date, entry id,
  what was wrong, who reported it, the evidence, and the resulting version.
  Nothing is quietly edited: a wrong accusation is a safety incident and should
  leave a trace.
- **A documented route for the accused.** A brand owner disputing an entry must
  have somewhere to write. This needs a product decision (a contact address)
  and is flagged as a **blocker for any public release**, not for M2 code.
- Every registry change bumps `BRAND_REGISTRY_VERSION`, which appears in every
  `sourceVersion` the registry emits — so an old finding stays traceable to the
  data that produced it, exactly as for the PSL.

---

## 4. Matching architecture

### 4.1 Where it sits

M1's `evidenceFor(url, rawHostRegion)` already receives the canonicalised
`NormalisedUrl` plus the host as written. Brand matching is a new module,
`src/url/brand.ts`, called from the same place and returning `UrlEvidence[]`.

**Requirement 9 — M1 contract impact, additive only:**

| Change | Kind |
|---|---|
| New `EvidenceCode` members | Additive union extension |
| New `EvidenceSource`: `brand_registry`, `unicode_confusables`, `il_zone_policy` | Additive |
| `attribution` becomes producible | **No type change** — M1 already defines the kind and documents it as reserved |
| `analyseUrlsInText(text, options?)` gains an optional registry override for tests | Backward-compatible; the default stays the vendored registry |
| `UrlAnalysis` / `MessageUrlAnalysis` shape | **Unchanged** |
| Still no risk score, no `verified_malicious`, no network | Unchanged |

**Two existing tests must change, deliberately and visibly:**

1. `corpus.test.ts` → *"rule 2: nothing in M1 can assert a URL is malicious"*
   currently also asserts `kind !== 'attribution'`. M2 makes attribution
   reachable. The `verified_malicious` half of that assertion **must stay**.
2. The `EXPECTED_KIND` code→kind table gains one row per new code, and its
   reachability check will fail until each new code is exercised by the corpus
   — which is the intended pressure.

The three `todo` gap tests in `corpus.test.ts` are the acceptance test for this
milestone. They start passing; nothing gets deleted.

### 4.2 Stage 0 — exact attribution

If the candidate's registrable domain is in `authoritativeDomains`:

- emit `brand_domain_attribution`, kind **`attribution`**, and **stop**. No
  impersonation rule may run against a brand's own domain.
- `basis` states, per requirement 5: *"`<domain>` is a published domain of
  `<brand>`, per `<evidence types>` recorded `<date>`. **This identifies who
  the domain belongs to. It is not a statement that this URL, or the page it
  opens, is safe** — a legitimate domain can serve a compromised or malicious
  page, and no reputation source was consulted."*

This is requirement 5 enforced in the type system and in the sentence: the kind
is `attribution`, there is no `verified_benign` kind to misuse (M1 removed it on
purpose), and the text refuses the inference out loud.

### 4.3 Stage 1 — confusable skeleton (closes gap 1)

Compute the UTS-39 skeleton of the registrable **label** (the label left of the
public suffix) and compare against the precomputed skeletons of every
authoritative domain's label.

- `аррӏе.com` → skeleton `apple` → matches `apple.com`'s label skeleton;
  registrable domain `аррӏе.com` ∉ `authoritativeDomains` → **indicator**.
- Zero tunable thresholds: skeleton equality is exact. This is why it is the
  first detection rule and the only one in the smallest milestone.
- Skeletons are computed **at build time** for the registry side, so runtime
  work is one skeleton computation plus a hash lookup — O(label length).

### 4.4 Stage 2 (deferred to M2b) — tokens and digraphs

- **Combosquat (gap 2):** split the registrable label on `-`, `_` and digit
  boundaries → `bank-leumi-secure` → `[bank, leumi, secure]`. Match against
  `distinctiveTokens`, requiring at least one *distinctive* token or a complete
  multi-token alias. `leumi` is distinctive; `bank` alone is not (G3).
- **Visual digraphs (gap 3):** a small, explicit, separately versioned table —
  `rn`→`m`, `vv`→`w`, `cl`→`d`, `nn`→`m` — applied **after** the UTS-39
  skeleton. `bankleurni` → `bankleumi` → exact match.

  **DESIGN rationale:** this is preferable to allowing general
  Damerau-Levenshtein distance 2, which on a 9-character label admits an
  enormous neighbourhood (and §2.2's published FP rates are for distance *1*).
  The digraph table encodes the specific visual confusions that actually occur,
  each with a written rationale, and turns a distance-2 case into a distance-0
  match. Precision instead of a tuned threshold.
- Edit distance ≤1, if adopted at all, stays a *candidate generator* behind all
  guards, and arrives only once the legitimate corpus is large enough to
  measure its false-positive rate. Per M1 correction 4, it is not adopted on
  the strength of an argument.

### 4.5 Guards — applied before any indicator may be emitted

This is where the milestone is won or lost (requirements 6 and 7).

| ID | Guard | Rationale |
|---|---|---|
| **G1** | Registrable domain ∈ `authoritativeDomains` → `attribution`, stop | A brand's own domain can never impersonate the brand |
| **G2** | Registrable domain ∈ infrastructure allowlist → downgrade to `observation` (`brand_resemblance_known_infrastructure`) | Requirement 6: CDNs, auth providers, hosting, tracking and app stores legitimately carry brand names in subdomains |
| **G3** | A match on a generic token alone is **never** an indicator | `bank`, `post`, `mail`, `secure`, `login`, `israel`, `pay`, `card`, `service`, `app`, `my`, `online`. Without this, "post" matches `postman.com`; see FP-2 |
| **G4** | Skeleton and digraph matching require label length ≥ 5; token matching requires token length ≥ 4 | On a 3-character label almost everything is a near match. **DESIGN** — no research found on short-label thresholds, so chosen conservatively |
| **G5** | Host under a **restricted** `.il` zone (`gov.il`, `idf.il`, `ac.il`, `k12.il`, `muni.il`, `net.il`) → brand-resemblance indicators suppressed | §1.1: only the authorised class of body can hold these, so impersonation there is not possible. Policy-backed, citable |
| **G6** | `confidence: 'provisional'` entries may emit `attribution` but **never** an indicator | §3.3(6): an unreviewed guess must not be able to accuse |
| **G7** | Brand in an exclusion pair → no indicator | Genuinely distinct organisations with similar names (§3.3(5)) |
| **G8** | Every indicator carries `brand_registry` + `BRAND_REGISTRY_VERSION`, and past-due entries also emit `brand_registry_stale` | Requirement 8: provenance and uncertainty travel with the finding |

**The infrastructure allowlist (G2) needs no large data file.** M1 already
proved why: providers that list themselves in the PSL are resolved correctly
with no special case — `www.example.com.cdn.cloudflare.net` has registrable
domain `com.cdn.cloudflare.net`, so nothing is "embedded" at all. G2 therefore
only needs a small curated list for providers *not* in the PSL, each entry
carrying its own provenance note.

### 4.6 False positives I expect, and what stops each

| # | Shape | Why it is legitimate | Guard |
|---|---|---|---|
| **FP-1** | A brand's own second domain, or its `.com` alongside its `.co.il` | Banks routinely hold several | G1 — **only if §3.3(4) enumerated them.** The top risk, and it is a *data* risk, not an algorithm risk |
| **FP-2** | `postman.com`, `postgresql.org`, `wordpress.com` vs a delivery brand aliased "post" | "post" is an English word | G3 + G4. **This is why `distinctiveTokens` excludes generic words by build-time check, not by reviewer discipline** |
| **FP-3** | `login.microsoftonline.com` as a bank's real SSO; `*.cloudfront.net`; marketing-mail trackers | Legitimate third-party infrastructure | G2 |
| **FP-4** | `tel-aviv.gov.il` — a municipality under `gov.il`, not `muni.il` | **VERIFIED from our own corpus.** My assumption that municipalities live under `muni.il` is wrong | G5, which covers both zones. A caution against deriving rules from a zone's *name* |
| **FP-5** | Short labels: `max.co.il` vs `mx.co.il` | Distance 1 on a 3-char label is meaningless | G4 |
| **FP-6** | A genuinely separate company with a similar name | Both are real businesses | G7 + §3.3(5) |
| **FP-7** | A Hebrew or Arabic single-script domain | M1 already settled this: single-script is normal and never flagged | Unchanged from M1 `script.ts` |
| **FP-8** | A brand name in the *path*: `https://blog.example.com/why-bank-leumi-is-slow` | Paths are editorial content | Brand matching reads **host labels only**. M1's privacy design already forbids the path reaching any rule |

---

## 5. Evidence classifications (DESIGN)

Requirement 5 and 7 are enforced by which kind each code is allowed to carry —
and by M1's existing `EXPECTED_KIND` table test, which makes drift fail loudly.

| Code | Kind | Meaning |
|---|---|---|
| `brand_domain_attribution` | `attribution` | This registrable domain is published as the brand's, per named sources. **Ownership, not safety** |
| `brand_confusable_host` | `suspicious_indicator` | Host's skeleton equals a brand's, but the registrable domain is not the brand's |
| `brand_name_in_subdomain_only` | `suspicious_indicator` | A brand's distinctive token appears in the subdomain while the registrable domain belongs to someone else — the §4 complement to M1's PSL-only `embedded_domain_in_subdomain` |
| `restricted_zone_mismatch` | `suspicious_indicator` | Resembles a brand whose authoritative domain is in a restricted `.il` zone, while not being in that zone |
| `invalid_hebrew_il_label` | `suspicious_indicator` | A Hebrew-script `.il` label using characters ISOC-IL §5.3 forbids, so it cannot be a valid registration |
| `brand_token_in_nonbrand_domain` | `suspicious_indicator` | *(M2b)* Combosquat |
| `brand_typosquat_host` | `suspicious_indicator` | *(M2b)* Digraph/edit-distance match |
| `brand_resemblance_known_infrastructure` | `observation` | Resembles a brand, but the registrable domain is known legitimate infrastructure (G2) |
| `brand_registry_coverage` | `limitation` | **Emitted whenever no brand matched.** The registry holds N brands; silence means "not in our list", not "not impersonating anyone" |
| `brand_registry_stale` | `limitation` | The matching entry is past `reviewDueOn` |

**Requirement 7 is structural, not advisory:** no code above is
`verified_malicious`, M2 integrates no feed, and the M1 test asserting that
nothing can produce `verified_malicious` stays in force unchanged. Per M1
correction 4 there is still **no risk score** — M2 adds evidence, not verdicts.

`brand_registry_coverage` is the direct descendant of M1's
`no_evidence_found`: absence of a brand match is stated, because an empty
result reads as "checked and fine" to whoever sees it next.

---

## 6. Acceptance criteria (DESIGN)

Carrying forward M1's wording discipline: **every rate below is measured
against a fixed corpus only.** It is a regression ratchet, not a measurement of
real-world accuracy, and nothing here licenses a claim about detection rates on
live phishing.

| ID | Criterion |
|---|---|
| **AC-M2-1** | **Gap 1 closed:** `https://аррӏе.com/login` yields `brand_confusable_host`. The existing `todo` test passes with nothing deleted |
| **AC-M2-2** | **Gap 2 closed** *(M2b)*: `https://bank-leumi-secure.xyz/login` yields `brand_token_in_nonbrand_domain` |
| **AC-M2-3** | **Gap 3 closed** *(M2b)*: `https://bankleurni.co.il/` yields `brand_typosquat_host` |
| **AC-M2-4** | **Zero false positives on the whole M1 LEGITIMATE corpus, unchanged.** M2 may add `attribution` and `limitation` items but must add **no** indicator to any of the 14 existing cases. This is the hardest and most important criterion |
| **AC-M2-5** | Zero indicators across a new LEGITIMATE-BRAND corpus (§7.2): brand-owned alternates, third-party infrastructure, generic-word collisions, short labels |
| **AC-M2-6** | Every registry entry has ≥2 independent evidence items of distinct types, each with `sourceUrl` and `retrievedOn`; **asserted by test, and by the build** |
| **AC-M2-7** | No `attribution` text asserts safety: every `basis` for an attribution contains the explicit "not a statement that the link is safe" clause (regex-asserted, as M1 does for `no_evidence_found`) |
| **AC-M2-8** | Zero network, re-asserted with globals sabotaged and by static scan, in Node **and** in workerd |
| **AC-M2-9** | No path, query, fragment or userinfo in any output — M1's privacy assertions extended over the new codes |
| **AC-M2-10** | `provisional` entries emit no indicator (G6), asserted directly |
| **AC-M2-11** | Workers Free budget respected: engine-only p95 measured **in workerd**, reported against the 10 ms CPU limit, with the bundle-size delta from the vendored confusables data stated |
| **AC-M2-12** | Every new code keeps its designed kind, via M1's existing `EXPECTED_KIND` table, including the reachability check |
| **AC-M2-13** | Determinism unchanged: same input, same output |

---

## 7. Test corpora (DESIGN)

Extending M1's existing lists rather than creating parallel ones.

### 7.1 Adversarial additions

| Language | Case | Expected |
|---|---|---|
| en | `https://аррӏе.com/login` (all-Cyrillic) | `brand_confusable_host` |
| he | `כניסה https://bank-leumi-secure.xyz/login` | `brand_token_in_nonbrand_domain` (M2b) |
| he | `עדכון https://bankleurni.co.il/` | `brand_typosquat_host` (M2b) |
| he | A government-service lure on a non-`gov.il` registrable domain | `restricted_zone_mismatch` |
| he | A Hebrew-script `.il` label containing niqqud or a presentation form | `invalid_hebrew_il_label` |
| ar | An Arabic-language message carrying a Latin confusable of a bank | `brand_confusable_host` |
| ar | Arabic message, brand token in subdomain of an unrelated registrable domain | `brand_name_in_subdomain_only` |
| he | Mixed RTL/LTR message where the brand token sits in the subdomain | `brand_name_in_subdomain_only` |

### 7.2 New LEGITIMATE-BRAND corpus — the one that must stay silent

Every entry must produce **zero indicators**:

1. Each registry brand's own authoritative domain → expect `attribution`.
2. Each brand's *other* verified owned domains (FP-1).
3. A real third-party SSO host carrying a brand name (FP-3).
4. A generic-word collision: a real company whose name contains a brand's
   generic alias (FP-2).
5. `tel-aviv.gov.il` — municipality under `gov.il` (FP-4, G5).
6. A short-label domain one edit from a registry brand (FP-5).
7. A genuinely distinct organisation with a similar name (FP-6).
8. A Hebrew single-script domain and an Arabic single-script domain (FP-7).
9. A brand name in the **path** of an unrelated site (FP-8).
10. A `provisional` entry's lookalike → must yield no indicator (G6/AC-M2-10).

### 7.3 Adversarial tests on the registry itself

- A registry entry with one evidence item → build fails.
- A `distinctiveTokens` entry that is a generic word → build fails.
- A past-due `reviewDueOn` → `brand_registry_stale` emitted.
- A brand whose authoritative domain is *also* on the infrastructure allowlist
  → G1 wins over G2, asserted.

---

## 8. The smallest useful M2

**Proposal: split M2 into M2a and M2b, and implement only M2a next.**

### M2a — registry foundation, attribution, confusables, `.il` zone policy

| In | Out |
|---|---|
| Registry format, build script, generated module with version + digest + build-time validation | Combosquat tokenisation |
| 10–15 entries verified per §3.3, with `CORRECTIONS.md` and `README.md` | Visual digraphs / edit distance |
| Stage 0 exact attribution (requirement 5 wording enforced by test) | Risk scoring (still deferred) |
| Stage 1 UTS-39 confusable skeletons — **closes gap 1** | Any network, feed or LLM |
| `.il` restricted-zone guard G5 and `restricted_zone_mismatch` | Flutter presentation (M4) |
| Hebrew-label validity from ISOC-IL §5.3 | Public API wiring (M3) |
| Guards G1–G8, infrastructure allowlist | |
| `brand_registry_coverage` + `brand_registry_stale` | |
| AC-M2-1, 4–13; corpora §7.1 (partial), §7.2, §7.3 | AC-M2-2, AC-M2-3 |

**Why this is the right cut:**

1. **It closes a real gap (gap 1) with zero tunable parameters.** Skeleton
   equality is exact; there is no threshold to argue about and no FP rate to
   calibrate. The two deferred techniques both have tunable thresholds and
   published FP rates of 13–77% (§2.2), so they should not ship in the same
   step as the data model they depend on.
2. **It front-loads the irreversible work.** The registry's provenance,
   two-source rule, review and correction procedure are the parts that are
   expensive to retrofit and dangerous to get wrong. Better reviewed alone.
3. **It delivers product value immediately** even before the deferred
   detectors: `attribution` lets the report say *"this is Bank Leumi's
   published domain, per these sources — which is not a safety claim"*, and the
   `.il` zone rules cover government impersonation, the most-impersonated
   Israeli target, from a citation rather than a heuristic.
4. **AC-M2-4 is the real test of the design** — adding brand data must not
   break a single one of M1's 14 legitimate cases. Proving that with one
   matching technique in play is a clean experiment; proving it with three at
   once is not.

M2b then adds tokenisation and digraphs against a legitimate corpus that M2a
has already grown, which is the only honest way to measure whether they cost
false positives.

---

## 9. Open questions for the owner

| # | Question | Why it needs you, not me |
|---|---|---|
| **Q6** | Which 4–5 banks, 2–3 acquirers and 2–3 delivery companies should be in the first registry? | Picking targets is a product call; I will not quietly choose which companies this product makes claims about |
| **Q7** | Who performs the §3.3(6) second-pass review? With one person, `provisional` (and G6's no-accusation rule) becomes the normal state rather than the exception | Governance, and it changes what M2a can detect |
| **Q8** | What contact route do we publish for a brand owner disputing an entry? I treat this as a **public-release blocker**, not an M2 blocker | Legal/product, and it needs a real mailbox |
| **Q9** | Confirm: include 3–4 global brands (Apple/Microsoft/Google/PayPal)? **Gap 1 cannot close without `apple.com`** | Requirement 3 says "Israeli", requirement 11 says "close the three gaps"; these conflict and you own the trade-off |
| **Q10** | Is the Unicode Terms of Use acceptable for vendoring `confusables.txt`, subject to my reading it first? Also: add the `THIRD_PARTY_NOTICES.md` still outstanding from M1 | Licensing |

---

## 10. Tasks this would create (not yet added to `tasks.md`)

Held back pending approval, so `tasks.md` keeps describing only approved work.

```
M2a
 T345  Read and record the Unicode Terms of Use; confirm redistribution is permitted
 T346  Vendor confusables.txt 18.0.0 + intentional.txt with notices; record digest
 T347  CONFIRM BY LOCAL GREP: m↛rn, single-code-point sources, line count, byte size
 T348  Implement the UTS-39 skeleton transform; test against the file's own data
 T349  Define the registry schema + build script with validating build
 T350  Write data/brands/README.md: provenance, two-source rule, review, correction
 T351  Verify and record entries per §3.3 (one task per sector; Q6 gates it)
 T352  Implement Stage 0 attribution with the mandatory "not a safety claim" clause
 T353  Implement Stage 1 skeleton matching (closes gap 1)
 T354  Implement the .il restricted-zone guard G5 + restricted_zone_mismatch
 T355  Implement ISOC-IL §5.3 Hebrew label validation
 T356  Implement guards G1-G8 and the infrastructure allowlist with provenance
 T357  brand_registry_coverage + brand_registry_stale
 T358  Extend EXPECTED_KIND; update the two M1 tests named in §4.1
 T359  Build the LEGITIMATE-BRAND corpus (§7.2) and the registry tests (§7.3)
 T360  Re-run AC-M2-4 against the untouched M1 legitimate corpus
 T361  workerd runtime + perf re-measurement; report bundle-size delta
M2b
 T362  Combosquat tokenisation (gap 2)
 T363  Visual digraph table (gap 3)
 T364  Measure the FP cost of each against the grown legitimate corpus
```

---

## 11. Summary of what this research changed

Four findings that altered the design, all of which contradicted an
expectation I started with:

1. **The regulator's list has no domains.** The authoritative source for which
   Israeli banks exist cannot tell us their websites, so the registry is a
   hand-verified artifact with a procedure, not a generated one.
2. **`.il` restricted zones are stronger evidence than any brand list, and are
   already in our vendored PSL.** Government impersonation detection comes from
   a citation and an 8-row table, not from matching heuristics.
3. **UTS-39 does not model `rn`→`m`**, so the owner's gap 3 is not closed by
   vendoring Unicode data. It needs an explicit digraph table — which is also
   more precise than the distance-2 matching it replaces.
4. **Hebrew `.il` registration has been suspended since 2020-05-19 and its
   character set is exactly U+05D0–U+05EA plus digits and hyphen**, giving a
   deterministic validity rule for the product's primary language that I did
   not know existed.

And one correction to my own assumptions, found in our own test corpus: Tel
Aviv's municipal site is under `gov.il`, not `muni.il`. Rules must come from
the registration policy, never from what a zone is named.
