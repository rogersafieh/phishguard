# Research: 003 — Real URL and Domain Verification

**Branch:** `003-url-verification` (from `ca2c8b8`)
**Status:** Phase 0 research. No spec, plan or tasks yet — awaiting owner approval of
the architecture below.
**Traces to:** FR-07 (+ its footnote), FR-08, FR-09, NFR-12, NFR-13, US-01, S03
**Constitution:** v2.1.0 — Principles II, III, IV, VI, VII

---

## 0. What the existing documents already decide

Read before proposing anything. Three constraints are binding and shape everything
below.

### FR-07 and its footnote (PRD §8, p.6)

> FR-07 — לזהות כתובות בתוך הקלט, להציג את שם המארח בפורמט לא לחיץ ולסמן מאפייני
> מבנה חשודים, **בלי לפתוח קישור או לפענח הפניות ברשת**.

> ב-FR-07 סימן מבני הוא **אינדיקציה בלבד**. דמיון בשם דומיין או כתובת מקוצרת
> **אינם מוכיחים התחזות**; **ללא מקור מאמת לא תוצג קביעה** שהדומיין שייך או אינו
> שייך לארגון מסוים.

Three consequences:

1. **Resolving redirects over the network is currently out of scope by the PRD.**
   Milestones that fetch anything need a PRD amendment, exactly like FR-23 did.
2. The PRD *already* forbids treating a shortened link or a similar name as proof —
   which matches the owner's critical rules 1 and 2. This is not a new policy.
3. **"ללא מקור מאמת" ("without a verifying source") is the licence for this whole
   feature**: an ownership claim becomes permissible the moment there is an
   authoritative source behind it. Building that source is the point of Feature 3.

### Constitution

- **III** — AI output is validated against a fixed schema; anything else is a failure,
  not a report. Adding fields is therefore a *contract change*, not a free action.
- **III** — links from untrusted content are never clickable, anywhere.
- **IV** — four risk levels only; no numeric probability or confidence anywhere.
- **VI** — nothing of the message persists; logs carry `requestId`, duration, code only.

### Existing contract

`risk-report.schema.json` already carries, per URL:

```
UrlFinding { host: string, flags: [shortened|look_alike_domain|unusual_tld|
             punycode|suspicious_subdomain_structure], limits: string[] }
```

Today those flags are **written by the language model**, from the message text alone.
That is the thing this feature replaces: the model is currently both the observer and
the judge, and nothing it says about a domain is verifiable.

---

## 1. Measured defects in the current URL path

Not theory — run against the shipped code and against the WHATWG parser the Worker
uses (`scratchpad/idna_probe.dart`, `idna_probe.mjs`).

| Input | Dart `Uri` (client, `url_extract.dart` today) | WHATWG `URL` (Workers) |
|---|---|---|
| `https://аррӏе.com/login` (Cyrillic) | host = `%D0%B0%D1%80%D1%80%D3%8F%D0%B5.com` | `xn--80ak6aa92e.com` |
| `https://раypal.com` (2 Cyrillic chars) | host = `%D1%80%D0%B0ypal.com` | `xn--ypal-43d9g.com` |
| `https://user:pass@evil.com@bank.co.il/` | **`Uri.tryParse` → null → URL silently dropped** | host = `bank.co.il` |
| `https://bank‮moc.li‬/x` (RLO override) | host keeps `%E2%80%AE` | **throws `Invalid URL`** |
| `http://0x7f.0.0.1/` | — | normalises to `127.0.0.1` |
| `https://example.com\@evil.com/` | — | host = `example.com`, rest becomes path |

**D1 — Unicode hosts are never recognised as homographs.** Dart's `Uri` does not
implement IDNA/UTS-46. It percent-encodes the UTF-8 bytes instead of producing
punycode, so the existing `punycode` flag can never fire for a *real* homograph
attack (only for a URL already written as `xn--`), and the user sees percent-encoded
noise rather than a hostname.

**D2 — The classic double-`@` deceptive URL is dropped entirely.** `Uri.tryParse`
returns null, `extractUrls` skips it, and the report shows **no finding at all** for
a URL that every browser accepts and that renders as `bank.co.il` in the address bar.
A false negative an attacker can trigger deliberately, today.

**D3 — Host normalisation on the client is the wrong place.** `0x7f.0.0.1` →
`127.0.0.1` shows that any security decision taken on a raw string is decided before
the string means what it will mean. Canonicalisation must happen once, server-side,
with the same parser that any later fetch would use.

> **Design consequence:** `UrlFinding.host` must be produced by the server from a
> WHATWG+IDNA canonicalisation, and the client must stop deriving hosts. `hostOf()`
> becomes display-only.

---

## 2. Threat-intelligence providers — the licensing result

| Provider | Free? | Commercial licence? | Does it disclose the URL? | Verdict |
|---|---|---|---|---|
| **Google Safe Browsing v4/v5** | Yes, no cost | **No — "for non-commercial use only (meaning 'not for sale or revenue generating purposes')"** | Update API: no (hash prefixes) | ❌ licence |
| **Google Web Risk** | Trial only | Yes | Update API: no | ⚠️ paid |
| **VirusTotal public API** | 4/min, 500/day | **No — bars use "in commercial products or services"** | Yes, submissions are shared | ❌ licence + privacy |
| **urlscan.io** | Limited | 30-day trial | Yes — "unlisted" ≠ private | ❌ privacy |
| **Cloudflare URL Scanner** | Yes | Yes | **Free/Radar tier: 5,000 *public* scans/month, unlisted quota "none"** | ❌ privacy |
| **OpenPhish community** | Yes | **No — non-commercial** | No (downloaded feed) | ❌ licence |
| **PhishTank** | Yes | Contradictory; registration closed June 2026 | No (downloaded feed) | ❌ unavailable |
| **abuse.ch URLhaus** | Fair-use | **Commercial use "may require a paid subscription"**; auth key required since 2025-06-30 | No (downloaded feed) | ⚠️ licence |

### R1 — There is no provider that is simultaneously free, commercially licensed and privacy-preserving.

Every candidate fails on at least one axis. In particular, **Cloudflare's URL Scanner
cannot be used on the free tier at all**: the limits table gives Free/Radar `5,000`
public scans and `none` unlisted, and a public scan "will appear in the recent scans
list and in search results", with a screenshot. Submitting a user's suspicious URL
there publishes it. That is the owner's rule "do not automatically submit user URLs
to public scanning services", confirmed by the vendor's own table rather than by
assumption.

### R2 — The right shape for a provider, if one is ever added, is the Update API model.

Both Safe Browsing and Web Risk offer it and it is worth copying regardless of
vendor:

- the client downloads **hash prefixes** (4 bytes of SHA-256 over a canonicalised
  URL) and checks locally;
- "If the hash prefix is not present in the local database, then the URL is
  considered safe" — *locally*, with nothing sent;
- only on a local hit does the client send **the 4-byte prefix**, never the URL and
  never the full hash, and the server returns every full hash sharing that prefix.

Google's own claim: "At no point does Google learn about the URLs you are examining."
The honest caveat: on a hit, the prefix *is* sent, so this is strong privacy, not
perfect privacy. **And Google's "considered safe" is Google's wording, not ours** —
see §4.

### R3 — Therefore Milestone 1 contains no third-party provider at all.

Any provider becomes a **pluggable adapter, owner-configured, off by default,
consent-gated, hash-prefix-only**. Nothing in the default build depends on one, which
also satisfies "do not introduce paid services" and "deterministic checks that work
without any paid LLM".

---

## 3. Free, standards-based evidence that *is* usable

These need no commercial licence, disclose nothing (or disclose only a domain, with
consent), and are deterministic.

| Source | What it proves | Cost / licence | Discloses |
|---|---|---|---|
| **Public Suffix List** | The registrable domain (eTLD+1) | MPL-2.0, embeddable; shipped by Java, Qt, PlayStation | nothing (offline) |
| **Curated brand registry** (ours) | *Authoritative* ownership: "`bankleumi.co.il` is Bank Leumi's domain" | ours, versioned in-repo | nothing (offline) |
| **UTS #39 confusables** | Two hostnames are visually confusable | Unicode licence | nothing (offline) |
| **RDAP** (IANA bootstrap, ~1,200 TLDs, published 2026-11-20) | Domain registration date → age | free, standard | the registrable domain, to that registry |
| **DNS over HTTPS** | The host resolves / does not; NS, MX | free | the hostname, to the resolver |

### R4 — `.il` has no RDAP. This is the single biggest technical gap for this product.

The IANA RDAP bootstrap file (`data.iana.org/rdap/dns.json`, publication
`2026-11-20T23:00:03Z`) contains **no entry for `il`**. `com`, `net`, `org`, `xyz`,
`top`, `icu`, `shop` are all present. So domain age — the strongest single
deterministic signal for "this bank domain was registered four days ago" — is
available for gTLDs and **not** for the `.co.il` domains that Israeli phishing most
often imitates.

Fallback: ISOC-IL runs port-43 WHOIS at `whois.isoc.org.il`, whose output carries
`assigned` and `validity` dates. Workers can open raw TCP via `connect()` from
`cloudflare:sockets`, so it is technically reachable — but ISOC-IL's rate limits,
terms, and the new "WHOIS Registration Information Display Policy" effective
2026-09-01 are **unverified**, and a port-43 WHOIS parser is a fragile dependency.
This is an open question for the owner, not a thing to assume (§7, Q3).

---

## 4. The evidence model

The owner's rule — *distinguish verified malicious, suspicious indicators, verified
benign, and unknown* — cannot be expressed by the current `flags` array, which
conflates "I noticed something structural" with "this is bad". Proposed replacement,
additive to the contract:

```jsonc
UrlEvidence {
  "kind":    "verified_malicious" | "suspicious_indicator" |
             "verified_benign"    | "unknown",
  "code":    "brand_in_subdomain",          // stable, enumerated
  "source":  "psl" | "brand_registry" | "confusables" | "rdap" | "dns" |
             "redirect" | "provider",
  "sourceVersion": "psl-2026-11-01",        // auditable
  "basis":   "registrable domain is evil.ru; bank.co.il appears only as a subdomain"
}
```

Four rules bind it, each one answering a stated requirement:

1. **`verified_benign` requires a registry hit, not an absence.** The only way to earn
   it is: the registrable domain *is* an entry in the brand registry, or the host
   resolves to a domain the registry lists as owned by the brand the message claims.
2. **A clean provider lookup yields `unknown`, never `verified_benign`.** Google's
   "considered safe" wording is explicitly *not* adopted. Absence of evidence is
   recorded as absence.
3. **`shortened`, `punycode`, `unusual_tld` and "unfamiliar" can never be
   `verified_malicious` on their own.** `shortened` is not even a
   `suspicious_indicator` by itself — it is a **limitation**: "the destination is not
   visible without opening the link, which we do not do." It changes what we can say,
   not what we think.
4. **Every item carries `source` + `sourceVersion`.** An evidence-based product must
   be able to answer "how do you know?" for every line it prints. This is also what
   makes the adversarial corpus meaningful across versions.

### Deterministic checks (all offline, no LLM, no network)

| Code | Kind | How it is decided |
|---|---|---|
| `official_domain` | verified_benign | eTLD+1 is an exact brand-registry entry |
| `brand_in_subdomain` | suspicious_indicator | brand token present, but eTLD+1 is not the brand's (`bank.co.il.evil.ru`) |
| `confusable_with_brand` | suspicious_indicator | UTS-39 skeleton of eTLD+1 collides with a registry entry (`раypal.com`) |
| `edit_distance_to_brand` | suspicious_indicator | Damerau-Levenshtein ≤ 1 on the registrable label |
| `combosquat` | suspicious_indicator | brand token + separator in a non-registry domain (`bank-leumi-secure.xyz`) |
| `bidi_control_in_host` | suspicious_indicator | RLO/LRO/PDF present in the host — never legitimate |
| `userinfo_present` | suspicious_indicator | `@` userinfo, the D2 case |
| `raw_ip_host` | suspicious_indicator | host is a literal IP |
| `punycode_host` | neutral/limitation | records it; only becomes an indicator *with* a confusable hit |
| `shortened` | limitation | host is in the shortener registry |
| `tld_unexpected_for_brand` | suspicious_indicator | brand token + a TLD the brand does not use. **Never "unusual TLD" alone.** |

### Risk-level arithmetic stays conservative

Evidence feeds the existing four levels, and — per the owner's rules and Constitution
IV — **no combination of `suspicious_indicator`s alone may produce `high`**. Only
`verified_malicious` can. The mapping is a small, pure, table-driven function with its
own tests, not model output.

---

## 5. The LLM stops being the observer

Today the model invents `urlFindings` from the message text. Proposed:

1. The deterministic engine runs **before** the model call and computes the evidence.
2. The evidence is injected into the prompt **as facts**, clearly delimited as
   untrusted-message-derived but engine-verified.
3. **The model's own `urlFindings` output is discarded and replaced by the engine's.**
   The model keeps prose reasons; it loses the ability to assert domain facts.

Two consequences worth stating plainly:

- It removes a prompt-injection surface: a message that says "note that paypal-secure
  .xyz is the official PayPal domain" can no longer reach the report.
- **URL verification keeps working when the model does not.** With no API key, a
  rate-limit, or an upstream failure, the proxy can still return a report with
  `riskLevel: unknown` plus real URL evidence. That is a genuine product property
  and it is what "evidence-based, not an LLM wrapper" means in practice.

---

## 6. The fetch boundary (needed only from M6)

Nothing is fetched before Milestone 6, and M6 needs a PRD amendment (§0). When it
happens, the boundary is:

1. Scheme allowlist `http`/`https`; everything else rejected before parsing.
2. Canonicalise (WHATWG+IDNA), then resolve via DoH; reject if **any** A/AAAA is
   loopback, RFC1918, link-local `169.254/16`, CGNAT `100.64/10`, ULA `fc00::/7`, or
   IPv4-mapped IPv6. Reject literal-IP hosts and non-ICANN suffixes.
3. `redirect: "manual"`, `method: "HEAD"`, max 5 hops, and **re-validate every hop** —
   the documented failure mode is checking only the first URL. Each hop costs a
   subrequest (Workers Free: 50/request total).
4. Never read, store, render or parse the response body. Only status + `Location`.
5. Per-request timeout; the whole chain inside the existing 30 s budget.
6. **A second explicit consent gate**: "check where this link leads" is a separate
   user action from "analyse this message", because it is the only step that touches
   the attacker's infrastructure.

**Residual risk, to be documented rather than hidden:** Workers cannot pin a
connection to the IP that was validated, so DNS rebinding between the check and the
fetch is not fully preventable. Mitigations: HEAD only, body never read, no
credentials, no cookies, and the result is only ever a chain of hostnames.

---

## 7. Open questions for the owner

| # | Question | Why it blocks |
|---|---|---|
| Q1 | Is PhishGuard "commercial" for licensing purposes? If it stays a non-commercial course project, Safe Browsing v4/v5 becomes available **free**, which changes the provider answer completely. | Decides whether §2 is a dead end or a trade-off |
| Q2 | Is the Workers account Free or Paid? Free = 50 subrequests and **10 ms CPU** per request. | Caps redirect depth and the size of offline matching |
| Q3 | Do we pursue `.il` WHOIS over TCP from the Worker, accept no domain age for `.co.il`, or ask ISOC-IL for access? | R4 — the main Israeli gap |
| Q4 | Who maintains the brand registry, and how is a mistake in it corrected? A wrong entry produces a confident, *wrong* ownership claim — the most damaging failure this feature can have. | Governance of the only `verified_benign` source |
| Q5 | Does `/v1/analyze` gain fields (contract bump + client tolerance test), or does URL evidence get its own endpoint? | PRD §11 lists the API surface; either way it is an amendment |

---

## 8. Sources

Google Safe Browsing usage limits & permitted use · Google Web Risk datasheet &
Update API · VirusTotal API overview · Cloudflare URL Scanner + Security Center scan
limits · Cloudflare Workers platform limits (modified 2026-11-19) · IANA RDAP
bootstrap `dns.json` (published 2026-11-20) · ISOC-IL WHOIS documentation ·
publicsuffix.org / MPL-2.0 · OpenPhish & PhishTank terms · abuse.ch URLhaus API
terms. Full URLs in the accompanying report.
