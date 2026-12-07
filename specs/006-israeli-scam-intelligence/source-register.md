# Milestone 006: source register (leads and verified readings; no rule admitted)

**Status, 2026-11-26 (round 13).** **No rule has been admitted, and none can be
written today.** Every row is either a **lead** or a **primary page that was read**.
A rule is written only after the admission workflow ([plan.md](plan.md) §5):
retrieved, dated, licensed, owner-reviewed. Nothing below is inferred from a source
that was not read, and no campaign detail, citation or ownership evidence is
invented. Pages were read with a fetch-only helper; **no suspicious destination was
visited**, and no link inside a page was followed.

## 1. Primary pages that were read (2026-11-26)

| Page | Publisher | Date on the page | Channels the page names | Domains or numbers published | Reuse basis found |
|---|---|---|---|---|---|
| [Warning to the public with regard to fraud by impersonating the Bank of Israel or commercial banks](https://boi.org.il/en/information-and-service-to-the-public/public-enquiries/warning-to-the-public-with-regard-to-fraud-by-impersonating-the-bank-of-israel-or-commercial-banks/) | Bank of Israel (Banking Supervision Department) | "last updated on: **19/11/2024**" (unambiguous: 19 cannot be a month) | **Phone calls, SMS, email**; says not to connect to a bank account from an SMS or email; banks never ask for a verification code sent by SMS; no code during a call the customer did not initiate. **No WhatsApp** | **None** | See §3: copying prohibited without written consent |
| [Phishing](https://boi.org.il/en/information-and-service-to-the-public/banking-customer-service-information/financial-education/campaigns/financial-fraud/phishing/) (Hebrew: [הונאות פיננסיות - פישינג](https://boi.org.il/information/bank-paymnts/financial-education/campaigns/digital_scams_guide/phishing_digital/)) | Bank of Israel | "last updated on: **11/05/2026**": **day/month order is ambiguous** (11 May or 5 November 2026; the page states no format) | **SMS, email, WhatsApp** (link-bearing messages). **"Banks will never ask for such details by email" is email-specific** | **None** | See §3 |
| [Attempts to defraud customers via digital means](https://www.boi.org.il/en/communication-and-publications/press-releases/attempts-to-defraud-customers-via-digital-means-and-methods-of-protection) | Bank of Israel (press release) | "04/02/2018": **ambiguous** (4 February or 2 April) | SMS or WhatsApp with a link; email | **None** | See §3 |
| [הודעות כוזבות בשם כביש 6](https://www.kvish6.co.il/ContentPage.aspx?Id=3779) | Derech Eretz, the Highway 6 operator | **No date on the page** | **SMS and email** ("מסרונים", "מסרון או במייל"); not WhatsApp; not phone | **None** in the warning. It publishes `6116*` as the road-messages and reporting number, in a different notice on the page | Terms of use ([Id=5756](https://www.kvish6.co.il/ContentPage.aspx?Id=5756)): all site content is the company's exclusive property; copying or any other action needs its approval; personal use only |

What the Highway 6 page states about the operator's own practice: *payment is made
only in the personal area after full identification* ("תשלום בכביש 6 מבוצע אך ורק
באזור האישי לאחר הזדהות מלאה"). It does **not** state that the operator never sends
links, so no distinguishing feature from genuine operator messages is documented
(FR-26-08).

## 1a. Reconciliation, round 14 (2026-11-26): the owner's independently identified sources

The owner named four candidates. Each was **fetched, not taken from a search snippet**;
what loaded and what did not is stated exactly.

| Candidate (as given) | Retrieved? | What the retrieval shows |
|---|---|---|
| **Israel Police, 20 May 2026**: `https://www.gov.il/he/pages/police_20_5_26_fishing` | **No: HTTP 403** (a permanent refusal to automated reading) | **Nothing read.** The title, the date (20 May 2026) and the channel are **the owner's statement, not verified by me**. It is a **candidate pending manual retrieval** (§4, row 2). No rule, no proposition and no date is derived from it |
| **Israel Post impersonation warning, 7 December 2021**: `https://www.gov.il/he/pages/police_7-12-21_cybercrime_israel_post_sms` | **No: HTTP 403** | **Nothing read.** The owner's date (7 December 2021) is unverified here. Even when retrieved it is **over four years old**, so its relevance to current campaigns and its expiry must be judged by the owner. Candidate pending manual retrieval (§4, row 1) |
| **Bank of Israel, last updated 19 November 2024**: `https://boi.org.il/en/information-and-service-to-the-public/consumer-enquiries-and-inspections/warning-to-the-public-with-regard-to-fraud-by-impersonating-the-bank-of-israel-or-commercial-banks/` | **Yes: HTTP 200**, read in full | The **same warning page** as §1's first row, reached at a second path (the search result and the owner's URL differ; the title, date and text are identical). It states: banks and credit-card companies will **never ask for verification or identification details sent to the customer, "such as an SMS that includes a personal code"**; **no bank or credit-card company will request such a code "during a phone conversation that the customer did not initiate"**; do not connect to a bank account from an SMS or email; fraud arrives "through a variety of communications channels such as phone calls, SMS, and email". It also links an Arabic PDF, a Russian PDF, an Amharic PDF and a Hebrew page (the same publisher). **No domain and no phone number is published.** Last updated 19/11/2024 (unambiguous) |
| **The Bank of Israel Arabic PDF** (linked from that page; path `/media/ymehbsew/...-ערבית.pdf` on `www.boi.org.il`) | **Retrieved as a file (HTTP 200); its text is only partly usable** | The PDF's embedded metadata gives creation and modification dates of **2022-12-05**, which is **not** a date printed in the document, and it predates the 19/11/2024 page: **it may be a translation of an earlier version**. Text extraction returned fragments in visual order (about 600 Arabic letters, no readable sentence about SMS codes), so **I could not verify that the Arabic text states what the English page states**. It is the **same publisher's translation, not an independent second publisher**. Treated as a **primary-source candidate for Arabic wording, unverified**: it needs a human Arabic reader against the dated English page. **No Arabic rule wording rests on it** |
| **Highway 6**: `https://www.kvish6.co.il/Messages.aspx` | **Yes: HTTP 200**, read | The operator's "Messages from Highway 6" page carries the fraud notice (heading "הודעות כוזבות בשם כביש 6") **with no date**, plus unrelated dated notices (road closures, a toll-rate notice). It says SMS messages and fake messages are being sent in the names of business and financial bodies; **payment on Highway 6 is made only in the personal area after full identification**; avoid entering personal details through links sent by SMS or email. **No domain or number in the notice.** It does **not** say whether the operator itself ever sends SMS, email or payment links |

### Does the Highway 6 statement give a distinguishing feature observable in message text alone?

**No, not on this evidence.** The proposition the page supports is about **where
payment happens** (the authenticated personal area), and a warning that personal
details should not be entered through SMS or email links. A rule needs a feature that
separates a **scam** message from a **genuine operator notice** by the message text
alone. The page does not say that genuine operator messages contain no link, no
payment request or no reference to the personal area; a genuine notice could well
point a customer to the personal area, and the page is silent on whether it ever
does. Without that statement, "claims to be Highway 6 + demands payment + contains a
link" cannot be shown to exclude genuine notices (FR-26-08), and a rule from it would
risk matching a real operator message. The publication date is also **still
unresolved**: neither page shows one. **Blocked** (§6 of
[proposed-tier-b-rules.md](proposed-tier-b-rules.md)).

## 1b. Reconciliation, round 15 (2026-11-26): the owner's Bank of Israel publications

The owner retrieved two Bank of Israel publications with readable Arabic HTML. **My
own attempt to download them directly returned a bot-challenge page for all four
URLs** (the files were not the publications and were set aside; no attempt was made to
get around the challenge). I then **read** the pages through the fetch helper, which
returns summaries and quotations of at most 125 characters. All four loaded as real
articles. **Consequence for the evidence procedure: no byte-exact copy and no SHA-256
of any source document exists.** What exists is a dated **extraction-notes** file
kept outside the repository (below). Its hash is the hash of my notes, **not** of a
source; the true archive copies are manual retrievals (§4, rows 9 and 10).

| Id | Publication | Versions read | Date printed on the page | Publisher(s) | Notes |
|---|---|---|---|---|---|
| **S-A** | *Joint press release: Israel Police and the Bank of Israel call on the public to pay attention to fraud and impersonation attempts* | Hebrew `https://www.boi.org.il/publications/pressreleases/62531` and **Arabic** (the page's own language-switcher URL, an Arabic slug under `/ar/publications/pressreleases/`). English not fetched | **Published 01/05/2023; last updated 04/05/2023** (printed; day/month order inferred, the page does not label it) | Bank of Israel and Israel Police as co-issuers; hosted on the Bank's site | The only publication in which a second body is named as issuer. A police-hosted copy was not retrieved, so it cannot yet be counted as an independent second publisher |
| **S-B** | *The Bank of Israel calls on the public to take note of attempts at fraud and misrepresentation* | **Arabic** `/ar/publications/pressreleases/6-3-24/`, **Hebrew** `https://www.boi.org.il/74682?culture=he`, **English** (the long slug URL the owner gave) | **Published 06/03/2024; last updated 10/03/2024** (printed on each version) | Bank of Israel | Three language versions of **one** publication |

**Independence.** Language versions are **not** independent publishers. S-A, S-B and
the warning page of §1 (last updated 19/11/2024) are all **Bank of Israel**
publications; S-A adds the Israel Police only as co-issuer of one document. The three
statements, May 2023, March 2024 and November 2024, **say the same thing**, which shows
the Bank's statement has been stable for at least eighteen months. That is durability, not
independence.

**What was read (our wording; short exact quotations are in the notes file).**

| Proposition | S-A (2023) | S-B (2024) | §1 warning page (2024) |
|---|---|---|---|
| Impersonators contact by **phone, SMS, email** | Yes | Yes | Yes |
| The impostor requests personal details, account or card details, **or the personal verification code** sent to the account holder's phone | **Yes, in Hebrew and Arabic** (quoted) | Implied by the no-request sentence | Implied by the no-request sentence |
| The Bank, commercial banks and card companies **will not ask** for personal or secret details, **including means of verification and identification such as an SMS containing a personal code** | Yes (the Arabic version also limits one sentence to a phone call the customer did not initiate) | **Yes, in Arabic and English** (quoted) | Yes |
| A fake letter "on behalf of" the Bank of Israel | Yes (sample letter) | **Yes** (quoted in Arabic and English) | n/a |
| **A transfer of money is requested "to ensure the customer can meet loan repayments"** | No | **Yes** (quoted in Arabic and English; the Hebrew sentence was summarised, not quoted) | No |
| Phone numbers or domains named | None | None | None |

**Does this settle the Arabic question?** Partly. **Arabic wording of the Bank's
statement can now be read in two Arabic HTML pages**, so the earlier statement that
"no Arabic primary source has been read" is **superseded** for the verification-code
proposition. Our Arabic **phrases** remain author-written (the Bank describes what
scammers ask; it does not publish scam wording). Its own terms, *personal verification
code* and *personal code* (Hebrew קוד אימות אישי and קוד אישי; Arabic رمز التحقق الشخصي and رمز
شخصي), have been **added to the proposal's request lexicons** and tested (round 15).
The Arabic **PDF** of §1a stays unread and is no longer needed for this purpose.

**Limits of this reading (stated, not hidden).** (1) The fetch helper summarises; its
quotations were not compared byte for byte with the pages. (2) The Hebrew wording of the
loan sentence was not quoted. (3) Day/month order of the dates is inferred from the
URL slugs (`6-3-24`, `06-03-24`, `14-2-2024`). (4) The linked `.docx` versions and the
parallel notice `/publications/pressreleases/62523/` were not read.

**Evidence record (outside the repository).**
`%LOCALAPPDATA%\phishguard-evidence\2026-11-26\extraction-notes-boi-2023-2024.md`,
SHA-256 `ad9b76ceaea4235c5235ba7a48c7ad9e40e13b5d95296e44f58bf63ecfc24cd5`
(**the notes, not a source copy**). The four challenge pages are in
`...\not-documents-challenge-pages\` and are not evidence of anything except the block.

### Does S-B support a separate, sufficiently distinctive loan-related pattern?

**Narrowly, yes as a described pretext; it is not enough to call it settled.**

- **What it supports:** criminals impersonating the Bank of Israel or banks ask the
  victim to **transfer money**, claiming the transfer is **needed to ensure the
  customer can meet loan repayments**; a fake letter "on behalf of" the Bank of Israel
  may accompany it; contact by phone, SMS or email; victims are chiefly elderly or
  vulnerable people.
- **A feature observable in text alone:** a message in a bank's voice that mentions a
  loan **and** asks the recipient to **transfer money** **and** gives verifying the
  ability to repay as the reason. That pretext is specific; an ordinary instalment
  reminder asks for no transfer.
- **What it does not state:** that a genuine bank **never** asks for a transfer in
  connection with a loan. The distinguishing feature is therefore the **pretext as the
  Bank describes it**, not a statement that genuine messages never mention transfers.
  FR-26-08 asks for a feature the source supports; the owner decides whether this meets
  it. **One publisher, one sentence, one date (March 2024): weaker than the
  verification-code proposition**, which has three dated statements.
- **Verdict:** drafted as **proposal 3** in [proposed-tier-b-rules.md](proposed-tier-b-rules.md)
  with counterexamples and tests, **for research and synthetic testing only**, and
  **explicitly weaker** than proposal 1. No Israeli Police or other independent source
  for the loan pretext was found.

## 2. Can a rule be written today?

**One proposal is drafted for the owner's review; no rule can be admitted** (the proposals, with their counterexamples and blockers, are in [proposed-tier-b-rules.md](proposed-tier-b-rules.md)). The table below is the round 13 assessment, kept for its blockers.

| Candidate | What blocks it | What would unblock it |
|---|---|---|
| **Bank of Israel, SMS and email pattern (tier B)** | (a) **No artefact**: no domain or number, so no tier A. (b) **Publication date**: the 19/11/2024 page is unambiguous; the 11/05/2026 page is not. (c) **Reuse basis**: the terms bar copying, publishing or distributing without prior written consent, and say nothing about quotation or citation. (d) **Channel scope**: the sentence "banks never ask for such details by **email**" is **email-specific and must not become an SMS rule**. What the pages do say about **SMS** is: do not connect to a bank account from a link in an SMS (page 1); do not provide details through links in SMS or WhatsApp messages (page 2); never share a verification code sent by SMS (page 1). (e) A **distinguishing feature** from genuine bank messages is not stated | The owner's reuse decision (facts and citation only, or written consent); resolve the date (§4); an SMS-scoped rule written only from the SMS statements; a documented distinguishing feature |
| **Highway 6 (tier B)** | **No date** on the page (the pack requires a publication date); **terms bar copying**; **no distinguishing feature** is documented; no domain or number to anchor a tier A rule | A dated copy supplied by the owner or the operator's statement of its own message practice; the operator's written approval or the owner's reuse decision |
| Israel Post | **403 on the official site**: nothing read. Secondary reports exist (leads only) | Manual retrieval (§4) |
| Israel Police | **Connection reset** on the official site: nothing read. Secondary reports exist (leads only) | Manual retrieval (§4) |
| Government services (National Insurance, tax) | National Insurance's English warning URL returned **404**; its home page loaded and lists **no fraud or phishing notice**. The National Cyber Directorate site returned **403** | Manual retrieval (§4) |

## 3. Reuse and licensing (nothing assumed)

- **Bank of Israel** (Terms of Use, last updated 17/02/2025): *"the user may not copy,
  publish, disseminate, transmit or sell any information made available [on] this
  site, without the prior written consent of the BOI"*; the content is the Bank's
  *"exclusive property"*; no sentence on quotation or citation. **A rule that bundles
  the Bank's wording would copy it.** Facts and a citation are a different matter, but
  that is a legal reading the owner must make, and I make none.
- **Highway 6** (terms of use): all content is the company's property; copying or
  other action needs its approval; approval is for personal use only, not commercial.
- **Press and security-vendor reports:** facts and citations only, never text.

## 3a. Reuse decision of the owner (round 14) and what remains uncertain

**Approved by the owner (internal research):** independently expressed **factual
descriptions** of what a source states, and **citations** (publisher, title, URL, date).
**Not permitted:** reproducing protected source expression, or distributing source
documents. **Where commercial reuse is uncertain, the candidate stays pending.** No
organisation is contacted.

| Source | Terms found | Reuse status | What would settle it |
|---|---|---|---|
| Bank of Israel | Terms of Use (updated 17/02/2025): no copying, publishing, disseminating or transmitting without the Bank's prior written consent; the content is its exclusive property; **no sentence on quotation or citation**. The page carries no separate reuse licence | **Internal research: approved (facts, own words, citation). Distribution inside a shipped product: PENDING.** Our lexicon phrases are **author-written**, not copied; the **proposition** is the Bank's; a legal reading is needed on whether basing a shipped rule on the Bank's published factual statement needs permission | Written permission from the Bank, or a reuse basis the owner accepts (for example a statement that its warnings may be cited). **Not requested** |
| Bank of Israel, round 15 publications (S-A, S-B) | Same site and Terms of Use as the row above; the pages carry no reuse licence and no quotation statement that I found | **Internal research: approved. Commercial distribution: PENDING** until a defensible reuse basis exists. **Permission request SUBMITTED by the owner on 26 November 2026** ([draft](bank-of-israel-permission-request-draft.md)). An **automated acknowledgment** confirming receipt and forwarding for processing was received. **That is not approval, not a licence and not a decision**; no substantive reply exists. Distribution stays PENDING. No further correspondence is authorized | The Bank's **written substantive** permission, or a legal reading the owner accepts |
| Highway 6 (Derech Eretz) | Terms of use: all content is the company's exclusive property; copying or other action needs its approval; approval is for personal, non-commercial use | **Internal research: approved. Distribution: PENDING** (a commercial product is outside the stated personal-use scope) | The operator's written approval, or the owner's reuse decision |
| Israel Police and Israel Post (gov.il pages) | **Not retrieved**; the gov.il terms were not read | **Unknown: pending** | Retrieve the pages (§4); read the gov.il terms of use; the owner decides |

## 4. Manual retrieval the owner may do (approved; exact URLs)

Save each as HTML or PDF from a browser, note the **URL, the date shown on the page
and the date you saved it**, and place the file **outside the repository** (for
example in `%LOCALAPPDATA%\phishguard-eval\sources\`). Do not open any link found in a
scam message.

| # | Exact URL | What is needed |
|---|---|---|
| 1 | https://www.gov.il/he/pages/police_7-12-21_cybercrime_israel_post_sms (**owner-identified; 403**) and https://www.israelpost.co.il/ (403) | Israel Post's own notice about fraudulent messages (look for a fraud, phishing or "beware" page), with its date, and any statement of **which channel** and **which message type** genuine Israel Post notices use, and whether genuine notices carry payment links |
| 2 | https://www.gov.il/he/pages/police_20_5_26_fishing (**owner-identified; 403**) and https://www.police.gov.il/ (connection reset) | The police press release or notice warning of SMS impersonating the police or the national traffic-fines centre, with its date; any statement of the **exact wording or numbers** it publishes |
| 3 | https://www.gov.il/en/departments/israel_national_cyber_directorate (403) and its Hebrew equivalent | The National Cyber Directorate's alert about toll-debt or fine SMS appearing inside an existing GOV.IL message thread (reported 2026-06-17 by the press: **a lead only**), with its date |
| 4 | https://www.btl.gov.il/ | The National Insurance Institute's own warning about phishing messages (reported by the press in April 2025: **a lead only**). The English URL found by search returned 404; the home page links no such notice, so a search on the site is needed |
| 5 | https://www.kvish6.co.il/ContentPage.aspx?Id=3779 | The page **loads**; it carries **no date**. Please record the date the operator published it (for example from its "Messages" listing at https://www.kvish6.co.il/Messages.aspx) and whether it permits quoting |
| 6 | https://boi.org.il/information/bank-paymnts/financial-education/campaigns/digital_scams_guide/phishing_digital/ | **Resolve the ambiguous date "11/05/2026"**: archived copies exist (a snapshot from 2026-02-14 is listed by the Internet Archive); open archived copies dated **between 2026-06 and 2026-10** and read the same line: if it already reads 11/05/2026 then, the date is **11 May 2026** |
| 8 | `https://www.boi.org.il/media/ymehbsew/` (the Arabic PDF; its full file name is the Hebrew title of the warning ending in "ערבית"; use the link on the English warning page) | **A fluent Arabic reader** to compare the PDF with the dated English page: does it state that banks never ask for an SMS verification code, and which version of the warning does it translate? Record any date printed in it |
| 7 | https://boi.org.il/en/terms-of-use/ | Whether the Bank of Israel's **written consent** (or a permitted-use statement) for quoting its warnings exists; the Terms page alone gives none |
| 9 | The four round 15 URLs (S-A Hebrew and Arabic, S-B Arabic, Hebrew and English; see §1b) | **Byte-exact archive copies**: from a normal browser use "Save page as" (HTML) for each, then in PowerShell `Get-FileHash -Algorithm SHA256 <file>`; record URL, the date printed and the date saved; keep the files outside the repository (for example `%LOCALAPPDATA%\phishguard-evidence\`). Automated download is blocked by a bot challenge |
| 10 | The same pages | **A fluent Arabic and Hebrew reader** to confirm the quotations in the notes file against the saved pages, the printed dates and their day/month order, and the Hebrew wording of the loan sentence |

## 4a. Outreach and partnership (round 16, 2026-11-26)

A structured plan for nine organizations, with an assessment of an Israel Police Telegram channel, is in
[outreach-partnership-plan.md](outreach-partnership-plan.md); Hebrew drafts in
[outreach-drafts-he.md](outreach-drafts-he.md) (the drafts in that file were not sent as written; the owner wrote and sent the e-mails below).

### Outreach log (owner-confirmed actions; T671)

| Date | Organization | Channel (as given by the owner) | Action | Response | What it is NOT |
|---|---|---|---|---|---|
| 2026-11-26 | Bank of Israel | E-mail (address held by the owner) | Permission request submitted | **Automated acknowledgment**: receipt, forwarded for processing | Not approval, not a licence, not a decision |
| 2026-11-26 | Israel National Cyber Directorate | E-mail to `119@cyber.gov.il` | Sent | None recorded | Not delivery confirmation, not a partnership, not API or data access |
| 2026-11-26 | Highway 6 (Derech Eretz) | E-mail to `pniot@dec-op.com` | Sent | None recorded | Same; not approval of reuse under the site's personal-use terms |
| — | Israel Post, Israel Police, Tax Authority, National Insurance, banks and card companies, IEC, telecom and delivery companies | — | **Pending; nothing sent** | — | — |
| 2026-11-29 | Israel National Cyber Directorate | Reply (as reported by the owner) | — | **No dedicated databases or APIs exist for this request** | Not a reuse permission; no data or API |
| 2026-12-01 | Highway 6 (Derech Eretz) | Reply (as reported by the owner) | — | **Declined internal data sharing**; directed us to public sources | Not a commercial reuse permission for its public site (personal-use terms still apply) |
| 2026-12-07 | Bank of Israel | Follow-up (sent by the owner) | Sent | Permission **still pending** | Not approval |

**Outcome (owner, 2026-12-07):** no response grants commercial reuse permission. The outreach and research cycle is
**closed**: no further organizational outreach or research. External sources stay a parallel, non-blocking track;
capabilities that need them are deferred without blocking the rest of the application.

Content of the sent e-mails, as stated by the owner: they asked for relevant factual information, commercial reuse
permission, anonymized evaluation examples and potential technical cooperation, and described **PhishGuard as a
temporary project name**. **I did not see the sent text**, and I did not verify either recipient address against an
official page: both are recorded **as supplied by the owner**. **Sending or an acknowledgment is never read as
permission, partnership, successful delivery or API authorization.** No further correspondence without the owner's explicit authorization.

### Primary-source retrieval for T667 (2026-11-26): National Insurance and Bank Leumi

Plain `curl` downloads (no browser emulation, no challenge), saved **outside the repository** in
`%LOCALAPPDATA%\phishguard-evidence\2026-11-26\t667\`. These are **byte-exact copies of what the server returned** to
that request; a browser may receive a different rendering. Text was extracted locally from the saved files.

| Publisher | Title (as printed) | Date printed | URL | SHA-256 of the saved file |
|---|---|---|---|---|
| National Insurance Institute (press releases) | הביטוח הלאומי מתריע על הודעת כזב (פייק) שנשלחת לאזרחים | **02.03.2026** | `https://www.btl.gov.il/About/newspapers/Pages/hodaaitonotfakesaagetari2026.aspx` | `0ed8969d3f6fbc0ee8447917eb3ceb71ff30d15f108d147f2465f03a5fc0c685` |
| National Insurance Institute (news) | שימו לב! - הודעה כזב (פייק) מופצת בשם הביטוח הלאומי | **28.07.2025** | `https://www.btl.gov.il/About/news/Pages/ArchiveFolder/2026/FakeNewsNachotMaytzgim0728-6513.aspx` | `7611fca483f7e72809e5aa6aca024f9b92f2104e04230163cdacd58a893230cf` |
| Bank Leumi | אמצעי זהירות כנגד Phishing בלאומי | **not shown** (mentions Internet Explorer 7 and 8: old text) | `https://www.leumi.co.il/he/Articles/9596` | `d206702c804f26c330262e20b43ff2e174175790c624b11de9cc2fb2db2d8c50` |
| Bank Leumi | הגנת הסייבר בלאומי | **not shown** | `https://www.leumi.co.il/he/Articles/46751` | `0beb2ebd1ed4176a0ab45aa950cc20129bf199065ec4209ddf7d055a402c2729` |

The English BTL URL found by search returned **404** (kept apart under `not-documents\`; it is not evidence).

**What the pages state (summarized in our words; short quoted terms only):**
- **BTL, 2 March 2026:** a fake message about war-related grants is circulating. To avoid phishing: a real message
  comes from **"BituahLeumi"**; its web address always **ends in Gov.il**; BTL also always informs through the
  personal area ("Letters" tab); one can verify through **\*6050** or the site's human chat; BTL **does not ask for
  credit-card details to transfer benefits**. It also lists its official social channels, including a **Telegram** channel (BTL's, not the police's).
- **BTL, 28 July 2025:** a fake message was distributed in its name; it does not come from BTL. **No description of the message.**
- **Leumi 46751:** the bank **never sends e-mail or SMS to update personal details** (user name, account or card
  details); **do not give a verification code** to anyone, even someone presenting as a bank representative; the bank's login address is `hb2.bankleumi.co.il`; report to `abuse@bll.co.il`.
- **Leumi 9596:** Leumi sends **Hebrew-language** e-mail or SMS with a link to an address that contains
  **bankleumi.co.il / leumi.co.il**; it does not send requests to update identification or personal details; signs of
  fraud: an explicit request to send identification details by e-mail or SMS, urgency with a threat to service, spelling errors; phone \*5522.

**Effect on proposals.** Leumi 46751 is an **independent publisher** (a commercial bank, not the Bank of Israel) for
the core of **Proposal 1** (no one, including a bank representative, should be given a verification code). It is
undated, so its stability over time is unknown. BTL 2 March 2026 supports a **narrow tier B candidate** ("a message in
National Insurance's name asking for card details to pay a benefit"), **not drafted this round**; it would need the
same admission steps. **No rule is admitted or changed by this retrieval.** Reuse: BTL and Leumi terms were **not read**; distribution is pending for both.

### Sender names and legitimate domains are observations, never authenticity conclusions

Statements such as "a real message comes from BituahLeumi", "our address ends in Gov.il" or "Leumi links contain
leumi.co.il" are recorded as **legitimate-format observations** by the publisher about **its own** messages. They are kept
**separate** from any conclusion about a particular message:

1. A displayed **sender name can be forged**, and a fake message can sit in the same thread as genuine ones (the INCD
   display-exploitation warning, §5, secondary). So a matching sender name or domain **never** makes a message genuine,
   and the engine has **no** "genuine", "verified" or "safe" outcome (SC-26-6; the pack schema has no such field: test in `pack_test.dart`).
2. The **absence** of the stated sender name or domain is at most a **cue described by the publisher**; it becomes a rule
   condition only through the ordinary tier B admission path (distinguishing feature, rule-admission set, owner review).
3. These observations are stored in this register only, never in a pack, until a rule that uses them is admitted.
   Domain ownership claims stay in the separate ownership-evidence track (G-006-6), which they do **not** satisfy.

New primary pages **read** in round 16 (fetch helper): Highway 6 fraud notice and contact page; Bank Leumi pages 9596 and 46751 (both undated; now also saved and hashed above).
In round 16, everything for the Cyber Directorate, Israel Post, Israel Police, Tax Authority, BTL and IEC was **secondary or not retrieved** (BTL since retrieved, above)
(gov.il and several sites refused automated access; no workaround attempted). New leads, **not evidence**:
BTL warning of 2 March 2026 (now retrieved, above), the INCD
online report service page, the INCD "SCAN MY SMS" tool (name only), the official Israel Police WhatsApp channel
(unverified from a police page). **No official Israel Police Telegram channel was found.** Browser-save task: T667.

## 5. Secondary leads (never citations, never rules)

Press and vendor reports describe: fake traffic-fine SMS impersonating the police
and the traffic-fines centre, appearing inside a genuine GOV.IL thread; lookalike
Israel Post domains and spoofed sender names; parcel and customs-fee texts;
National Insurance "unusual activity" phishing. **None of these is a primary
source.** Their details (domains, amounts, dates) are **not** reproduced here,
because reproducing a press summary as if it were evidence is what the admission
rule forbids. The Unit 42 smishing report and its GPL-3.0 indicator repository
(one Israel Post-branded indicator) remain a lead needing the owner's licence
decision; Bit and PayBox guidance and Arabic-language campaigns have **no
primary source found**.

## 6. Verdict for G-006-3 planning

Realistic first admissions are **few**: at most one bank-sector tier B rule (after
the date, reuse and channel-scope questions) and whatever the manual retrieval in §4
yields. Tier A needs a primary source that **publishes an artefact**; **none of the
four pages read does**. This is stated now so the release claim is limited to what
is real.
