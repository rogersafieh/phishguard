# Source acquisition: organizational outreach and data-partnership plan (Feature 006)

**Status, 2026-11-26.** Research accepted by the owner (round 17), subject to the source-verification limits below. **Sends since then are owner actions, logged in [source-register.md](source-register.md) §4a (Bank of Israel, INCD, Highway 6); everything else is pending.** At the time of writing: **nothing was sent. No contact address was invented. No private
customer information was collected. No API access is assumed.** This runs **in parallel** with product
development; **no implementation task waits for any reply** (see §9). Hebrew drafts:
[outreach-drafts-he.md](outreach-drafts-he.md) (all **NOT SENT**; contact fields are placeholders).

**Already recorded.** The Bank of Israel permission request was **submitted by the owner and acknowledged
automatically on 26 November 2026**. The acknowledgment is not approval ([source-register.md](source-register.md) §3a, T657/T658). No other organization has been contacted.

## 1. Method and limits of this research

- Search results (several are news pages, i.e. **secondary** sources) plus pages actually read through the
  fetch helper. Every `gov.il` page, `israelpost.co.il`, `police.gov.il` and the DHL page **failed** (403,
  connection reset or timeout). I made **no workaround attempt**. So for the Cyber Directorate, Israel Post,
  Israel Police and the Tax Authority **no primary page was read this round**; what is below for them comes
  from search-result summaries and news and is labelled that way.
- "Read" means the fetch helper returned page text (summaries and quotations, never a byte-exact copy). No
  archive or hash exists for any page here; the evidence procedure (copy outside the repository, URL, date,
  SHA-256, language versions are not independent publishers) applies before any rule uses a fact.
- A contact channel appears below **only** if an official page or a result describing one printed it. Where
  I could not see an official page, the channel column says **"to be verified on the official site"**, never a guess.
- Dates are as printed by the source; where unknown, "not shown".

## 2. Priority order and why it is workable

| # | Organization | Why this rank (your order) | What it can uniquely give | Primary source read this round |
|---|---|---|---|---|
| 1 | Israel National Cyber Directorate (INCD) | Receives the 119 reports; publishes warnings; the only body that sees campaigns across all impersonated brands | Campaign descriptions, indicator guidance, possibly an authorized reporting or indicator-sharing arrangement | **No** (gov.il 403) |
| 2 | Israel Post | Most-impersonated delivery brand | Legitimate SMS formats and domains; its own list of known fake domains | **No** (403) |
| 3 | Israel Police | Receives fraud complaints; issued 2021 Israel Post warning (secondary) | Campaign list, the 2023 joint notice's police copy, possible anonymized complaint examples | **No** (reset) |
| 4 | Highway 6 (Derech Eretz) | Pattern documented, but no distinguishing text feature (Proposal 2 blocked) | Statement of what a genuine Highway 6 message looks like | **Yes** (two pages) |
| 5 | Israel Tax Authority | Frequently named as impersonated (secondary) | Genuine notice formats | **No official warning found** |
| 6 | National Insurance Institute (BTL) | Has issued official fake-message warnings, most recently 2 March 2026 (search result of its own page) | Its genuine sender name and domain rule | **No** (URL 404 in the helper; found by search) |
| 7 | Banks and credit-card companies | Most impersonated sector (secondary: Globes citing Check Point) | Bank-voice formats, joint sector fraud information | **Yes** (Bank Leumi, two pages) |
| 8 | Israel Electric Corporation (IEC) | Repeated documented campaigns (2021; July 2026 per one news article) | Its genuine message format | **No** (homepage had no content) |
| 9 | Telecom operators and delivery companies | Carry the SMS; regulator reform on sender identification (secondary) | Sender-identification data; delivery brand formats | **No** (DHL timed out) |

## 3. Organization findings

Notation: **P** = primary page read; **S** = secondary (news or search summary); **NR** = not retrieved.

### 3.1 Israel National Cyber Directorate
- **Contact channels.** Hotline **119**, 24 hours (S: several news items and a search summary). An official
  online report form exists on gov.il, service page **"דיווח על אירוע סייבר"**
  (`https://www.gov.il/he/service/cyber-event-report`, **found by search, NR**), which per the summary accepts a
  screenshot, plus a WhatsApp reporting channel ("CyBot") and an e-mail route (**address not seen; verify on
  the page**). The page says the centre does not replace a police report.
- **Campaigns.** Fake Home Front Command SMS with a malicious link; the "Netanyahu is dead" and fake "shelter
  app" wave; government-style SMS exploiting how SMS names display (not a gov.il breach). All **S**, dates not confirmed.
- **Legitimate formats / domains.** Not retrieved. A public checking tool named **"SCAN MY SMS"** is
  recommended in news (S); **its address was not found** and the host I guessed did not resolve, so I record the name only.
- **Indicators / API.** None found. The 119 volume figures (26,500 reports in 2025; about 1,300 since the
  start of an operation, 77% phishing) are **S** and unverified.
- **Partnership angle.** Ask whether INCD publishes or will share (a) dated campaign descriptions, (b) known
  malicious domains or sender patterns in a form we may cite, (c) a route to evaluate our **on-device** engine
  against reported fakes without receiving victim data. INCD is the **best first approach**.

### 3.2 Israel Post
- **Contact channels.** **To be verified on israelpost.co.il** (page not retrievable).
- **Campaigns.** Repeated package or customs-fee SMS with look-alike domains; a 2021 police warning (S).
- **Authorized domain.** `israelpost.co.il` is the name several Hebrew news pages give (S, not a primary
  statement). Look-alike examples in the press are **not** recorded here as indicators.
- **Legitimate SMS format.** Not retrieved. One report says official bodies do not ask you to link a
  payment service to release a parcel (S).
- **Partnership angle.** Ask for a primary statement of genuine formats and domains. This is the single
  most valuable unknown for the delivery family, and it is what could make a **delivery rule** distinguishable from legitimate parcel SMS.

### 3.3 Israel Police
- **Contact channels.** **To be verified on police.gov.il** (page not retrievable). The 2021 notice advised
  forwarding to a reporting address (S); **I do not record the address**.
- **Campaigns.** Co-issuer of the 1 May 2023 joint notice with the Bank of Israel (already in the register;
  police copy not retrieved). The 20 May 2026 page remains unread (403).
- **Social channels, including Telegram: see §6.**
- **Partnership angle.** Ask for the police copy of existing notices, a campaign list, and whether
  complaint examples can be provided **only** in the redacted form in §7.

### 3.4 Highway 6 (Derech Eretz) — **P**
- `https://www.kvish6.co.il/ContentPage.aspx?Id=3779`, title "false messages in the name of Route 6", **no date shown**:
  fake SMS and messages in the names of businesses and financial bodies, including Route 6, try to obtain
  personal details or payment means; the operator works with enforcement authorities; payment is made **only in
  the personal area after full identification**. **No domain, sender name or message wording is stated.**
- **Contact.** The site's contact form is `https://www.kvish6.co.il/ContactUs.aspx` (P; the page also lists a
  public-complaints anchor). Phone numbers appeared **only in a model summary of a truncated page**, so they are
  **not recorded**; verify on the live page. No e-mail printed.
- **Authorized domain.** The payment login host seen on the contact page is `service.kvish6.co.il` (P). The
  North Route 6 concession is a **separate company** (the page says so), so any request must name the right operator.
- **Terms.** Site terms exist (not read); earlier register finding: personal, non-commercial approval only.
- **Partnership angle.** One question: *what does a genuine Highway 6 message look like, and does it ever
  carry a link?* Without that, no rule is possible (Proposal 2 stays blocked).

### 3.5 Israel Tax Authority
- No **official** warning was found by two searches (English and Hebrew); news items mention impersonation
  of the Authority and an "urgent 72-hour" message (S, content truncated). **I do not assert a documented campaign.**
- **Contact channels / domains.** To be verified on the official site. The gov.il suffix rule is stated by
  **BTL** for itself, not for the Tax Authority.
- **Partnership angle.** Low priority; ask whether it has a public statement of how it contacts taxpayers.

### 3.6 National Insurance Institute (BTL)
- Found by search: **"The National Insurance warns of a fake message sent to citizens"**, dated **2 March 2026**
  (its own site; the helper's fetch of two URLs returned 404, so **not read**). Per the summary: genuine
  messages come from the sender name **"BituahLeumi"**, links end in **gov.il**, notices also appear in the
  "Letters" tab of the personal area, it never asks for card details to transfer money, verification line
  **\*6050**. **Treat all of that as "reported by search summary, to be confirmed on the page".**
- A second warning (spoofed "unusual activity" site) is reported by Ynet (S).
- **Value.** This is the **only organization found that states a genuine sender name and a domain rule**;
  that is exactly what a legitimate-versus-fake distinction needs. **Priority upgrade candidate** for the
  evidence procedure: save the page from a browser (T656-style).

### 3.7 Banks and credit-card companies — **P (Bank Leumi)**
- **Bank Leumi** (`leumi.co.il/he/Articles/9596` and `/46751`, no date shown): contacts printed on the page:
  phone **\*5522** and **abuse@bll.co.il** (24-hour cyber-protection unit). It says it sends Hebrew e-mail or
  SMS containing a link whose address includes bankleumi.co.il or leumi.co.il; never asks to update
  identification or personal details via a site or app; users must not give verification codes to anyone
  (consistent with Proposal 1). The impersonation examples there are **screenshots with no text**.
- **Sector level.** Globes (S) reports a rise of over 340% in malicious SMS aimed at Israel from March 2025
  (Check Point) and that financial firms are the most impersonated. **Not verified.**
- **Other banks / card companies.** Not retrieved this round; **their addresses are not recorded**.
  Unresolved: whether a sector body (for example the banks' association) holds joint fraud information.
- **Partnership angle.** Per-bank requests are low-yield. Better ask the **Bank of Israel** (already submitted)
  and any **sector body** first; then individual banks with the same "genuine format" question.

### 3.8 Israel Electric Corporation
- **Campaigns (S only).** 2021 "settle your debts" SMS to a fake payment page (JPost, 15 July 2021, with Imperva
  domain list); refund-lure SMS (Kikar, shows 24.07.26). The articles quote the company: genuine messages
  include the **contract number** and the only valid link is its official website; it never sends such refund
  messages; hotline **103** (S, **not verified** on its site).
- **Authorized domain.** Not stated in anything retrieved. The company's own site returned only a title.
- **Partnership angle.** Ask for a primary fraud notice and the genuine message format. The "contract number
  in the message" cue is a possible distinguishing feature but is **secondary and unverified**.

### 3.9 Telecom operators and delivery companies
- **Regulator (S).** The Ministry of Communications ran a 2022 hearing on reducing phishing messages and later
  announced identification duties for mass SMS senders (strong verification, limits on prepaid sending). **Whether
  the rules are in force is not confirmed.** If in force, operators may hold sender-identification data, but
  that data concerns senders and subscribers and is **not something we may request or receive**.
- **Delivery companies.** DHL Israel has a fraud-awareness page (**not read**, timed out). Other carriers not researched.
- **Partnership angle.** Ask only for **public** statements of their genuine SMS formats and domains.

## 4. What none of this gives us yet (honest summary)

| Needed for a rule | Source status |
|---|---|
| A dated, primary statement of a pattern | Bank of Israel (read), Highway 6 (read), Bank Leumi (read) |
| A primary statement of a **genuine** message format (what to exclude) | **Only BTL** (via search summary, not read) and Bank Leumi's link-domain statement |
| Independent publishers per pattern | Still **one per pattern** |
| Retrieved, hashed copies | **None** |
| Anything about Israel Post, Police, Tax Authority, INCD, IEC primary pages | **Not retrieved** |

No new rule is proposed by this round, and no existing proposal changes. **Do not write unsupported rules.**

## 5. Authorized APIs and indicator feeds

I found **no** public API, open-data feed or indicator list from any of the nine. **No API access is assumed.**
Each draft asks only whether one exists and on what terms. Features 005's already-reviewed public feeds are a separate track.

## 6. Official Israel Police Telegram channel: candidate assessment

- **Not confirmed.** Two searches (English and Hebrew) found **no official police page that names a Telegram
  channel**. They found an **official verified WhatsApp channel** ("דוברות משטרת ישראל", about 141–142 thousand
  followers, described as the Israel Police's official channel; not retrieved from a police page, so itself to be confirmed).
- **Impersonation risk.** A news item (Walla) refers to a Telegram profile labelled "דוברות משטרת ישראל" **as part
  of a suspect's conduct, not as an official channel**. A Telegram handle bearing the police name is therefore **not** proof of officialness.
- **Rule.** Do **not** treat any Telegram channel as a primary source until an **official police page**
  (police.gov.il or gov.il) states its handle. Do **not** join, scrape or monitor any channel without the owner's
  approval; Telegram terms and any police reuse terms are unread.
- **If verified.** It would be a **primary-source candidate for campaign warnings** (dated posts by the
  publisher), subject to the same evidence procedure (manual copies, hashes) and the same reuse question as the other police material.
  The WhatsApp channel is a candidate on the same terms. **Task T670.**

## 6a. Legitimate-format knowledge we actually hold

| Organization | Genuine format statement | Strength |
|---|---|---|
| BTL | sender "BituahLeumi", links end in gov.il, notices in the "Letters" tab, never asks for card details | S (search summary of its own page) |
| Bank Leumi | links contain bankleumi.co.il or leumi.co.il; never asks to update personal details; never wants a verification code | **P** |
| Israel Post | `israelpost.co.il` named by news | S |
| IEC | contract number included; only official site link | S |
| Highway 6 | payment only in the personal area; no domain | **P** (partial) |
| Others | none | none |

## 7. Anonymized legitimate and fraudulent SMS: what we may ask for and what we may not

**Purpose:** an **independent evaluation set** (needed by FR-26-08 and T446). The rule-admission set must be
**separate from** any examples used to write a rule (an organization's samples used to write a rule cannot also
be its evaluation).

**Ask for (organization-supplied only):**
1. **Template-level legitimate formats**: the organization's own wording templates with variable fields
   shown as placeholders (name, amount, tracking number). This is **not customer data**.
2. **Previously published or already-public fraudulent examples** (for example the screenshots in its own warning pages), with the right to evaluate against them.
3. For INCD or Police only, if they choose: a **small set of redacted fraudulent texts** in which phone
   numbers, names, ID and account numbers are removed or replaced **by them** before leaving their systems.

**Will not ask for or accept:** any message from a named customer or member of the public; unredacted
content; phone numbers, names, IDs, card or account details; telecom subscriber or traffic data; any set the
sender has not confirmed is lawfully shareable. **We do not collect from the public**, we never ask users to submit messages (the product keeps
processing on-device and persists nothing), and a received set would be stored **outside the repository**, hashed,
used only in evaluation (never shipped), and described in the register with its origin and redaction statement.

**Legal basis:** privacy and data-sharing law for the receiving and the sending side was **not researched
here**; the owner should take legal advice before any exchange. Each draft is therefore written so the
organization decides what it can share and under which terms.

## 8. Outreach sequencing (owner decides every step; nothing is authorized yet)

| Wave | Organizations | Rationale |
|---|---|---|
| 0 (done) | Bank of Israel, submitted 26 Nov 2026, automated acknowledgment only | Wait; **no second message** without authorization |
| 1 | INCD, Israel Post, Israel Police | Highest information value; INCD and Police are also potential evaluation partners |
| 2 | National Insurance, Highway 6, any banking-sector body | Smaller, already have partial primary statements |
| 3 | Tax Authority, IEC, individual banks and card companies, telecom and delivery companies | Narrower or secondary-only; ask after Wave 1 clarifies the common reuse model |

**Before any send:** confirm each address on the **official site** (never from a news article or this document);
the owner supplies the sending identity; keep replies out of the repository if they hold anything private;
record in the register date sent, channel, and response. If the Bank of Israel's reply sets a reuse model,
reuse the same framing for the others.

## 9. Not blocking product work

Nothing in Feature 006's engine, its synthetic tests, Feature 005 or the application depends on a reply.
Outreach outcomes can only **add** admitted sources later; absence changes nothing built. Tasks T659 and T666 to T671 (tasks.md) are **owner-gated or
documentation only** and carry no dependency from any implementation task.

## 10. Risks

- **Looking like a request for data:** drafts ask for facts and permission, not victim data.
- **Reuse pending:** a reply may refuse; the product then keeps those facts out.
- **Impersonation of ourselves and of the channels:** use only addresses verified on official sites.
- **Stale search summaries:** several figures above come from search summaries; none is used as evidence until a retrieved copy exists.
