// The owner's approved budget for the first AI tests (2026-12-08): a daily
// ceiling of 50 cents, spending alerts at 50, 80 and 100 %, and no external
// webhook. `npm run dev:real-test` starts the Worker with these values as
// `--var`, which wrangler applies over server/.dev.vars (checked by hand on
// 4.171.1: a --var ceiling and an empty --var webhook both won over the file).

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { CEILING_FALLBACK_CENTS, resolveCeilingCents } from '../src/durable/cost_logic.ts';
import { parseAlertPercents } from '../src/durable/spend_alerts.ts';
import { alertWebhook } from '../src/alerts/spend_alert_delivery.ts';

const pkg = JSON.parse(readFileSync(new URL('../package.json', import.meta.url), 'utf8')) as {
  scripts: Record<string, string>;
};
const realTest = pkg.scripts['dev:real-test'] ?? '';

function varValue(name: string): string | undefined {
  const match = new RegExp(`--var ${name}:(\\S*)`).exec(realTest);
  return match?.[1];
}

describe('npm run dev:real-test', () => {
  it('runs the production entry on this computer only', () => {
    assert.match(realTest, /^wrangler dev /);
    assert.match(realTest, / --ip 127\.0\.0\.1 /);
    assert.match(realTest, / --port 8788 /);
    assert.match(realTest, / --local /);
    assert.doesNotMatch(realTest, /--remote|0\.0\.0\.0|-c |--config/);
  });

  it('forces the approved 50-cent daily ceiling', () => {
    assert.equal(resolveCeilingCents(varValue('DAILY_CEILING_CENTS')), 50);
  });

  it('turns on alerts at 50, 80 and 100 %', () => {
    assert.deepEqual(parseAlertPercents(varValue('SPEND_ALERT_PERCENTS')), [50, 80, 100]);
  });

  it('switches any external webhook off', () => {
    assert.equal(varValue('ALERT_WEBHOOK_URL'), '');
    assert.equal(alertWebhook(varValue('ALERT_WEBHOOK_URL')), null);
  });
});

describe('the ceiling with no setting', () => {
  it('is the approved test budget, not more', () => {
    assert.equal(CEILING_FALLBACK_CENTS, 50);
  });
});

describe('.dev.vars.example', () => {
  const example = readFileSync(new URL('../.dev.vars.example', import.meta.url), 'utf8');
  it('suggests the approved values and no key', () => {
    assert.match(example, /^DAILY_CEILING_CENTS=50$/m);
    assert.match(example, /^SPEND_ALERT_PERCENTS=50,80,100$/m);
    assert.match(example, /^ALERT_WEBHOOK_URL=$/m);
    assert.match(example, /^ANTHROPIC_API_KEY=$/m);
  });
});
