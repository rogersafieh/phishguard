# Data model: Feature 008

Everything here lives in memory, except `ui_language`. No entity is persisted.

## FR-29

| Entity | Fields | Rules |
|---|---|---|
| `AppLanguage` | `he` (rtl), `en` (ltr) | `fromCode` accepts only `he` and `en` |
| Preference | `ui_language`: `"he"` or `"en"` | The only persisted value. No content |

## FR-28 (lib/domain/community)

### SensitiveCategory

`israeliId`, `paymentCard`, `bankAccount`, `oneTimeCode`, `personName`,
`vehiclePlate`, `linkQuery` (never keepable); `phone`, `email`, `linkPath` (keepable).

### SensitiveMatch

| Field | Type | Notes |
|---|---|---|
| category | SensitiveCategory | |
| start, end | int | Span in the scanned text |
| value | String | Memory only, never serialised |
| keepable | bool | Category keepable, and the item passes the per-item rules (research R3) |

### SanitisedText

`text`, `removals: Map<SensitiveCategory, int>`, `keepable: List<SensitiveMatch>`,
`kept: Set<String>`.

`residualIssues(text, kept)` returns the matches not in `kept`, and any kept value whose
category is not keepable.

### Indicator

| Field | Type | Notes |
|---|---|---|
| kind | `host`, `phone`, `email` | Phone and e-mail only when kept by the user |
| value | String | Host lowercased, without `www.`. Phone as digits (with `+` when international) |
| provenance | Provenance | origin `deviceExtraction`, method `indicator-extractor`, version |

### Provenance

`origin` (`userStatement`, `userApprovedText`, `deviceExtraction`, `reviewer`,
`publishedSource`), `method`, `version`, `at` (truncated to the hour, UTC).

### CommunityReport

| Field | Type | Rule |
|---|---|---|
| reportId | String | Random (UUID v4) |
| schemaVersion | int | 1 |
| createdAtHour | DateTime (UTC) | Truncated to the hour |
| text | String | The user-approved, sanitised text, 2,000 characters or fewer |
| channel | `sms`, `whatsapp`, `email`, `phoneCall`, `socialMedia`, `other` | |
| claimedSender | String? | Sanitised, 60 characters or fewer |
| receivedWindow | `today`, `thisWeek`, `earlier` | |
| indicators | List<Indicator> | From the approved text only |
| removals | Map<category, int> | Counts only |
| keptCategories | Set<category> | |
| userEdited | bool | |
| consent | ConsentRecord(textVersion, destination `localDevQueue`, atHour) | |
| reporter | String | A random pseudonym for this process; never the install token |
| clientVersion, detectorVersion, extractorVersion | String | |
| synthetic | bool | True for seed data |

`items()` gives one `ReportItem(kind, value, provenance)` per field shown to a moderator.
`toJson()` is the would-be submission body (used in tests to prove what it never
contains).

### ModerationRecord

| Field | Type |
|---|---|
| status | `pending`, `held`, `reviewed`, `verified`, `rejected` |
| history | List<Decision(action, reviewer, reasons, citation?, at)> |
| reviewedBy | String? (the reviewer of the `reviewed` decision) |
| citation | SourceCitation? |
| tier | derived: TrustTier? |

`ReviewReason`: `matchesKnownPattern`, `indicatorsPresent`, `consistentReports`,
`personalDetailsChecked`.

`SourceCitation`: publisher, title, publishedOn, retrievedOn, reference (inert text),
synthetic.

### TrustTier

`unverifiedCommunityReport`, `reviewedEvidence`, `verifiedIntelligence`.

### QueueEntry, DuplicateMatch, Campaign

- **QueueEntry:** report, fingerprint, record, flags (`repeatFromSameReporter`,
  `highImpactHost`, `burst`), duplicates.
- **DuplicateMatch:** otherReportId, `exact` or `near`, similarity, sameReporter.
- **Campaign:** id, label (host or similar wording), reportIds, sharedIndicators,
  distinctReporters per tier, flags.

### SubmissionResult

`accepted(entry)`, or `refused(reason)`. Reasons: `tooLittleContent`, `tooLong`,
`unresolvedPersonalDetails`, `rateLimitShort` (3 per 10 minutes), `rateLimitDaily`
(10 per 24 hours).
