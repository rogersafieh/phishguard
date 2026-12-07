# Data model: Evidence-based summary of checks

Every type is in memory only and is never persisted (FR-27-12). File:
`lib/features/evidence/evidence_model.dart`.

## Enums

- **CheckKind**: `aiAnalysis`, `linkStructure`. These are the released checks. FR-25 and
  FR-26 have no value in `lib/` (FR-27-10).
- **CheckStatus**: `done`, `running`, `notPerformed`, `unavailable`, `notApplicable`.
  Exactly one per section (FR-27-02).
- **EvidenceClass**: `verifiedObservation`, `aiAssessment`, `suspiciousIndicator`,
  `limitation` (FR-27-03).

## EvidenceItem

| Field | Type | Rule |
|---|---|---|
| `evidenceClass` | EvidenceClass | required |
| `text` | String | localised, non-empty |
| `value` | String? | a host or domain; rendered inert, bidi-isolated (FR-27-13) |
| `attention` | bool | true for suspicious indicators and reserved verified-malicious items |

## EvidenceGroup

`heading` (String?, for example "Link 1"), `items` (List<EvidenceItem>). A section holds
one group, or one group per checked address.

## Provenance

| Field | Type | Rule |
|---|---|---|
| `checkName` | String | localised |
| `ranWhere` | String | for example "on the PhishGuard server, without AI" |
| `versions` | String | engine or model, plus policy |
| `at` | DateTime? | the check time; shown in device local time |
| `sent` | String? | what was transmitted (addresses count, or "the text you pasted") |
| `synthetic` | bool | true only for development-harness sections; renders the label (FR-27-11) |

## CheckSection

| Field | Type | Rule |
|---|---|---|
| `kind` | CheckKind? | null only for development sections |
| `title` | String | the check's name |
| `status` | CheckStatus | one of five |
| `statusReason` | String? | required when `unavailable` or `notApplicable` |
| `scope` | String | what the check examines and does not examine |
| `aiLevel` | RiskLevel? | **only** for `aiAnalysis` when `done` (FR-27-05) |
| `groups` | List<EvidenceGroup> | empty unless `done` |
| `limitations` | List<String> | the check's limitation texts |
| `provenance` | Provenance? | required when `done` (FR-27-04) |
| `run` | RunOffer | `none`, `available`, `retry` or `blocked(reason)` |
| `note` | String? | for example "the AI analysed the text as you edited it" |

## Recommendation

`text` (String), `basis` (List<String>, non-empty), `fromAi` (bool: listed as the AI's
own advice). The independent-verification recommendation is always first (FR-27-08).

## EvidenceSummary

`sections` (List<CheckSection>, in the order AI then link) and `recommendations`
(List<Recommendation>). There is **no** field for an overall level, score or verdict
(FR-27-05).

## State held by the summary screen (memory)

`subject` (String), `aiRequestId` and `aiSentText` (String?), and `linkRequestId`,
`linkSentAddresses` and `linkOmitted` (int). All of it is cleared when the screen is
disposed.

## Change to existing types

`UrlCheckAttempt` gains `text` (String?): the snapshot that was sent. It is kept in
memory only, so the findings screen can open the summary for the same text.
