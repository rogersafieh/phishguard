# Data Model: Check history (012)

## SavedReport (PRD §11 ScanRecord)

| Field | Type | Rule |
|-------|------|------|
| `id` | String (UUID v4) | Generated on save |
| `checkedAt` | DateTime (local) | The report's `analyzedAt` |
| `inputKind` | enum `pasted` / `shared` / `screenshot` | From R7 |
| `riskLevel` | `RiskLevel` (`low`, `medium`, `high`, `unknown`) | Unchanged from the report |
| `reasons` | List<SavedFinding> | ≥ 0 |
| `recommendedActions` | List<String> | Masked |
| `limitations` | List<String> | Masked |
| `linkSignals` | List<String> | URL flag codes only, no hostname |
| `modelVersion` | String | Opaque |
| `policyVersion` | String | Opaque |

Never stored: `requestId`, original text, picture, hostnames, URLs.

**Lifecycle**: created when a valid report finishes and saving is on → listed in History →
deleted by the user, by "delete all", or by the 30-day purge. Deleting a report deletes its
findings (they are nested in the same record).

## SavedFinding (PRD §11 Finding)

| Field | Type | Rule |
|-------|------|------|
| `category` | String | Server category, e.g. `urgency` |
| `text` | String | Masked |
| `maskedEvidence` | String? | Masked, ≤ 120 characters |

## HistorySettings (PRD §11 Settings)

| Field | Type | Default |
|-------|------|---------|
| `saveHistory` | bool | `true` |
| `historyNoticeSeen` | bool | `false` |

## HistoryFilter (not stored)

| Field | Type | Meaning |
|-------|------|---------|
| `levels` | Set<RiskLevel> | Empty = all levels |
| `from`, `to` | DateTime? | Inclusive date range; null = open |

## Stored file format

`history.v1.bin` = `[version byte 0x01][12-byte nonce][AES-256-GCM ciphertext + 16-byte tag]`.
Plaintext = UTF-8 JSON `{"v":1,"reports":[…]}`.
