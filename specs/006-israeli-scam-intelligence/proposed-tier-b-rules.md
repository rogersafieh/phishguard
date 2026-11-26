# Proposed tier B rules (for the owner's review; nothing admitted)

**Status, 2026-11-26 (round 15).** **No rule is admitted, bundled or evaluated on genuine
data.** The owner approved proposal 1 **for continued research and synthetic testing, not
for admission or distribution**. Proposal 3 (new) is drafted on the same terms and is
weaker. Sources are those **actually read** ([source-register.md](source-register.md)
§1, §1a, §1b). The Israel Police and Israel Post gov.il pages could not be retrieved and
support **no** proposal. Phrases are **author-written** formulations of what such a
message says, never copied source text; the Bank's own terms (*personal verification
code*, *personal code*) are included in the lexicons. Hebrew and Arabic wording needs
native-speaker review (T654).

The logic runs in the engine against **synthetic** messages, with every counterexample
below as a test: `test/unit/scam_intel/proposals_test.dart` (51 tests) and
`clause_test.dart` (the mechanism). That proves the **logic**, not a measured
false-positive rate, and **a documented pattern is not proof of fraud**.

## What changed in round 15: negation is scoped, not a message-wide veto

Round 14's rule used a message-wide negation: any "do not share" anywhere in the message
cancelled the rule. That has two faults. A scam could defeat it by adding one warning
sentence, and it could not tell a **request** from a **warning about requests**. The
rule now uses a **clause condition**: the request must occur in a clause that contains
none of its **blockers**; a blocker elsewhere in the message does nothing.

| Mechanism | Behaviour |
|---|---|
| Clause | Ends at a line break, `!`, `?`, `;`, a full stop followed by a space, or a contrast word (*but*, *however*, Hebrew אבל and אולם, Arabic لكن and ولكن). A **comma or colon does not end a clause**, so "a reminder: we will never ask you to send the code" is one clause and the negation reaches the request |
| Blockers (same clause only) | **negation_cues** (specific negated-request phrases such as *never ask*, *do not send*; a generic "do not" is not used, so "do not worry, send the code" still matches), **reported_context** (*scammers*, *if someone asks*, Hebrew נוכלים and אם מישהו מבקש, Arabic المحتالون and إذا طلب), **in_app_entry** (*in the app*, Hebrew באפליקציה, Arabic في التطبيق) |
| Quotations | A request inside a pair of quotation marks (straight, curly, angle, Hebrew gershayim) is **ignored**; an unbalanced or over-long quotation masks nothing; a Hebrew abbreviation mark inside a word never opens one |
| Still required | The rule keeps its positive conditions (`bank_words`, `institutional_voice`); a negation alone is never evidence |

**Honest limits of the scoping (each is a test).** A scam can still put the warning
**in the same sentence** as the request ("Reply with the code (do not share it)"), and
a scam that says the request **in the app** is missed. Both favour **fewer false
positives** over recall, which this rule does not promise. A request phrase must lie
**within one line**.

## Proposal 1: a bank or card company asking the recipient to SEND a verification code

### Evaluation against the round 15 sources

| Question | Answer |
|---|---|
| Is the proposition supported by the new sources? | **Yes, more strongly than before.** S-A (1 May 2023, last updated 4 May 2023; Hebrew and Arabic read) states that the impostor requests, among other things, **the personal verification code sent to the account holder's phone** and that the Bank, banks and card companies will not ask for personal or secret details. S-B (6 March 2024; Arabic, Hebrew, English) and the §1 warning page (last updated 19 November 2024) add that this includes **means of verification and identification such as an SMS containing a personal code** |
| Independence | **One publisher family:** three Bank of Israel publications; the Israel Police is a co-issuer of S-A only, and a police-hosted copy was not retrieved. **Language versions are not independent publishers.** The statements are **stable over eighteen months** |
| Arabic basis | Arabic wording of the Bank's statement was read in two Arabic HTML pages. Our Arabic **phrases** stay author-written |
| What the sources do **not** say | That every message asking for a code is a scam; that a bank never sends a link; anything about **delivering** a one-time code, which genuine banks do |

### The proposition (our words)

The Bank of Israel states that banks and credit-card companies do not ask a customer for
verification or identification details sent to the customer, **for example an SMS
containing a personal code**, and describes impostors who ask for the personal
verification code sent to the account holder's phone. Channels named: phone calls, SMS,
email.

### Requesting a code versus delivering one

| | Delivers a code (genuine) | Requests a code (the documented pattern) |
|---|---|---|
| What it does | Gives the recipient a code to use | Asks the recipient to **send back, read out, forward or hand over** a code |
| Rule behaviour | **Must not match** | Matches |

### Required combination

`bank_words` AND `institutional_voice` AND **a request-code phrase in a clause with no
negation, reported-speech or in-application blocker**.

### Distinguishing features observable in text

1. An **institutional voice** (so a person asking a person does not match).
2. A **request to provide** a code, in the imperative to the recipient.
3. **No negation, reporting or in-application cue in the same clause** as the request.

### Tests (all passing; synthetic messages; Hebrew and Arabic included)

| Family | What is asserted |
|---|---|
| Matches | English, Hebrew, Arabic; with Hebrew points and an Arabic tatweel; the sources' own terms (*verification code*, קוד אימות, קוד אישי, رمز التحقق الشخصي) |
| **Legitimate delivery** | A code with a warning (three languages), a code with no warning, "enter the code in the app" |
| **Security warnings** | "We will never ask you to send the code", "please do not send the code", the Hebrew and Arabic equivalents |
| **Quoted examples** | A fake message in straight, curly and angle quotes; Hebrew quoted example |
| **Reported speech** | "Criminals may ask…", "If someone asks you to send the code, hang up", the Hebrew and Arabic equivalents |
| **Contradictory instructions** | A warning sentence followed by a request **matches**; a request followed by a warning sentence **matches**; a contrast word separating them **matches**; Hebrew and Arabic versions |
| **Disclose versus enter** | "Read out the code to our agent" and "reply with the code to this number" match; "send the code in the app" does not; Hebrew and Arabic pairs |
| Known limits | Warning in the same sentence blocks (missed scam); in-app cue blocks (missed scam); "do not worry, send the code" **matches**; a scam avoiding every phrase is missed; an unlisted language is not matched |

### Reuse status

Internal research: approved. **Commercial distribution: pending** until a defensible
reuse basis exists. The permission request was **submitted by the owner on 26 November 2026**; only an automated acknowledgment has arrived (**not approval**)
([bank-of-israel-permission-request-draft.md](bank-of-israel-permission-request-draft.md)).

### Remaining blockers (all stay open; none is a defect of the engine)

1. **Byte-exact archive copies with SHA-256** (source register §4, rows 9 and 10): automated
   download is blocked by a bot challenge, so only an extraction-notes file exists.
2. **Reuse basis** for distribution; owner review (G-006-3).
3. **Native Hebrew and Arabic review** of all phrases and the blocker lists (T654).
4. **Admission tests on the real rule-admission set** (genuine one-time-code SMS, genuine bank
   notices): none exists; synthetic counterexamples do not satisfy FR-26-08.
5. **Standards-compliant Unicode normalisation** (T651) before any genuine evaluation.
6. The owner decides whether "documented pattern" is claimable at this strength, with the
   narrow attributed wording of FR-26-04: the sources say banks do not ask for such codes;
   they do not enumerate genuine message wording.
7. The tier B review-due date (at most 180 days).

## Proposal 3 (new): a bank-voice message asking for a TRANSFER to "verify the ability to repay a loan"

**Weaker than proposal 1. For research and synthetic testing only.**

| Item | Finding |
|---|---|
| Source and date | S-B, Bank of Israel, published **6 March 2024**, last updated 10 March 2024 (Arabic, Hebrew and English versions of **one** publication) |
| Supported proposition | Criminals impersonating the Bank of Israel or banks ask the victim to **transfer money**, with the claim that it is **needed to ensure the customer can meet loan repayments**; a fake letter "on behalf of" the Bank of Israel may accompany it; contact by phone, SMS or email; victims are chiefly the elderly and the vulnerable |
| Distinguishing feature in text | A message in a bank's voice that mentions a **loan**, asks the recipient to **transfer money**, and gives **verifying the ability to repay** as the reason. An ordinary instalment reminder asks for no transfer |
| What the source does **not** state | That a genuine bank never asks for a transfer connected with a loan. The feature is the **pretext as described**, not a never-genuine statement |
| Required combination | `bank_words` AND `loan_words` AND `repay_pretext` AND a transfer-request phrase in a clause with no negation or reported-speech blocker |
| Legitimate counterexamples (tests) | An instalment reminder with no transfer request; a loan approval asking for a signature in the app; the bank saying it will **never** ask for such a transfer; a description of what criminals ask; a person asking a person; Hebrew "scammers described"; Arabic "the bank will not ask" |
| Known limits (test) | A transfer demand with a **different** pretext (a "deposit before release") is **not** matched; recall is not promised |
| Languages | English, Hebrew, Arabic, all author-written; the Arabic and English loan sentences were read, the Hebrew one was summarised only |
| Independence | **One publisher, one date, one sentence.** No Israel Police or other independent source for the loan pretext was found |
| Reuse | Same as proposal 1: pending |
| Blockers | Those of proposal 1, plus: **single-source** weakness; the genuine-counterpart question above; the Hebrew sentence unquoted |

**Is it "sufficiently distinctive"?** The pretext is specific and has no obvious genuine
counterpart, which makes a narrow rule plausible. But the source describes the scam; it
does not say a genuine bank never does this. **Recommendation: keep as research; do not
advance it ahead of proposal 1.** The owner decides.

## Proposal 2: Highway 6, "a message claiming to be from Highway 6 asks for payment or details through a link": NOT PROPOSED (blocked)

Unchanged from round 14: an undated source; **no distinguishing feature observable in
message text** (the page says where payment happens, not that a genuine message carries
no link); no Arabic source; reuse pending.

## No proposal from these (not retrieved)

- Israel Police, 20 May 2026 (`gov.il`, **403**): nothing read.
- Israel Post, 7 December 2021 (`gov.il`, **403**): nothing read; the owner-stated date is
  over four years old.
- National Insurance and the National Cyber Directorate: not retrieved.

## What happens next

The owner reviews proposals 1 and 3, saves the retrievals (source register §4 rows 9 and
10), and decides on the reuse question and the permission request. Only then can an
admission attempt begin (G-006-3). **Nothing is admitted or bundled by this document.**
