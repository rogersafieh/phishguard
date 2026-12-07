# Research: Feature 008

## R1. Detecting personal details on the device

**Decision**: deterministic regular expressions with validators and context windows.
No AI, no network, no dictionary of names.

| Category | Rule | Keepable |
|---|---|---|
| Israeli ID | 9 digits (or 5 to 8, zero-padded on the left) passing the ID check digit (weights 1,2,1,2,…, digits of each product summed, total ≡ 0 mod 10). Any 9-digit run after an ID word (`ת"ז`, `תעודת זהות`, `מספר זהות`, `ID`) | No |
| Payment card | 13 to 19 digits, optionally in groups split by single spaces or hyphens, passing Luhn. Also 4 digits after "ending in" (`המסתיים ב`, `שמסתיים ב`, `ending in`, `ends with`) | No |
| IBAN | 2 letters, 2 digits, then 11 to 30 alphanumerics (spaces allowed between groups), passing ISO 13616 mod 97. An Israeli IBAN is 23 characters | No |
| Bank account | 4 to 13 digits or `bb-bbb-aaaaaa` after an account word (`חשבון`, `ח-ן`, `ח"ן`, `סניף`, `account`, `acct`, `branch`) within 20 characters | No |
| One-time code | 4 to 8 digits within 20 characters after a code word (`קוד`, `סיסמה`, `סיסמא`, `code`, `OTP`, `PIN`, `password`, `passcode`), or before "is your code" | No |
| Greeting name | 1 or 2 name tokens after a greeting (`שלום`, `היי`, `הי`, `לכבוד`, `Hi`, `Hello`, `Dear`, `Hey`), followed by punctuation or a line end. Tokens in a stop list (`לקוח`, `לקוחה`, `לקוחות`, `יקר`, `יקרה`, `רב`, `לך`, `לכם`, `customer`, `user`, `client`, `sir`, `madam`, `friend`, `there`, `all`) are not names | No |
| Vehicle plate | `dd-ddd-dd`, `ddd-dd-ddd` or 7 to 8 digits after a vehicle word (`רכב`, `לוחית`, `רישוי`, `plate`, `vehicle`, `car`) within 20 characters | No |
| Phone | Israeli mobile `05x`, landline `0[2-489]`, VoIP `07x` (with or without `+972` and separators), `1-800`, `1-700`, `1-599`, star numbers `*dddd`, and international `+cc …` | Yes |
| E-mail | local@domain.tld | Yes |
| Link path | Everything after the host up to `?` or `#` | Yes, unless it has 5 or more consecutive digits, or a segment of 16 or more characters mixing letters and digits |
| Link query, fragment, user info | `?…`, `#…`, `user:pass@` | No |

Order of resolution: e-mail, link (whole span reserved; its parts emitted), IBAN, card,
ID, phone, plate, account, code, name. A later candidate that overlaps an accepted span
is dropped. A 9-digit run that is a valid ID is an ID even if it has a landline shape,
because the conservative reading is the non-keepable one.

**Rationale**: the categories are the ones the owner named ("sensitive personal
information"), sharpened for Israel. Validators keep false positives low on ordinary
numbers (amounts, dates). Context windows catch codes and accounts, which have no check
digit.

**Alternatives rejected**:
- an AI model, which is forbidden on this path (no network, no AI);
- a name dictionary, which is large, biased and still incomplete; the review notice
  covers the gap instead.

**Limits (shown to the user)**: names outside greetings, addresses, and details in
images or in unusual formats are not detected.

## R2. Placeholders

**Decision**: localised bracket labels, for example `[מספר זהות הוסר]` and
`[ID number removed]`. The domain takes a label function, so it stays free of
localisation. For similarity, any `[…]` token of up to 40 characters normalises to `§`.

**Rationale**: readable to the user in their language, and neutral for grouping.

## R3. Keeping items

**Decision**: keep switches only for phone, e-mail and link path, one per detected item,
off by default. Their label states the condition: "Keep, it belongs to the sender, not
to me". Kept values are remembered by exact string, and the residual scan ignores them.
Once the user edits the text, the switches are frozen, and "Start again from the
automatic version" resets both.

**Rationale**: a scammer's callback number or e-mail is useful campaign evidence, but
the default protects the user.

## R4. Normalisation and similarity

**Decision**:
1. Placeholders become `§`.
2. URLs become their lowercased host.
3. Remaining digits become `#`.
4. Hebrew points (U+0591 to U+05C7), punctuation and symbols are removed.
5. Latin is lowercased, and whitespace is collapsed.

The fingerprint is SHA-256 of that text. Similarity is Jaccard over word bigrams (single
words when there are fewer than three). The near-duplicate threshold is 0.8; the
campaign threshold is 0.5.

**Rationale**: scam variants differ in amounts, tracking codes and names, and these steps
erase exactly those differences. Bigrams keep word order. Thresholds are set on the
synthetic set (`test/unit/community/similarity_test.dart`) and are development values,
not calibrated claims.

## R5. Campaign grouping

**Decision**: union-find over every report pair (n is small in development) linked by a
shared host, a shared kept phone or e-mail, or similarity of 0.5 or more. A campaign
reports:
- its members;
- its shared indicators (those in at least two reports);
- distinct reporters per tier (rejected reports excluded);
- its flags.

Its label is its most common host, otherwise "similar wording".

**Rationale**: explainable links, no score. Distinct reporters resist one person
flooding.

## R6. Tiers and moderation

**Decision**: statuses `pending`, `held`, `reviewed`, `verified` and `rejected`; a
withdrawn report is deleted.

| Transition | Requirement |
|---|---|
| submit → `pending`, or `held` (high-impact host) | always |
| `pending` or `held` → `reviewed` | a reviewer, at least one reason, and a clean residual scan of the text |
| `reviewed` → `verified` | a different reviewer, and a citation with publisher, title, publication date, retrieval date and reference |
| any → `rejected` | a reviewer and a reason |

Tier is derived:
- `pending` or `held` → unverified;
- `reviewed` → reviewed evidence;
- `verified` → verified intelligence;
- `rejected` → none.

Every decision is appended to the record's history.

**Rationale**: the owner's three distinctions, made structural. "Verified" needs an
external, citable source and four eyes. Counts are not an input to any transition.

## R7. Development-only gate

**Decision**: `const bool kCommunityReportsDev = !kReleaseMode &&
bool.fromEnvironment('COMMUNITY_REPORTS_DEV');`.
- `createAppRouter(communityReports: kCommunityReportsDev)` adds the routes only when it
  is true.
- `communityReportsEnabledProvider` (default `kCommunityReportsDev`) shows the home
  entry.
- Tests override both.
- Release mode makes the constant false whatever the define says, and the compiler
  drops the code behind it.

**Alternatives rejected**: a separate `dev/` entry point (the Feature 006 pattern). It
would not exercise the app's own router, language switch and widgets, and the owner
asked for the flow in the app on the emulator.

**Update during implementation (synthetic seed)**: the routes and screens stay in
`lib/` as decided above, but the synthetic reports moved to
`dev/community/synthetic_reports.dart`, outside `lib/`. Feature 007's invariant "the
app never builds a synthetic section" bans `synthetic: true` from `lib/`. Keeping a
synthetic *verified* record out of every build of the app is the stronger choice for
FR-28 too. The app's development queue therefore starts empty. The seeded queue comes
from:
- the development entry point `dev/community/main.dart`
  (`flutter run -t dev/community/main.dart`), which also enables the routes;
- the widget and device tests, which inject it through `devQueueFactoryProvider`.

The router and home entry still need `!kReleaseMode`.

## R8. Interface language

**Decision**: `SharedPreferences` key `ui_language`, values `he` and `en`; an unknown
value reads as Hebrew. It is read in `main()` before `runApp`. The `MaterialApp` locale
and the builder's `Directionality` follow it. The picker:
- is a `RadioGroup` with `RadioListTile`s;
- marks the selected tile;
- tags each endonym `Text` with its own locale;
- announces the change with `SemanticsService.sendAnnouncement` in the new language.

The button's tooltip is bilingual.

Message fields use `contentDirection(text, ambient)`, where the first strong character
decides (UAX #9, rules P2 and P3).
