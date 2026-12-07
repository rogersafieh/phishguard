# Data model: official reference verification (Feature 009)

Everything here lives in memory only. Nothing is persisted, transmitted or logged
(FR-30-19).

## OrganisationId (enum)

`israelPost`, `israelPolice`. Adding an organisation means adding a value here, a
profile in the registry, its names in both ARB files and its destination on both sides
of the channel. The compiler enforces the switches.

## ReferenceKind (enum)

`postalItem`, `trafficFine`.

## ExtractionCue (enum)

- `s10Shape`: the number has the UPU S10 shape. No context is needed.
- `postalContext`: a tracking phrase, in a text that names Israel Post.
- `fineContext`: a fine or report word, in a text that names the police or traffic.

## ReferenceCandidate

| Field | Type | Rule |
|---|---|---|
| organisation | OrganisationId | from the matching profile |
| kind | ReferenceKind | |
| value | String | normal form: uppercase, no spaces or hyphens |
| raw | String | as found in the text |
| start, end | int | the range in the text |
| cue | ExtractionCue | |
| method | String | `references.extract` |
| version | String | `kReferenceExtractorVersion` (`1.0.0`) |

Two candidates are equal when organisation, kind and value are equal (deduplication).

## FormatStandard

`id` (`UPU-S10`), `title`, and `source`: publisher, document, and where it was read
(R2).

## FormatResult (sealed)

| Variant | Fields | Meaning |
|---|---|---|
| `FormatMatches` | standard | well formed by the documented standard, check digit included. Not "exists" |
| `FormatMismatch` | standard, reason (`checkDigit`) | not well formed; possibly a typing error. Not "fraud" |
| `NoDocumentedFormat` | none | no documented format is known; nothing was checked |

## IdentificationRecord

`sources` (list of strings: what and where), `identifiedOn` (date), `method`
(`independent sources, not from a message`), `openedByProject` (bool), `reverifyBy`
(date). A test fails after `reverifyBy`.

## OfficialDestination

`id` (also the channel argument), `url` (https, no query or fragment), `domain` (the
registrable domain used to compare the message's hosts), `identification`.

**Invariants:**
- `url.scheme == 'https'`;
- `url.query` and `url.fragment` are empty;
- `url.host` ends with `domain`;
- the id→url map equals the one in `MainActivity.kt`.

## OrganisationProfile

`id`, `kinds`, `extractors` (list), `formatFor(candidate) → FormatResult`,
`destination`.

## RecordProvenance (enum)

`synthetic`, `authorisedIntegration`.

## RecordStatus (enum)

`postalInTransit`, `postalAwaitingCollection`, `postalDelivered`, `fineOutstanding`,
`fineSettled`. These are the words a record can carry. Each is localised in the feature
layer.

## ReferenceRecord

`organisation`, `kind`, `value`, `status`, `checkedAt`, `verifierId`, `provenance`.

## VerificationOutcome (sealed)

| Variant | Display |
|---|---|
| `NotChecked` | "Not checked with {org}" (default) |
| `VerificationUnavailable(reason)` | "Verification unavailable": `noAuthorisedIntegration`, `serviceUnavailable` |
| `NoRecord(provenance)` | "No record found"; if synthetic, "No synthetic record (development)". Always with "a missing record doesn't prove fraud" |
| `RecordFound(record)` | if synthetic (record or verifier): "Synthetic test record (development). Not a real verification". Otherwise "{org} has a record of this number". Always with "this doesn't make the message genuine" |

## ReferenceVerifier (interface)

`id`, `isSynthetic`, `offersCheck`, `Future<VerificationOutcome> verify(candidate)`.

**In `lib/`:** only `NoIntegrationVerifier` (`offersCheck: false`).

**In `dev/`:** `SyntheticReferenceVerifier` (`isSynthetic: true`).

## ReferenceFinding

`candidate` and `format`: the pair the list and the detail show.

## State transitions (one detail screen)

```text
NotChecked ──(user taps check; only if verifier.offersCheck)──▶ running
running ──▶ RecordFound | NoRecord | VerificationUnavailable
any outcome ──(user taps check again)──▶ running   (one number, one tap, no loop)
```

Leaving the screen discards the outcome.
