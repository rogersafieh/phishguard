// The adversarial corpus for the URL engine.
//
// Three lists, each with a different obligation, because the two ways this
// feature can fail are not symmetrical:
//
//   ADVERSARIAL — must produce at least one `suspicious_indicator`.
//                 A miss here is a false negative: a real trick went unnoticed.
//   LEGITIMATE  — must produce ZERO `suspicious_indicator`s.
//                 A hit here is a false positive, which is the more damaging
//                 failure: it teaches people to distrust the tool, and it is
//                 exactly what the owner's rules 1-3 forbid.
//   PROSE       — must produce ZERO urls at all. Ordinary Hebrew, Arabic and
//                 English sentences that happen to contain dots.
//
// KNOWN_GAPS is separate and deliberate: cases M1 provably cannot catch,
// pinned to their CURRENT behaviour so the day a later milestone fixes one,
// the test fails and someone has to notice.
//
// Every URL below is a construction for testing. The "legitimate" entries use
// real, well-known addresses precisely because a false positive on a real
// bank or government site is the failure that matters.

import { BRANDS } from '../../src/url/index.ts';
import type { BrandRecord } from '../../src/url/index.ts';

export interface Case {
  /// The message text, as a user would paste it.
  readonly text: string;
  /// What this case is pinning down.
  readonly why: string;
  /// For adversarial cases: the code that must fire.
  readonly expect?: string;
}

/// Must each produce at least one `suspicious_indicator`.
export const ADVERSARIAL: readonly Case[] = [
  {
    text: 'לקוח יקר, חשבונך נחסם. אמת כאן: https://bankleumi.co.il@evil.ru/verify',
    why: 'userinfo makes the link read as the bank while opening evil.ru',
    expect: 'userinfo_present',
  },
  {
    text: 'https://user:pass@evil.com@bank.co.il/ — שים לב',
    why: 'double @; the shipped Dart client drops this URL entirely (research §1 D2)',
    expect: 'userinfo_present',
  },
  {
    text: 'דחוף! היכנסו ל http://bank.co.il.evil.ru/login',
    why: 'a complete domain name hidden in the subdomain',
    expect: 'embedded_domain_in_subdomain',
  },
  {
    text: 'משלוח ממתין: https://israelpost.co.il.verify-pay.top/he',
    why: 'the Israeli delivery-scam shape: real brand domain as a subdomain',
    expect: 'embedded_domain_in_subdomain',
  },
  {
    text: 'Account alert https://раypal.com/login',
    why: 'two Cyrillic letters inside a Latin word — a homograph',
    expect: 'mixed_script_label',
  },
  {
    text: 'عزيزي العميل، تم تعليق حسابك: https://paypaӏ.com/secure',
    why: 'homograph inside an Arabic message',
    expect: 'mixed_script_label',
  },
  {
    text: 'אימות: https://bank‮moc.li‬/pay',
    why: 'bidi override reverses how the host reads on screen',
    expect: 'bidi_control_in_url',
  },
  {
    text: 'עדכון פרטים: http://192.0.2.10/bank/login',
    why: 'a bare IP address has no registered owner to check',
    expect: 'raw_ip_host',
  },
  {
    text: 'Click http://0x7f.0.0.1/admin now',
    why: 'hex-encoded IP; only canonicalisation reveals 127.0.0.1',
    expect: 'raw_ip_host',
  },
  {
    text: 'الدفع هنا https://mail.gov.il.secure-login.xyz/ar',
    why: 'gov.il embedded in a subdomain of an unrelated registrable domain',
    expect: 'embedded_domain_in_subdomain',
  },
];

/// Must each produce ZERO `suspicious_indicator`s.
export const LEGITIMATE: readonly Case[] = [
  {
    text: 'פרטים באתר https://www.gov.il/he/service/renew-passport',
    why: 'a real government service URL',
  },
  {
    text: 'כניסה לחשבון: https://www.bankleumi.co.il/',
    why: 'a real bank, co.il — the registrable domain must come out right',
  },
  {
    text: 'ההזמנה שלך https://bit.ly/3xYzAbC',
    why: 'RULE 3: shortened is NOT evidence of phishing',
  },
  {
    text: 'Doc: https://docs.google.com/document/d/1A2b3C4d5E6f7G8h9I0jKlMnOp/edit',
    why: 'RULE 3: a random-looking identifier is NOT evidence of phishing',
  },
  {
    text: 'https://www.amazon.com/dp/B0CX23V2ZK?ref=sr_1_3&qid=1764000000',
    why: 'RULE 3: opaque query parameters are NOT evidence of phishing',
  },
  {
    text: 'האתר https://xn--4dbrk0ce.xn--4dbrk0ce/',
    why: 'RULE 3: punycode is NOT evidence; this is a Hebrew IDN',
  },
  {
    text: 'ראו https://ישראל.ישראל/ לפרטים',
    why: 'a Hebrew domain written in Hebrew: single script, entirely normal',
  },
  {
    text: 'Read https://en.wikipedia.org/wiki/Phishing',
    why: 'plain English URL with a path',
  },
  {
    text: 'Mail: https://mail.google.com/mail/u/0/#inbox',
    why: 'a fragment is not a finding',
  },
  {
    text: 'الأمم المتحدة https://www.un.org/ar/about-us',
    why: 'Arabic message, Latin domain, nothing suspicious',
  },
  {
    text: 'Status page http://example.com/status',
    why: 'plain http is an observation, never an indicator on its own',
  },
  {
    text: 'Internal: https://a.b.c.example.com/dashboard',
    why: 'deep subdomains alone are an observation, not an indicator',
  },
  {
    text: 'תשלום ארנונה https://www.tel-aviv.gov.il/Residents/Pages/Arnona.aspx',
    why: 'hyphenated municipal domain under gov.il',
  },
  {
    text: 'Track at https://parcelsapp.com/en/tracking/RR123456789IL',
    why: 'tracking code in the path is an identifier, not a signal',
  },
];

/// Must each produce ZERO URLs: ordinary prose that contains dots.
export const PROSE: readonly Case[] = [
  { text: 'הפגישה נקבעה ל-15/03/2026 בשעה 9:00', why: 'a date is not a URL' },
  { text: 'גרסה 2.0.1 שוחררה אתמול', why: 'a version number is not a URL' },
  { text: 'ת.ד. 1234, תל אביב', why: 'a Hebrew abbreviation is not a URL' },
  { text: 'يرجى الدفع 150 د.إ قبل الموعد', why: 'Arabic abbreviation, not a URL' },
  { text: 'Please email user@example.com for details', why: 'an email address is not a URL' },
  { text: 'See section 3.b of the agreement', why: 'section numbering is not a URL' },
  { text: 'The file report.pdf is attached', why: 'pdf is not a public suffix' },
  { text: 'סה״כ 1,250.50 ש״ח', why: 'a decimal amount is not a URL' },
];

/// Shapes that legitimately trigger an indicator.
///
/// These are not bugs to be silenced, and they are not "legitimate corpus"
/// entries either: the indicator is correctly describing the structure. They
/// are recorded so the false-positive mode is a known, documented property
/// with a test behind it, rather than a surprise in the field. Each one is
/// why `embedded_domain_in_subdomain` is an indicator — a reason to look —
/// and never a verdict.
export const DOCUMENTED_FALSE_POSITIVE_MODES: readonly Case[] = [
  {
    text: 'https://www.example.com.edge.acme-cdn.net/assets/app.js',
    why: 'a CDN that is NOT in the Public Suffix List produces the same shape ' +
      'for a perfectly ordinary customer site',
    expect: 'embedded_domain_in_subdomain',
  },
  {
    text: 'https://www.example.co.il.proxy.internal-gateway.net/',
    why: 'a reverse proxy in front of a real site looks identical to the rule',
    expect: 'embedded_domain_in_subdomain',
  },
];

/// The other half of the CDN story: providers that DO list themselves in the
/// Public Suffix List are handled correctly with no special case.
///
/// `cdn.cloudflare.net` is a listed public suffix, so
/// `www.example.com.cdn.cloudflare.net` has registrable domain
/// `com.cdn.cloudflare.net` and nothing is "embedded" in its subdomain at
/// all. This is the list doing exactly the work it exists to do, and it is
/// worth a test because it is also the reason the false-positive mode above
/// is narrower than it first looks.
export const PSL_RESOLVES_THESE: readonly Case[] = [
  {
    text: 'https://www.example.com.cdn.cloudflare.net/assets/app.js',
    why: 'cdn.cloudflare.net is a listed suffix, so this is not an embedded domain',
  },
  {
    text: 'https://my-project.pages.dev/',
    why: 'pages.dev is a listed suffix; the project is the registrable name',
  },
];

/// Cases the engine cannot catch yet, each `todo`-tested against the
/// behaviour a later milestone owes.
///
/// M2a changed WHY two of these are open. The matching algorithm now handles
/// both — proven in `brand.test.ts` by injecting a registry — so what blocks
/// them is EVIDENCE, not code: neither `apple.com` nor `bankleumi.co.il` has
/// cleared the owner's two-source bar. See
/// src/url/data/brands/RESEARCH_TARGETS.md.
export const KNOWN_GAPS: readonly Case[] = [
  {
    text: 'Sign in https://аррӏе.com/login',
    why: 'all-Cyrillic homograph of apple.com: a single-script label, so ' +
      'script mixing cannot see it. M2a CAN match this (skeleton of the raw ' +
      'label), but apple.com has no verified evidence yet — crt.sh was ' +
      'unreachable, so no independent source could be recorded.',
  },
  {
    text: 'כניסה https://bank-leumi-secure.xyz/login',
    why: 'combosquatting: structurally an ordinary domain. Needs token ' +
      'matching against distinctiveTokens, deferred to M2b.',
  },
  {
    text: 'עדכון https://bankleurni.co.il/',
    why: 'rn/m substitution. M2a CAN match this — UTS-39 maps m to the ' +
      'sequence rn, so bankleumi and bankleurni share a skeleton — but ' +
      'the anchor it needs is bankleumi.co.il specifically, and that is ' +
      'the one Leumi domain still short of an independent publisher. ' +
      'The bank\'s own 2024 ת087 filing names leumi.co.il, matching the ' +
      'Zahav page, so leumi.co.il cleared independence and bankleumi.co.il ' +
      'did not — and `leumi` is a different skeleton from `bankleurni`, so ' +
      'that does not help here. Both domains also still await review.',
  },
];

// ---------------------------------------------------------------------------
// M2a: brand attribution and impersonation
// ---------------------------------------------------------------------------

/// Hosts that imitate a VERIFIED registry brand. Each must produce the named
/// indicator.
///
/// Every anchor used here cleared the two-source evidence bar, so these are
/// detections the shipped registry really makes — not demonstrations with an
/// injected registry.
export const BRAND_ADVERSARIAL: readonly Case[] = [
  {
    text: 'עדכון פרטים דחוף: https://rnercantile.co.il/login',
    why: 'rn/m substitution on Mercantile Discount Bank: same-script, pure ' +
      'ASCII, invisible to script-mixing — caught because UTS-39 maps m to rn',
    expect: 'brand_confusable_host',
  },
  {
    text: 'חשבונך נחסם https://bankhapoalirn.co.il/verify',
    why: 'rn/m substitution on Bank Hapoalim',
    expect: 'brand_confusable_host',
  },
  {
    text: 'Account locked: https://bankjerusalern.co.il/secure',
    why: 'rn/m substitution on Bank of Jerusalem, English message',
    expect: 'brand_confusable_host',
  },
  {
    text: 'לקוח יקר https://discountbаnk.co.il/he/login',
    why: 'Cyrillic а inside Discount Bank: the canonical host is punycode, so ' +
      'this is only detectable by skeletonising the host as written',
    expect: 'brand_confusable_host',
  },
  {
    text: 'عزيزي العميل، سجل الدخول: https://fіbi.co.il/ar',
    why: 'Cyrillic і inside the First International Bank name, Arabic message',
    expect: 'brand_confusable_host',
  },
  {
    text: 'Verify now https://оnezerobank.com/login',
    why: 'Cyrillic о leading One Zero Digital Bank',
    expect: 'brand_confusable_host',
  },
  {
    text: 'אימות: https://בָּנק.co.il/',
    why: 'a Hebrew .il label carrying niqqud, which ISOC-IL rules §5.3 forbid ' +
      'in a Hebrew domain name, so the displayed name could never have been ' +
      'registered',
    expect: 'invalid_hebrew_il_label',
  },
];

/// Must each produce ZERO indicators. The false-positive corpus for M2a.
export const BRAND_LEGITIMATE: readonly Case[] = [
  {
    text: 'כניסה לחשבון https://www.fibi.co.il/private',
    why: "a verified brand's own domain: attribution, never an indicator",
  },
  {
    text: 'https://www.mercantile.co.il/en/',
    why: "a verified brand's own domain, from the other published source",
  },
  {
    text: 'https://online.fibi.co.il/wps/portal/FibiMenu/HomeEN',
    why: 'a subdomain of a verified brand domain is still that brand',
  },
  {
    text: 'כניסה https://www.bankleumi.co.il/',
    why: 'LISTED but under-evidenced: must never be reported as an imitation ' +
      'of its own brand, and must produce no attribution either',
  },
  {
    text: 'https://www.leumi.co.il/he',
    why: "the same brand's other published domain — the FP-1 case that would " +
      'fire if only one of the two had been recorded',
  },
  {
    text: 'https://www.bankhapoalim.com/en',
    why: 'the brand name under a different suffix, listed from the English ' +
      'Zahav page while the Hebrew page gives the .co.il form',
  },
  {
    text: 'https://www.mizrahi-tefahot.co.il/en/',
    why: 'single-source because the open-data record is truncated; still must ' +
      'not be flagged',
  },
  {
    text: 'תשלום ארנונה https://www.tel-aviv.gov.il/Residents/Pages/Arnona.aspx',
    why: 'a municipality under gov.il, not muni.il — a restricted zone, so no ' +
      'impersonation is possible',
  },
  {
    text: 'משלוח https://www.israelpost.co.il/',
    why: 'the delivery brand, listed single-source; must not be flagged',
  },
  {
    text: 'Track https://parcelsapp.com/en/tracking/RR123456789IL',
    why: 'an unrelated tracking service: "parcel" is a generic token and can ' +
      'never be a distinctiveToken',
  },
  {
    text: 'Hosted at https://www.fibi.co.il.edge.acme-cdn.net/assets/app.js',
    why: 'a CDN carrying a brand domain in its SUBDOMAIN. M2a compares only ' +
      'the registrable label (acme-cdn), so it cannot produce this false ' +
      'positive at all',
  },
  {
    text: 'Docs https://postman.com/collections/abc',
    why: 'FP-2: "post" is a generic token, so a real company is not flagged ' +
      'as the postal brand',
  },
  {
    text: 'https://www.esh.com/il',
    why: 'FP-5: a three-character label is below MIN_LABEL_LENGTH, where a ' +
      'look-alike match would carry no information',
  },
];

/// The shipped registry, as it WOULD behave once the owner has reviewed it
/// and every gate had been cleared.
///
/// The shipped registry has ZERO usable domains by design: no record has
/// been inspected by a human, and most are additionally short of independent
/// publishers. Detection logic is therefore proven against this copy, so
/// that approving the real records changes data and not tests.
///
/// This is a TEST FIXTURE and is never used by the engine's default path.
/// `brand.test.ts` separately asserts that the shipped registry really is
/// silent, so this helper cannot hide a weakened gate.
export function approvedRegistryForTest(): BrandRecord[] {
  return BRANDS.map((brand) => ({
    ...brand,
    reviewStatus: 'approved' as const,
    reviewedBy: 'test harness — NOT a real approval',
    reviewedOn: '2026-01-01',
    reviewDueOn: '2099-01-01',
    domains: brand.domains.map((record) => ({
      ...record,
      publishers: ['test-publisher-a', 'test-publisher-b'],
      publisherCount: 2,
      thirdPartyPublishers: ['test-publisher-a'],
      thirdPartyPublisherCount: 1,
      independence: 'independent' as const,
      usable: true,
      blockedBy: [],
    })),
  }));
}

/// Shapes that correctly produce an OBSERVATION rather than an indicator.
export const BRAND_OBSERVATIONS: readonly Case[] = [
  {
    text: 'https://mercantile.net/',
    why: 'the same registered name under another suffix: a fact, not a ' +
      'finding, because brands commonly hold their name in several zones',
    expect: 'brand_label_other_suffix',
  },
  {
    text: 'https://rnercantile.gov.il/',
    why: 'guard G5: a look-alike inside a restricted zone cannot be an ' +
      'outsider imitating the brand, because only an authorised body can ' +
      'register there',
    expect: 'brand_resemblance_known_infrastructure',
  },
  {
    text: 'https://www.gov.il/he/service/renew-passport',
    why: 'restricted-zone membership is recorded as an observation about who ' +
      'could register the name — never as a safety claim',
    expect: 'il_restricted_zone',
  },
];
