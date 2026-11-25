# Authorised data partnerships: opportunities (prepared, nobody contacted)

**Status, 2026-11-25 (round 10).** Prepared at the owner's instruction
("Prioritize authorized data partnerships, particularly Israeli organizations.
Prepare partnership opportunities without contacting anyone"). **No one has been
contacted**; the INCD inquiry draft stays unsent. Nothing here states what an
organisation offers: each "to confirm" is a question, not a fact.

## 1. What a partner would provide, and on what terms

| Need | Why | Requirement |
|---|---|---|
| Hostname-level phishing indicators **targeting Israel**, with a **first-seen time** and a **campaign label** | The coverage claim needs ≥ 30 campaigns and ≥ 100 dated hostname items per split (g7-proposal §2, §4) | Licence that permits **evaluation of a product**, in writing |
| Confirmed **legitimate** official domains and genuine message templates | False-positive evaluation for Feature 005 and milestone 006 | Same |
| **Independence** from CERT Polska and from any feed under evaluation | Labels must not derive from the evaluated source (corpus-protocol §3.2) | The partner states its own provenance |
| **No user data** | Constitution; privacy review | Only indicators and metadata; no reporter identities, message bodies or phone numbers of victims |

## 2. Candidate Israeli organisations (priority order)

| # | Organisation | Why it fits | What to confirm before any approach | Independence |
|---|---|---|---|---|
| 1 | **National Cyber Directorate (INCD)** | Issues the public alerts and handles phishing takedowns (press reports thousands of infrastructures handled) | Whether it shares indicators with a private developer; terms; whether 119 reports are excluded (they must be). Draft exists: `incd-inquiry-draft.md`, **unsent** | High (a primary authority) |
| 2 | **Impersonated brand owners**: Israel Post; Israeli banks (Leumi, Hapoalim, Discount, Mizrahi-Tefahot, First International); card companies | They see the campaigns against them and know their own genuine templates | Whether a fraud or security team shares indicators or templates for research; written terms | High for their own brand |
| 3 | **Toll and transport operators** (Highway 6 operator; Carmel Tunnels) | Toll-debt SMS is a priority campaign | Same as row 2 | High for their own brand |
| 4 | **Israel Internet Association (ISOC-IL)** | Operator of the `.il` registry; publishes guidance on genuine `.il` senders (via press) | Whether it shares abuse or takedown data, and on what terms | High; covers `.il` only |
| 5 | **Israel Police cyber unit** | Traffic-fine and impersonation warnings | Whether any channel exists for research data; likely restricted | High; likely unavailable |
| 6 | **Bank of Israel (Banking Supervision)** | Publishes phishing guidance and fraud warnings | Whether it aggregates indicators from banks | High |
| 7 | **Israeli security vendors with published Israeli research** (for example Check Point Research, ReasonLabs, Cyberint, Malmanta, as named in public reports) | They publish campaign reports with indicators | Research or academic licence permitting product evaluation; non-CERT-Polska provenance | Medium to high; check each feed's sources |
| 8 | **Israeli universities' cyber research centres** | Possible academic datasets | Dataset licence; provenance | Varies |

## 3. Conditions for any partnership (to be in the agreement)

1. Written licence naming **evaluation of PhishGuard** as a permitted use, and
   whether any production use is permitted (separately).
2. Provenance per item: who observed it, when, and how it was labelled.
3. No personal data; the partner strips reporter and victim identifiers before
   sharing.
4. Retention and deletion periods compatible with local-staging §13.
5. Publication of aggregate results permitted, without indicators.
6. No exclusivity, payment or endorsement implied (no paid resources are
   authorised).

## 4. Prospective public-data collection (continuing under the existing authorisation)

- **Cadence:** a reading pass over the priority sources when a new alert is
  reported (INCD, police, Israel Post, banks, toll operators, National Insurance),
  and at least weekly.
- **Recording:** the same record schema as the corpus (`corpus_record.ts`):
  defanged link, label channel, **observation time = the publication's own date**
  (never our reading time), citation, licence note, campaign identity, confidence.
- **Rules unchanged:** public, appropriately licensed sources only; no
  suspicious destination visited; no CERT Polska-derived labels; nothing
  manufactured; insufficient data reported as such.
- **Status on 2026-11-25:** the rounds 8 and 9 passes found about 8
  hostname-level items. No further item was found on the same day.

## 5. Community-derived data

User reports or donated messages remain a **future capability** requiring a
separate privacy assessment, consent design and owner approval (owner, round 10).
Nothing in this document prepares or collects them.
