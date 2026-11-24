# Vendored Unicode security data (UTS #39)

Used to compute **confusable skeletons**: a canonical form in which two
strings that look the same become byte-identical, so a homograph can be
compared against a brand name.

## Provenance

| | |
|---|---|
| Source | <https://www.unicode.org/Public/security/latest/confusables.txt> |
| Version | 18.0.0 (the file's own `# Version:` marker) |
| File date | 2026-08-06, 01:05:35 GMT (its own `# Date:` marker) |
| Retrieved | 2026-11-24 |
| SHA-256 | `6ed3ee967c9dfdf6677d563c9985182fbc50a2efb7d6059cd57b2e2ce18f5b92` |
| Size | 763,128 bytes; 6,712 data lines |

**Why `latest/` and not a numbered directory.** The numbered directories under
`/Public/security/` stop at 16.0.0 — there is no `17.0.0` — while
`latest/ReadMe.txt` states it holds the final data files for version 18.0.0.
So `latest/` is the only published location for the current version. The
digest above pins exactly what was retrieved, and a test fails if the vendored
file no longer matches it.

## Licence

**UNICODE LICENSE V3**, confirmed before vendoring. The Unicode Terms of Use
state that all Unicode Data Files — defined as everything under
`https://www.unicode.org/Public/` — are subject to it. It is a free and
open-source, MIT-style licence that permits use, copying, modification,
publication, distribution and sale, **provided the copyright and permission
notice appears with all copies or in the associated documentation**, and
commercial use is permitted.

How that obligation is met here:

- `LICENSE-unicode.txt` is the full licence text, unmodified.
- `confusables.txt` is unmodified and retains its own copyright header.
- The generated `confusables_map.ts` carries the copyright and permission
  notice in its header comment, and points back to both files.
- `test/url/brand_registry.test.ts` asserts that the copyright line, the
  terms-of-use URL and the licence text are all still present, so the
  attribution cannot be dropped by accident.

A repository-level `THIRD_PARTY_NOTICES.md`, covering this and the Public
Suffix List's MPL-2.0, is still outstanding and is a release blocker.

## What the data contains

Format, tab-separated, one mapping per line:

```
006D ;	0072 006E ;	MA	# ( m → rn ) LATIN SMALL LETTER M → LATIN SMALL LETTER R, LATIN SMALL LETTER N
```

Two structural facts, both verified across the **whole** file rather than a
sample, and both load-bearing:

1. **The source side is always exactly one code point** (all 6,712 lines).
   The generated module's encoding depends on this, and the build throws if a
   multi-code-point source ever appears.
2. **The target side may be several code points** (1 to 18 observed).

The second fact has a consequence worth stating plainly, because it removes
the need for a whole category of fuzzy matching: `m` maps to the sequence
`rn`. So `bankleumi` and `bankleurni` have the *same skeleton*, and the
`rn`/`m` substitution trick is caught by exact equality — no edit-distance
threshold, and no digraph table of our own.

> An earlier research note in this project claimed the opposite, that UTS-39
> does not relate `m` and `rn`. That conclusion came from reading the first
> 40 KB of a 745 KB file. The mapping is on line 4195. A test now pins it.

## Update procedure

1. Download the current file from the URL above and record its new digest.
2. Diff it. Confirm the `# Version:` and `# Date:` markers changed as
   expected, and that the source side is still single-code-point.
3. Run `npm run build:confusables`.
4. Run the tests: the digest, entry count and the `m → rn` mapping are all
   asserted, so a bad or partial download fails rather than silently changing
   what the engine considers confusable.
5. Update the table above.

`intentional.txt` from the same directory is **not** vendored. It lists pairs
that are intentionally confusable and is not needed for skeleton computation.

## Files

| File | |
|---|---|
| `confusables.txt` | Vendored, unmodified |
| `LICENSE-unicode.txt` | UNICODE LICENSE V3, unmodified |
| `confusables_map.ts` | Generated. Do not edit. `npm run build:confusables` |
