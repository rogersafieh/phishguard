// Israeli zone policy, checked against the rules document it encodes.
//
// SOURCE OF TRUTH
// ---------------
// ISOC-IL, "Rules for the Allocation of Domain Names Under the Israel Country
// Code Top Level Domain (.IL)", Version 1.11, last update September 2026.
// §4.2 lists the zones open to anyone; §4.3 lists the restricted zones and
// who may hold a name in each; §5.3 fixes the character set for Hebrew names.
//
// These tests pin the policy table to the document so it cannot drift
// silently, and pin the two conclusions the product draws from it.

import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import {
  IL_ZONE_POLICY_VERSION,
  analyseUrlsInText,
  ilZoneEvidence,
  isRestrictedZone,
  publicSuffixOf,
  restrictedZones,
} from '../../src/url/index.ts';

function codesFor(text: string): string[] {
  return analyseUrlsInText(text).urls.flatMap((url) =>
    url.evidence.map((item) => item.code),
  );
}

describe('the restricted-zone table matches ISOC-IL v1.11 §4.3', () => {
  it('names the version of the rules it encodes', () => {
    assert.match(IL_ZONE_POLICY_VERSION, /^isoc-il-rules-v1\.11/);
  });

  it('contains exactly the restricted .il zones and nothing else', () => {
    const il = restrictedZones().filter((zone) => zone.endsWith('.il'));
    assert.deepEqual(il, [
      'ac.il',
      'gov.il',
      'idf.il',
      'k12.il',
      'muni.il',
      'net.il',
    ]);
  });

  it('treats co.il and org.il as OPEN, per §4.2', () => {
    // "Under the following SLDs, domain names will be allocated to any person
    // or other legal entity" — so membership tells us nothing at all, and
    // claiming otherwise would flag most Israeli websites.
    assert.equal(isRestrictedZone('co.il'), false);
    assert.equal(isRestrictedZone('org.il'), false);
  });

  it('includes the .ישראל equivalents, which are a SEPARATE ccTLD', () => {
    // .ישראל (xn--4dbrk0ce) is its own IANA-delegated top-level domain with
    // its own rules document, even though ISOC-IL operates both. It is not
    // the same thing as a Hebrew-language name under .il.
    assert.equal(isRestrictedZone('xn--hebda8b.xn--4dbrk0ce'), true);
    assert.equal(isRestrictedZone('xn--8dbq2a.xn--4dbrk0ce'), true);
    assert.equal(isRestrictedZone('xn--4dbgdty6c.xn--4dbrk0ce'), true);
    assert.equal(isRestrictedZone('xn--5dbhl8d.xn--4dbrk0ce'), true);
  });

  it('every zone in the table is one the Public Suffix List knows', () => {
    // If a zone were misspelled, the suffix would never match and the rule
    // would be silently dead.
    for (const zone of restrictedZones()) {
      assert.equal(
        publicSuffixOf(`example.${zone}`),
        zone,
        `${zone} is not a public suffix, so the rule could never fire`,
      );
    }
  });

  it('a null suffix is not restricted', () => {
    assert.equal(isRestrictedZone(null), false);
  });
});

describe('restricted-zone membership is an observation, never safety', () => {
  it('fires on a real government URL', () => {
    const found = codesFor('https://www.gov.il/he/service/renew-passport');
    assert.ok(found.includes('il_restricted_zone'));
  });

  it('is typed as an observation and says what it does not mean', () => {
    // The owner's correction: restricted registration is not a guarantee
    // that any gov.il page is safe or uncompromised.
    const evidence = ilZoneEvidence('gov.il', 'www.gov.il', 'www.gov.il');
    const item = evidence.find((entry) => entry.code === 'il_restricted_zone');
    assert.ok(item !== undefined);
    assert.equal(item.kind, 'observation');
    assert.match(item.basis, /NOT a statement that the site is safe/);
    assert.match(item.basis, /uncompromised/);
    assert.match(item.basis, /who could register the name/);
  });

  it('quotes who may hold the name', () => {
    const item = ilZoneEvidence('muni.il', 'x.muni.il', 'x.muni.il')[0];
    assert.ok(item !== undefined);
    assert.match(item.basis, /municipal and local government authorities/);
    assert.match(item.basis, /List of Settlements/);
  });

  it('does not fire for an open zone', () => {
    const found = codesFor('https://www.fibi.co.il/private');
    assert.ok(!found.includes('il_restricted_zone'));
  });

  it('a municipality under gov.il is handled, not just muni.il', () => {
    // FP-4: Tel Aviv's municipal site is under gov.il. A rule derived from
    // what a zone is NAMED rather than from the registration policy would
    // have got this wrong.
    const found = codesFor(
      'https://www.tel-aviv.gov.il/Residents/Pages/Arnona.aspx',
    );
    assert.ok(found.includes('il_restricted_zone'));
  });
});

describe('Hebrew .il labels, per §5.3(a)', () => {
  // "A Hebrew Domain Name can only be comprised of the following characters:
  //  Hebrew alphabet characters - alef to tav including final forms
  //  (U+05D0 to U+05EA); digits 0-9; hyphen-minus."
  it('accepts a label built only from alef-tav, digits and hyphen', () => {
    const found = codesFor('https://בנק.co.il/');
    assert.ok(!found.includes('invalid_hebrew_il_label'), found.join(', '));
  });

  it('accepts digits and a hyphen inside a Hebrew label', () => {
    const found = codesFor('https://בנק-12.co.il/');
    assert.ok(!found.includes('invalid_hebrew_il_label'));
  });

  it('rejects niqqud, which §5.3(a) does not permit', () => {
    // U+05B8 QAMATS and U+05BC DAGESH are in the Hebrew block but outside
    // the permitted range, so a name spelled this way could not have been
    // registered at all.
    const found = codesFor('https://בָּנק.co.il/');
    assert.ok(found.includes('invalid_hebrew_il_label'), found.join(', '));
  });

  it('rejects a Hebrew presentation-form ligature', () => {
    // U+FB4F HEBREW LIGATURE ALEF LAMED renders like two letters but is a
    // single, non-permitted code point.
    const found = codesFor('https://ﭏבנק.co.il/');
    assert.ok(found.includes('invalid_hebrew_il_label'), found.join(', '));
  });

  it('is typed as an indicator and explains why', () => {
    const evidence = ilZoneEvidence('co.il', 'xn--x.co.il', 'בָּנק.co.il');
    const item = evidence.find(
      (entry) => entry.code === 'invalid_hebrew_il_label',
    );
    assert.ok(item !== undefined);
    assert.equal(item.kind, 'suspicious_indicator');
    assert.match(item.basis, /alef to tav/);
    assert.match(item.basis, /could not have been registered/);
  });

  it('says nothing about Hebrew labels outside the .il namespace', () => {
    // .ישראל is a separate ccTLD with its own rules document (v1.2), which
    // this module does not encode, so §5.3 must not be applied to it.
    const evidence = ilZoneEvidence('com', 'example.com', 'בָּנק.example.com');
    assert.deepEqual(
      evidence.filter((item) => item.code === 'invalid_hebrew_il_label'),
      [],
    );
  });

  it('leaves a pure-ASCII .il host alone', () => {
    const evidence = ilZoneEvidence('co.il', 'fibi.co.il', 'www.fibi.co.il');
    assert.deepEqual(
      evidence.filter((item) => item.code === 'invalid_hebrew_il_label'),
      [],
    );
  });
});

describe('what this module deliberately does not conclude', () => {
  it('never produces an attribution', () => {
    // Zone policy says who COULD register a name, which is not the same as
    // knowing who did. Attribution comes only from the brand registry.
    for (const zone of restrictedZones()) {
      for (const item of ilZoneEvidence(zone, `x.${zone}`, `x.${zone}`)) {
        assert.notEqual(item.kind, 'attribution');
        assert.notEqual(item.kind, 'verified_malicious');
      }
    }
  });

  it('emits nothing at all for a non-Israeli host', () => {
    assert.deepEqual(ilZoneEvidence('com', 'example.com', 'example.com'), []);
  });
});
