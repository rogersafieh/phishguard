# URL engine data files

Every file here is vendored on purpose. The engine makes **zero network
requests** (Feature 3 M1 rule 6), so anything it needs to know must be in the
bundle, and anything in the bundle must be traceable to a source and a date.

Each data file reports a version, and that version travels with every piece of
evidence derived from it as `UrlEvidence.sourceVersion`. A finding recorded
today stays interpretable after the data is updated.

---

## `public_suffix_list.dat`

| | |
|---|---|
| **What** | The Public Suffix List: which domain suffixes are registries rather than registrable names |
| **Source** | <https://publicsuffix.org/list/public_suffix_list.dat> — and, per the list's own instructions, *only* from that URL |
| **Version** | `2026-11-21_04-33-45_UTC`, commit `87a2c1b8de5886a133ff4da21b2aa6fec88d8739` |
| **Retrieved** | 2026-11-23 |
| **Licence** | Mozilla Public License 2.0. The licence header is preserved verbatim at the top of the file and MUST stay there. |
| **Why vendored** | The engine must run offline; fetching at runtime would also make every analysis depend on a third party's availability |

### Why it matters more than it looks

Nearly every "deceptive subdomain" claim is really a claim about the
registrable domain. `bank.co.il.evil.ru` belongs to whoever registered
`evil.ru`. Counting dots gets this wrong in both directions: `co.il` is not
registrable, and `example.co.il` has one more label than `example.com`. The
list is the only correct answer, and it is why the engine can decide this
offline.

### Updating

```bash
curl -o src/url/data/public_suffix_list.dat \
     https://publicsuffix.org/list/public_suffix_list.dat
npm run build:psl
npm test            # test/url/psl.test.ts runs the list's own vectors
```

`test/url/psl_generated.test.ts` fails if `psl_rules.ts` is stale, so the
generated file and the `.dat` cannot drift apart silently.

---

## `psl_rules.ts`

**Generated — do not edit.** Produced from the `.dat` by
`scripts/build_psl.mjs`, which strips comments and blank lines and converts
internationalised rules (`公司.cn`) to their punycode form (`xn--55qx5d.cn`).

The conversion happens at build time deliberately: the engine looks rules up
against hostnames the WHATWG URL parser has already canonicalised, which are
always punycode, so the Worker needs no IDNA implementation of its own.

---

## `url_shorteners.ts`

| | |
|---|---|
| **What** | Registrable domains of widely used link-shortening services |
| **Source** | Hand-kept; each entry is a service's own primary short domain |
| **Version** | `shorteners-2026-11-23` |
| **Licence** | Ours |

**A hit on this list is a limitation, not a finding.** It establishes only that
the destination cannot be seen without following the link, which this engine
never does. Banks, airlines and government services all shorten links.
**Absence from the list establishes nothing** — there are thousands of
shorteners and this is a short list of common ones.

---

## Governance (applies to every data file here, including the future brand registry)

Owner decision Q4: PhishGuard maintains its data as **evidence-backed and
versioned**, with a documented review and correction procedure.

1. **Provenance.** Every file records what it is, where it came from, when it
   was retrieved, and under what licence. A file with no provenance does not
   ship.
2. **Review.** An entry is added only against a primary source — the registry
   that publishes it, or the organisation that owns it. "I am fairly sure"
   is not a source.
3. **Versioning.** Any change bumps the file's version constant. The version
   is reported on every finding derived from the file.
4. **Correction.** A wrong entry is a defect, not a tuning issue. Fix the
   entry, bump the version, and add the case to `test/url/corpus.ts` so the
   mistake cannot return.
5. **Blast radius.** A wrong entry in the future brand registry would produce
   a confident, wrong ownership claim — the most damaging failure this feature
   can have. That is why attribution evidence is deferred until the registry
   has this procedure behind it, and why M1 ships none.
