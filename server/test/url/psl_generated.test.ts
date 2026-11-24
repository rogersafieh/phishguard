// The generated PSL module must match the vendored list.
//
// A stale generated file is the quiet failure mode of any build step: the
// engine keeps working, reports a version it no longer has, and every finding
// it produces cites data that is not the data it used.

import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { describe, it } from 'node:test';
import { fileURLToPath } from 'node:url';

import { parsePsl, render, toAsciiRule } from '../../scripts/build_psl.mjs';
import {
  PSL_COMMIT,
  PSL_RULES,
  PSL_RULE_COUNT,
  PSL_SOURCE_DIGEST,
  PSL_VERSION,
} from '../../src/url/data/psl_rules.ts';

const here = dirname(fileURLToPath(import.meta.url));
const dataDir = join(here, '..', '..', 'src', 'url', 'data');
const raw = readFileSync(join(dataDir, 'public_suffix_list.dat'), 'utf8');

describe('generated PSL module', () => {
  it('is current with the vendored .dat', () => {
    const digest = createHash('sha256').update(raw, 'utf8').digest('hex');
    assert.equal(
      PSL_SOURCE_DIGEST,
      digest,
      'psl_rules.ts is stale — run `npm run build:psl`',
    );
  });

  it('regenerating produces exactly the committed file', () => {
    const { rules, version, commit } = parsePsl(raw);
    const digest = createHash('sha256').update(raw, 'utf8').digest('hex');
    const expected = render({ rules, version, commit, digest });
    const actual = readFileSync(join(dataDir, 'psl_rules.ts'), 'utf8');
    assert.equal(actual, expected, 'run `npm run build:psl`');
  });

  it('reports the list version and commit it came from', () => {
    assert.match(PSL_VERSION, /^\d{4}-\d{2}-\d{2}_\d{2}-\d{2}-\d{2}_UTC$/);
    assert.match(PSL_COMMIT, /^[0-9a-f]{40}$/);
  });

  it('carries a plausible number of rules', () => {
    assert.equal(PSL_RULES.split('\n').length, PSL_RULE_COUNT);
    assert.ok(PSL_RULE_COUNT > 9000, `only ${PSL_RULE_COUNT} rules`);
  });

  it('holds no comments or blank lines', () => {
    for (const rule of PSL_RULES.split('\n')) {
      assert.ok(rule !== '', 'blank rule');
      assert.ok(!rule.startsWith('//'), `comment leaked into rules: ${rule}`);
      assert.equal(rule, rule.trim(), `unterimmed rule: ${rule}`);
    }
  });

  it('every rule is ASCII, so no IDNA is needed at runtime', () => {
    // The list writes IDN rules in Unicode; the engine looks them up against
    // hostnames the URL parser has already punycoded. Converting at build
    // time is what keeps the Worker free of an IDNA dependency.
    for (const rule of PSL_RULES.split('\n')) {
      assert.ok(
        !/[^\u0000-\u007f]/.test(rule),
        `non-ASCII rule survived the build: ${rule}`,
      );
    }
  });

  it('converts internationalised rules correctly', () => {
    assert.equal(toAsciiRule('公司.cn'), 'xn--55qx5d.cn');
    assert.equal(toAsciiRule('*.ck'), '*.ck');
    assert.equal(toAsciiRule('!www.ck'), '!www.ck');
    assert.equal(toAsciiRule('com'), 'com');
  });

  it('keeps wildcard and exception rules', () => {
    const rules = new Set(PSL_RULES.split('\n'));
    assert.ok(rules.has('*.ck'), 'wildcard rules must survive');
    assert.ok(rules.has('!www.ck'), 'exception rules must survive');
    assert.ok(rules.has('co.il'), 'co.il must be present');
  });

  it('preserves the upstream licence file beside the generated one', () => {
    assert.ok(
      raw.includes('Mozilla Public'),
      'the MPL-2.0 header must stay in the vendored list',
    );
  });
});
