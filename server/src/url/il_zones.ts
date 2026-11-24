// Israeli domain-zone policy: what the .il registration rules let us conclude
// from a hostname alone, with a citation and no heuristics.
//
// WHY THIS IS STRONGER THAN A BRAND LIST
// --------------------------------------
// Most impersonation detection compares a name against a list of names, which
// is inherently fuzzy. A few Israeli zones are different: ISOC-IL, the
// IANA-authorised registry for .il, allocates them ONLY to a named class of
// body, gated by a government committee or a ministry. A phishing operator
// cannot obtain a `gov.il` name at all. So "is this host under gov.il?" is a
// policy-backed question with a deterministic answer, and it covers every
// government service at once without a single registry entry.
//
// Israeli bodies tell the public to perform exactly this check: the National
// Insurance Institute states that an address which does not end in GOV.IL
// signals a message that is not from it.
//
// WHAT THIS EXPLICITLY DOES NOT MEAN
// ----------------------------------
// Restricted registration is a fact about WHO COULD REGISTER THE NAME. It is
// not a statement that the site is safe, uncompromised, or currently under the
// registrant's control. A government site can be breached, can host a
// vulnerable form, or can redirect somewhere else entirely. Every finding in
// this module is therefore an `observation`, never an `attribution` and never
// a safety claim.
//
// SOURCE
// ------
// ISOC-IL, "Rules for the Allocation of Domain Names Under the Israel Country
// Code Top Level Domain (.IL)", Version 1.11, last update September 2026.
// https://en.isoc.org.il/wp-content/uploads/2019/01/ISOC-IL_il_Registration_Rules_v1.11_ENGLISH.pdf
// Sections 4.2 (open zones) and 4.3 (restricted zones), 5.3 (Hebrew names).
// Retrieved and text-extracted 2026-11-24.
//
// The vendored Public Suffix List already contains exactly these eight .il
// second-level zones and no others, so this module adds a policy table, not a
// data file.

import type { UrlEvidence } from './evidence.ts';

/// The rules document this table encodes.
export const IL_ZONE_POLICY_VERSION = 'isoc-il-rules-v1.11-2026-09';

/// Who may hold a name in each restricted zone, per §4.3 and the `.ישראל`
/// equivalents. Values are quoted or closely paraphrased from the rules.
///
/// `co.il` and `org.il` are deliberately absent: §4.2 allocates them to "any
/// person or other legal entity", so membership tells us nothing.
const RESTRICTED_ZONES: ReadonlyMap<string, string> = new Map([
  [
    'gov.il',
    'governmental entities of the State of Israel, registered through the ' +
      'Governmental Internet Committee',
  ],
  [
    'idf.il',
    'Israel Defense Forces entities; only names authorised by the IDF Central ' +
      'Computing Facility (MAMRAM) are allocated',
  ],
  [
    'muni.il',
    'municipal and local government authorities, per the Central Bureau of ' +
      "Statistics' official List of Settlements",
  ],
  [
    'ac.il',
    'institutions of higher education recognised by the Council for Higher ' +
      'Education (MALAG); only names MALAG authorises are allocated',
  ],
  [
    'k12.il',
    'kindergartens and schools classified by the Ministry of Education',
  ],
  [
    'net.il',
    'an "Authorized Provider" as defined in the Communications Law ' +
      '(Telecommunications and Broadcasting), 1982, or an entity operating an ' +
      'Internet Exchange in Israel',
  ],
  // The .ישראל ccTLD (xn--4dbrk0ce) is a SEPARATE top-level domain from .il,
  // IANA-delegated in 2021 and governed by its own rules document (v1.2,
  // September 2026), though ISOC-IL operates both. Its restricted zones are
  // the Hebrew equivalents, and the vendored PSL already lists them.
  ['xn--hebda8b.xn--4dbrk0ce', 'government bodies, in the Hebrew .ישראל ccTLD (ממשל.ישראל)'],
  ['xn--8dbq2a.xn--4dbrk0ce', 'Israel Defense Forces entities, in the Hebrew .ישראל ccTLD (צהל.ישראל)'],
  ['xn--4dbgdty6c.xn--4dbrk0ce', 'academic institutions, in the Hebrew .ישראל ccTLD (אקדמיה.ישראל)'],
  ['xn--5dbhl8d.xn--4dbrk0ce', 'local authorities, in the Hebrew .ישראל ccTLD (ישוב.ישראל)'],
]);

/// Whether [publicSuffix] is a zone only an authorised class of body may hold.
export function isRestrictedZone(publicSuffix: string | null): boolean {
  return publicSuffix !== null && RESTRICTED_ZONES.has(publicSuffix);
}

/// Characters a Hebrew Domain Name may contain, per §5.3(a): Hebrew letters
/// alef (U+05D0) to tav (U+05EA) including final forms, digits, and
/// hyphen-minus. Nothing else — no niqqud, no Hebrew points, no presentation
/// forms, no letters from other scripts.
const HEBREW_LABEL_ALLOWED = /^[א-ת0-9-]+$/u;

/// Any character in the Hebrew block or its presentation forms.
const HEBREW_ANY = /[֐-׿יִ-ﭏ]/u;

/// Evidence derived purely from Israeli zone policy.
///
/// [publicSuffix] and [registrableDomain] come from the canonicalised host;
/// [rawHostRegion] is the host as the message spelled it, which is the only
/// place the original Hebrew survives — the canonical form is punycode.
export function ilZoneEvidence(
  publicSuffix: string | null,
  registrableDomain: string | null,
  rawHostRegion: string,
): readonly UrlEvidence[] {
  const evidence: UrlEvidence[] = [];

  const restriction =
    publicSuffix === null ? undefined : RESTRICTED_ZONES.get(publicSuffix);
  if (restriction !== undefined) {
    evidence.push({
      kind: 'observation',
      code: 'il_restricted_zone',
      source: 'il_zone_policy',
      sourceVersion: IL_ZONE_POLICY_VERSION,
      basis:
        `"${publicSuffix}" is a restricted zone: the .il registration rules ` +
        `allocate names under it only to ${restriction}. A name here cannot ` +
        `be obtained by an unrelated party. This is a fact about who could ` +
        `register the name — it is NOT a statement that the site is safe, ` +
        `uncompromised, or still controlled by that body`,
    });
  }

  // §5.3(a): a Hebrew .il label may contain only alef-tav, digits and hyphen.
  // A label using any other Hebrew-block character — niqqud, a cantillation
  // mark, a presentation-form ligature — could not have been registered, so
  // it is a constructed string rather than a real domain.
  if (isIlNamespace(publicSuffix) && HEBREW_ANY.test(rawHostRegion)) {
    const offending = hebrewLabelsViolating(rawHostRegion);
    if (offending.length > 0) {
      evidence.push({
        kind: 'suspicious_indicator',
        code: 'invalid_hebrew_il_label',
        source: 'il_zone_policy',
        sourceVersion: IL_ZONE_POLICY_VERSION,
        basis:
          `the Hebrew name part "${offending[0] ?? ''}" uses characters the ` +
          `.il rules do not permit in a Hebrew domain name, which allow only ` +
          `the letters alef to tav, digits and hyphen. A name spelled this ` +
          `way could not have been registered, so the displayed name is not ` +
          `a real .il domain` +
          (registrableDomain === null ? '' : ` (the host resolves to ${registrableDomain})`),
      });
    }
  }

  return evidence;
}

/// Whether the suffix sits in the .il or .ישראל namespace.
function isIlNamespace(publicSuffix: string | null): boolean {
  if (publicSuffix === null) {
    return false;
  }
  return (
    publicSuffix === 'il' ||
    publicSuffix.endsWith('.il') ||
    publicSuffix === 'xn--4dbrk0ce' ||
    publicSuffix.endsWith('.xn--4dbrk0ce')
  );
}

/// Hebrew-containing labels of [rawHostRegion] that §5.3(a) forbids.
function hebrewLabelsViolating(rawHostRegion: string): readonly string[] {
  const offending: string[] = [];
  for (const label of rawHostRegion.split('.')) {
    if (label === '' || !HEBREW_ANY.test(label)) {
      continue;
    }
    if (!HEBREW_LABEL_ALLOWED.test(label)) {
      offending.push(label);
    }
  }
  return offending;
}

/// Exposed for the policy test, so the table cannot drift from the rules
/// document without someone noticing.
export function restrictedZones(): readonly string[] {
  return [...RESTRICTED_ZONES.keys()].sort();
}
