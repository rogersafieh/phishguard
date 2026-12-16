# Research: Check history (012)

## R1. Where and how saved reports are stored (FR-002, FR-004, FR-005)

- **Decision**: one file, `history.v1.bin`, in the app's private application-support
  directory. It holds a JSON list of saved reports, encrypted as a whole with AES-256-GCM
  (random 12-byte nonce per write, stored as a header with a version byte). Writes go to a
  temporary file that is then renamed over the old one, so a crash never leaves a
  half-written history.
- **Rationale**: at most a few hundred small records (30-day retention), filtered by level
  and date in memory. Decrypting 100 reports takes milliseconds, well inside NFR-03.
  App-private storage is unreadable to other apps; encryption covers files copied off a
  rooted or examined phone (Constitution VI).
- **Alternatives considered**: SQLCipher via `sqflite_sqlcipher` (native library, several
  MB per ABI, no query need); plain `sqflite` (unencrypted, rejected by Constitution VI);
  `shared_preferences` (unencrypted, not meant for records).

## R2. Encryption library

- **Decision**: `cryptography` (pure Dart, Apache-2.0), `AesGcm.with256bits()`.
- **Rationale**: authenticated encryption, so a tampered or corrupt file is detected
  instead of producing garbage reports. No native code.
- **Alternatives considered**: `pointycastle` (lower level, easier to misuse); `encrypt`
  (thin wrapper over pointycastle). The existing `crypto` package only hashes.

## R3. Keeping the key (FR-005)

- **Decision**: a 256-bit key generated on first use and stored with
  `flutter_secure_storage` (BSD-3-Clause), which on Android encrypts it with a key held in
  the Android Keystore. Behind a `KeyStore` interface so tests use an in-memory fake.
- **Rationale**: the constitution requires the key in the platform secure keystore. The
  key never leaves the phone and is never logged.
- **Edge case**: if the key is missing but a history file exists (for example after an
  OS-level restore), the file can't be decrypted. The repository then deletes it and starts
  empty, reporting a "history was reset" state rather than crashing.

## R4. Deletion that can't be recovered (FR-012, NFR-07)

- **Decision**: deleting one report rewrites the encrypted file without it. "Delete all"
  deletes the file **and** rotates the key (deletes the old key, generates a new one), so
  any old bytes still on flash can't be decrypted (crypto-erase).
- **Rationale**: meets "not recoverable through reopening the app" and goes further for
  delete-all. Both operations finish in milliseconds (< 2 s target).

## R5. What gets saved, and masking (FR-002, constitution "Logging")

- **Decision**: a `SavedReport` keeps: id, `checkedAt`, `inputKind`, `riskLevel`,
  `reasons` (category + masked text + masked snippet), `recommendedActions` (masked),
  `limitations` (masked), `linkSignals` (the URL flags only, e.g. `shortened`, with **no
  hostname**), `modelVersion`, `policyVersion`. Not saved: `requestId`, the original
  text, the picture, hostnames, URLs.
- **Masking**: every saved free-text field passes through `maskForHistory`, which reuses
  the existing `maskEmail`, `maskPhone` and `maskDigits` helpers and adds URL and hostname
  masking (`scheme://…`, `www.…`, and `label.tld` patterns become `[קישור]` /
  `[link]`-style placeholders, language-neutral token `⟦link⟧` rendered by l10n).
  Snippets are re-truncated to 120 characters.
- **Rationale**: the constitution forbids user-submitted hostnames and URLs in any
  database record, and requires masked evidence. The AI's reasons may quote the message,
  so masking is applied to all saved free text, not only snippets.

## R6. Settings and first-launch notice (FR-003, FR-014, FR-017)

- **Decision**: `saveHistory` (default `true`) and `historyNoticeSeen` (default `false`)
  in `shared_preferences`, next to the existing language preference.
- **Rationale**: they carry no content (the constitution allows content-free settings in
  private preferences). The first-launch notice is a dismissible card on Home, shown until
  dismissed.

## R7. When a report is saved (FR-001)

- **Decision**: a `ReportArchiver` watches `analysisServiceProvider`. On a transition into
  `DoneState` with saving on, it saves the report once (keyed by `requestId` in memory, to
  avoid double saves on rebuilds). The input kind is read at that moment: `screenshot` if
  the screenshot session holds the analysed text, `shared` if `sharedTextOriginProvider` is
  set, otherwise `pasted`. Failed, cancelled and link-check-only results are never saved.
- **Rationale**: no change to the analysis flow itself, and one place that decides what is
  saved.

## R8. Retention (FR-013)

- **Decision**: a pure function `purgeExpired(reports, now)` drops reports with
  `checkedAt` older than 30 days. Called on repository open (from `main.dart`, before the
  first frame) and inside every save. Reports dated in the future are kept. No background
  task.
- **Rationale**: matches the PRD's retention policy exactly and is unit-testable with a
  fixed clock.
