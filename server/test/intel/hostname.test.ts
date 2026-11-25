// T530: the server half of the shared hostname contract (FR-25.4, FR-25.5,
// S20, S21). The client half runs on the Android emulator against ada
// (integration_test/intel_hostname_vectors_test.dart).

import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { describe, it } from 'node:test';

import { importHmacKey } from '../../src/intel/crypto/keyring.ts';
import { candidatesFor } from '../../src/intel/hostname/candidates.ts';
import { referenceDomainToAscii } from '../../src/intel/hostname/idna_reference.ts';
import { checkHostname } from '../../src/intel/lookup/check.ts';
import { parseIntelCheckRequest } from '../../src/intel/hostname/request_schema.ts';
import { validateHostname } from '../../src/intel/hostname/validate.ts';
import { PUBLIC_SUFFIX_LIST_VERSION } from '../../src/url/psl.ts';

interface ServerExpectation {
  outcome: 'accepted' | 'unsupported' | 'bad_request';
  reason?: string;
  hostname?: string;
  registrableDomain?: string;
  publicSuffix?: string;
}
interface Contract {
  contractVersion: string;
  referenceAdaVersion: string;
  publicSuffixListVersion: string;
  referenceTr46Version: string;
  clientVectors: { id: string; input: string; client: { outcome: string; hostname?: string }; server?: ServerExpectation }[];
  serverOnlyVectors: { id: string; hostname: string; server: ServerExpectation }[];
  idnaReferenceVectors: {
    id: string;
    domain: string;
    ada: string | null;
    tr46: string | null;
    agree: boolean;
    disagreement?: string;
    serverOnAdaOutput?: ServerExpectation | null;
  }[];
}

const CONTRACT_PATH = new URL(
  '../../../specs/005-threat-intelligence/contracts/hostname-vectors.v2.json',
  import.meta.url,
);
const contract = JSON.parse(readFileSync(CONTRACT_PATH, 'utf8')) as Contract;
const TR46_VERSION = (createRequire(import.meta.url)('tr46/package.json') as { version: string }).version;

function assertMatches(value: string, expected: ServerExpectation, id: string) {
  const actual = validateHostname(value);
  assert.equal(actual.outcome, expected.outcome, `${id}: outcome`);
  if (actual.outcome === 'unsupported') assert.equal(actual.reason, expected.reason, `${id}: reason`);
  if (actual.outcome === 'accepted') {
    assert.equal(actual.hostname, expected.hostname, `${id}: hostname`);
    assert.equal(actual.registrableDomain, expected.registrableDomain, `${id}: registrable`);
    assert.equal(actual.publicSuffix, expected.publicSuffix, `${id}: suffix`);
  }
}

describe('hostname-vectors.v2.json — server rules (Node)', () => {
  it('is the contract version and PSL this server ships', () => {
    assert.equal(contract.contractVersion, 'hostname-vectors-2.1');
    assert.equal(contract.publicSuffixListVersion, PUBLIC_SUFFIX_LIST_VERSION);
    assert.equal(contract.referenceAdaVersion, '3.4.4');
    assert.equal(contract.referenceTr46Version, TR46_VERSION);
    assert.equal(TR46_VERSION, '7.0.0', 'tr46 is pinned exactly; an update is a contract review');
  });

  it('accepts or rejects every hostname a correct client would send, as recorded', () => {
    let checked = 0;
    for (const vector of contract.clientVectors) {
      if (vector.server === undefined) continue;
      assertMatches(vector.client.hostname as string, vector.server, vector.id);
      checked += 1;
    }
    assert.ok(checked >= 40, `only ${checked} client vectors reached the server`);
  });

  it('handles every server-only submission as recorded', () => {
    for (const vector of contract.serverOnlyVectors) assertMatches(vector.hostname, vector.server, vector.id);
  });

  it('never lets the client send an IP literal, a malformed host or an unsupported scheme', () => {
    for (const vector of contract.clientVectors) {
      if (['ip_literal', 'malformed', 'unsupported_scheme'].includes(vector.client.outcome)) {
        assert.equal(vector.server, undefined, `${vector.id} must not reach the server`);
      }
    }
  });

  it('rejects every non-string and empty value', () => {
    for (const value of [undefined, null, 1, true, {}, [], '']) {
      assert.equal(validateHostname(value).outcome, 'bad_request');
    }
  });

  it('never echoes the rejected value', () => {
    const result = validateHostname('example.com/secret-token');
    assert.deepEqual(result, { outcome: 'bad_request' });
  });
});

describe('the independent IDNA check (S30): the runtime URL is not trusted alone', () => {
  it('re-derives every IDNA reference vector from Node (ada) and tr46', () => {
    assert.ok(contract.idnaReferenceVectors.length >= 30);
    for (const v of contract.idnaReferenceVectors) {
      let ada: string | null;
      try {
        ada = new URL(`https://${v.domain}/`).hostname;
      } catch {
        ada = null;
      }
      assert.equal(ada, v.ada, `${v.id}: ada`);
      assert.equal(referenceDomainToAscii(v.domain), v.tr46, `${v.id}: tr46`);
      assert.equal(v.agree, ada === v.tr46, `${v.id}: agree`);
    }
  });

  it('every client/server disagreement fails CLOSED: what ada would send is refused, never matched', () => {
    const disagreements = contract.idnaReferenceVectors.filter((v) => !v.agree);
    assert.deepEqual(
      disagreements.map((v) => v.id),
      [
        'bidi-rtl-label-starting-digit',
        'bidi-rtl-label-starting-hyphen',
        'bidi-ltr-label-ending-rtl',
        'bidi-ltr-label-starting-digit',
      ],
      'a new ada/tr46 disagreement is a contract change and needs review',
    );
    for (const v of disagreements) {
      assert.ok(v.ada !== null && v.tr46 === null, `${v.id}: only the permissive side may accept`);
      assert.deepEqual(validateHostname(v.ada), { outcome: 'bad_request' }, v.id);
      assert.deepEqual(v.serverOnAdaOutput, { outcome: 'bad_request' }, v.id);
    }
  });

  it('still refuses every malformed A-label when the runtime URL accepts anything (the workerd defect)', () => {
    const realUrl = globalThis.URL;
    // A deliberately permissive URL: lowercases and echoes the host, as an
    // over-lenient runtime would for an LDH-shaped value.
    class PermissiveUrl {
      readonly hostname: string;
      constructor(input: string) {
        this.hostname = input.replace(/^https:\/\//, '').replace(/\/$/, '').toLowerCase();
      }
    }
    const malformed = contract.serverOnlyVectors.filter(
      (v) => v.id.startsWith('xn-') && v.server.outcome === 'bad_request' && /^[a-z0-9.-]+$/.test(v.hostname),
    );
    assert.ok(malformed.length >= 15, `only ${malformed.length} malformed LDH-shaped A-labels`);
    try {
      (globalThis as { URL: unknown }).URL = PermissiveUrl;
      for (const v of malformed) {
        assert.deepEqual(validateHostname(v.hostname), { outcome: 'bad_request' }, v.id);
      }
      assert.deepEqual(validateHostname('xn--zz.com'), { outcome: 'bad_request' });
      // Valid A-labels are unaffected.
      assert.equal(validateHostname('xn--80ak6aa92e.com').outcome, 'accepted');
    } finally {
      globalThis.URL = realUrl;
    }
  });

  it('an invalid A-label is a 400 at the check, never a "checked" no-match', async () => {
    const keyring = { entries: [await importHmacKey(1, new Uint8Array(32).fill(1))] };
    for (const value of ['xn--zz.com', 'xn--a-0hc.com', 'xn--1-0hc.co.il']) {
      const result = await checkHostname(value, [], keyring, {
        requestId: '00000000-0000-4000-8000-000000000000',
        nowMs: 0,
        use: 'synthetic_test',
      });
      assert.deepEqual(result, { status: 400 }, value);
    }
  });
});

describe('the request body (FR-25.3, AC-05-3)', () => {
  const valid = {
    requestId: '3f0e1d2c-4b5a-4c6d-8e7f-0123456789ab',
    hostname: 'www.example.co.il',
    clientVersion: '1.0.0',
  };

  it('accepts exactly requestId, hostname and clientVersion', () => {
    assert.deepEqual(parseIntelCheckRequest(valid), valid);
  });

  it('refuses any extra field, so no URL, text or message can ride along', () => {
    for (const extra of ['url', 'text', 'message', 'path', 'query', 'smsBody']) {
      assert.equal(parseIntelCheckRequest({ ...valid, [extra]: 'https://example.com/a?b=c' }), null, extra);
    }
  });

  it('refuses missing fields and over-long hostnames', () => {
    assert.equal(parseIntelCheckRequest({ requestId: valid.requestId, clientVersion: '1.0.0' }), null);
    assert.equal(parseIntelCheckRequest({ ...valid, hostname: 'a'.repeat(256) }), null);
  });
});

describe('candidate keys (spec §5)', () => {
  it('runs upward from the host and stops at the registrable domain', () => {
    assert.deepEqual(candidatesFor('a.b.evil.example.com', 'example.com'), [
      { matchType: 'exact_host', value: 'a.b.evil.example.com' },
      { matchType: 'domain_and_subdomains', value: 'a.b.evil.example.com' },
      { matchType: 'domain_and_subdomains', value: 'b.evil.example.com' },
      { matchType: 'domain_and_subdomains', value: 'evil.example.com' },
      { matchType: 'domain_and_subdomains', value: 'example.com' },
    ]);
  });

  it('never produces a public suffix or a sibling', () => {
    const values = candidatesFor('x.github.io', 'x.github.io').map((c) => c.value);
    assert.deepEqual(values, ['x.github.io', 'x.github.io']);
  });

  it('has no cap: a deep hostname keeps every ancestor', () => {
    const deep = `${Array.from({ length: 60 }, (_, i) => `l${i}`).join('.')}.example.com`;
    assert.equal(candidatesFor(deep, 'example.com').length, 62);
  });

  it('refuses a host outside its registrable domain', () => {
    assert.throws(() => candidatesFor('evil.example.net', 'example.com'));
  });
});
