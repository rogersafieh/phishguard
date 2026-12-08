// Feature 010, T1042: privacy-preserving AI spending alerts.
//
// Off by default; once per threshold per UTC day; an alert carries the day,
// the threshold, the spend and the ceiling and nothing else; delivery never
// throws and never logs the webhook address; and the hard ceiling decides
// exactly as it did without alerts. No network beyond this computer's own
// loopback, no key.

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import type { AddressInfo } from 'node:net';
import {
  alertText,
  alertWebhook,
  ALERT_TIMEOUT_MS,
  deliverSpendAlert,
} from '../src/alerts/spend_alert_delivery.ts';
import {
  type CostCeilingDeps,
  type CostCeilingSettings,
  reconcileCost,
  reserveCost,
} from '../src/durable/cost_ceiling_ops.ts';
import type { CostState } from '../src/durable/cost_logic.ts';
import {
  MAX_ALERT_PERCENTS,
  parseAlertPercents,
  type SpendAlert,
} from '../src/durable/spend_alerts.ts';

const T0 = Date.UTC(2026, 11, 8, 9, 0, 0); // 2026-12-08 09:00 UTC
const NEXT_DAY = Date.UTC(2026, 11, 9, 0, 0, 1);
const ALERT_KEYS = ['ceilingCents', 'day', 'kind', 'percent', 'spentCents'];

/// A cost ceiling over an in-memory store, recording every alert handed on.
function ceiling(settings: CostCeilingSettings, start = T0) {
  let stored: CostState | undefined;
  let clock = start;
  const alerts: SpendAlert[] = [];
  const deps: CostCeilingDeps = {
    store: {
      get: async () => (stored === undefined ? undefined : structuredClone(stored)),
      put: async (state) => {
        stored = structuredClone(state);
      },
    },
    settings,
    sendAlert: (alert) => alerts.push(alert),
    now: () => clock,
  };
  let n = 0;
  return {
    alerts,
    state: () => stored,
    setNow: (t: number) => {
      clock = t;
    },
    /// One request: reserve, then settle [cents] if allowed.
    async spend(cents: number, maxCents = 6): Promise<boolean> {
      const requestId = `req-${n++}`;
      const decision = await reserveCost(deps, { requestId, maxCents });
      if (decision.allowed) await reconcileCost(deps, { requestId, actualCents: cents });
      return decision.allowed;
    },
  };
}

describe('SPEND_ALERT_PERCENTS', () => {
  it('is off when unset, empty or without a valid value', () => {
    for (const raw of [undefined, '', '  ', 'abc', '0', '101', '-5', '50%', '1.5']) {
      assert.deepEqual(parseAlertPercents(raw), [], String(raw));
    }
  });

  it('takes whole percentages from 1 to 100, sorted, once each', () => {
    assert.deepEqual(parseAlertPercents('80, 50,x,50,100,0'), [50, 80, 100]);
  });

  it(`honours at most ${MAX_ALERT_PERCENTS} thresholds, the lowest`, () => {
    assert.deepEqual(parseAlertPercents('90,10,20,30,40,50,60'), [10, 20, 30, 40, 50]);
  });
});

describe('spending alerts are off by default', () => {
  it('produce nothing all the way to the ceiling, and store no alert state', async () => {
    const off = ceiling({ DAILY_CEILING_CENTS: '100' });
    for (let i = 0; i < 40; i++) await off.spend(5);
    assert.equal(off.alerts.length, 0);
    const keys = Object.keys(off.state() ?? {}).sort();
    assert.deepEqual(keys, ['ceilingCents', 'reservations', 'reservedCents', 'resetAtUtc', 'spentCents']);
  });
});

describe('threshold alerts', () => {
  it('fire once per threshold per UTC day, on settled spend', async () => {
    const c = ceiling({ DAILY_CEILING_CENTS: '100', SPEND_ALERT_PERCENTS: '50,80' });
    await c.spend(30);
    await c.spend(19.99);
    assert.equal(c.alerts.length, 0, 'below 50%');
    await c.spend(0.01);
    assert.deepEqual(c.alerts.map((a) => [a.kind, a.percent, a.spentCents]), [
      ['spend_threshold', 50, 50],
    ]);
    await c.spend(10);
    assert.equal(c.alerts.length, 1, '60%: nothing new');
    await c.spend(25);
    assert.deepEqual(c.alerts.at(-1), {
      kind: 'spend_threshold',
      day: '2026-12-08',
      percent: 80,
      spentCents: 85,
      ceilingCents: 100,
    });
    await c.spend(5);
    assert.equal(c.alerts.length, 2, 'each threshold once');

    c.setNow(NEXT_DAY);
    await c.spend(55);
    assert.deepEqual(c.alerts.at(-1), {
      kind: 'spend_threshold',
      day: '2026-12-09',
      percent: 50,
      spentCents: 55,
      ceilingCents: 100,
    });
  });

  it('send one alert, the highest, when one settle passes several', async () => {
    const c = ceiling({ DAILY_CEILING_CENTS: '10', SPEND_ALERT_PERCENTS: '25,50,75' });
    await c.spend(5.5, 6);
    assert.deepEqual(c.alerts.map((a) => a.percent), [50]);
    await c.spend(2.5, 4);
    assert.deepEqual(c.alerts.map((a) => a.percent), [50, 75], '25 is not announced late');
  });
});

describe('the ceiling alert', () => {
  it('fires once a day when the ceiling refuses a check', async () => {
    const c = ceiling({ DAILY_CEILING_CENTS: '12', SPEND_ALERT_PERCENTS: '90' });
    assert.equal(await c.spend(5), true);
    assert.equal(await c.spend(5), true);
    assert.deepEqual(c.alerts, [], '10 of 12 is below 90%');
    assert.equal(await c.spend(1), false, 'a 6-cent reservation would pass 12');
    assert.equal(await c.spend(1), false);
    assert.deepEqual(c.alerts, [
      { kind: 'ceiling_reached', day: '2026-12-08', percent: 100, spentCents: 10, ceilingCents: 12 },
    ]);
    c.setNow(NEXT_DAY);
    assert.equal(await c.spend(1), true, 'the ceiling resets at UTC midnight');
  });

  it('stays silent when alerts are off', async () => {
    const c = ceiling({ DAILY_CEILING_CENTS: '6' });
    assert.equal(await c.spend(1), true);
    assert.equal(await c.spend(1), false);
    assert.deepEqual(c.alerts, []);
  });
});

describe('an alert carries nothing about anyone', () => {
  it('has exactly the day, threshold, spend and ceiling', async () => {
    const c = ceiling({ DAILY_CEILING_CENTS: '10', SPEND_ALERT_PERCENTS: '10' });
    await c.spend(2);
    await c.spend(2);
    await c.spend(4);
    assert.equal(await c.spend(1), false);
    assert.deepEqual(c.alerts.map((a) => a.kind), ['spend_threshold', 'ceiling_reached']);
    for (const alert of c.alerts) {
      assert.deepEqual(Object.keys(alert).sort(), ALERT_KEYS);
      assert.doesNotMatch(JSON.stringify(alert), /req-|token|ip|text/i);
    }
  });

  it('reports spend to two decimals of a cent', async () => {
    const c = ceiling({ DAILY_CEILING_CENTS: '100', SPEND_ALERT_PERCENTS: '1' });
    await c.spend(1.23456);
    assert.equal(c.alerts[0]?.spentCents, 1.23);
  });
});

describe('the hard ceiling is unchanged by alerts', () => {
  it('decides every request exactly as without alerts', async () => {
    let seed = 7;
    const random = () => ((seed = (seed * 48271) % 2147483647) / 2147483647);
    const plan = Array.from({ length: 300 }, () => ({
      cents: Math.round(random() * 600) / 100,
      maxCents: 6,
      at: T0 + Math.floor(random() * 30 * 3600_000),
    })).sort((a, b) => a.at - b.at);

    const off = ceiling({ DAILY_CEILING_CENTS: '50' });
    const on = ceiling({ DAILY_CEILING_CENTS: '50', SPEND_ALERT_PERCENTS: '10,50,90,100' });
    for (const step of plan) {
      off.setNow(step.at);
      on.setNow(step.at);
      const a = await off.spend(step.cents, step.maxCents);
      const b = await on.spend(step.cents, step.maxCents);
      assert.equal(b, a);
      assert.equal(on.state()?.spentCents, off.state()?.spentCents);
      assert.ok((on.state()?.spentCents ?? 0) <= 50 + 6);
    }
    assert.ok(on.alerts.length > 0);
  });
});

describe('the webhook address', () => {
  it('must be https, or http to this computer for local tests', () => {
    assert.equal(alertWebhook('https://hooks.example/abc')?.hostname, 'hooks.example');
    assert.ok(alertWebhook('http://127.0.0.1:8799/hook'));
    assert.ok(alertWebhook('http://localhost:8799/hook'));
    for (const raw of [
      undefined,
      '',
      'not a url',
      'http://hooks.example/abc',
      'ftp://hooks.example/abc',
      'https://user:pass@hooks.example/abc',
      'javascript:alert(1)',
    ]) {
      assert.equal(alertWebhook(raw), null, String(raw));
    }
  });
});

describe('delivery', () => {
  const alert: SpendAlert = {
    kind: 'spend_threshold',
    day: '2026-12-08',
    percent: 80,
    spentCents: 240.6,
    ceilingCents: 300,
  };
  const SECRET_HOOK = 'https://hooks.example/services/SECRET-PATH-TOKEN';

  it('only logs when no webhook is set', async () => {
    const lines: string[] = [];
    let fetched = 0;
    await deliverSpendAlert(alert, '', {
      log: (l) => lines.push(l),
      fetcher: (async () => {
        fetched++;
        return new Response('');
      }) as typeof fetch,
    });
    assert.equal(fetched, 0);
    assert.deepEqual(lines.map((l) => JSON.parse(l)), [{ spendAlert: alert, webhook: false }]);
  });

  it('posts the alert and its sentence, nothing else, with a time limit', async () => {
    const calls: Array<{ url: string; init: RequestInit }> = [];
    await deliverSpendAlert(alert, SECRET_HOOK, {
      log: () => {},
      fetcher: (async (url: string, init: RequestInit) => {
        calls.push({ url, init });
        return new Response('ok');
      }) as typeof fetch,
    });
    assert.equal(calls.length, 1);
    assert.equal(calls[0]?.init.method, 'POST');
    assert.ok(calls[0]?.init.signal instanceof AbortSignal);
    const body = JSON.parse(String(calls[0]?.init.body));
    assert.deepEqual(Object.keys(body).sort(), ['alert', 'text']);
    assert.deepEqual(body.alert, alert);
    assert.equal(body.text, alertText(alert));
    assert.match(body.text, /passed 80% of the daily ceiling: \$2\.41 of \$3\.00/);
    assert.equal(ALERT_TIMEOUT_MS, 3000);
  });

  it('states a ceiling under a dollar in cents, so nothing reads $0.00', () => {
    const small: SpendAlert = { ...alert, spentCents: 0.45, ceilingCents: 7, percent: 5 };
    assert.match(alertText(small), /passed 5% of the daily ceiling: 0\.45 cents of 7\.00 cents/);
    assert.match(
      alertText({ ...small, kind: 'ceiling_reached', percent: 100 }),
      /refused a check on 2026-12-08 \(UTC\), with 0\.45 cents of 7\.00 cents spent/,
    );
  });

  it('never throws and never logs the address when delivery fails', async () => {
    for (const fetcher of [
      (async () => {
        throw new TypeError(`fetch failed: ${SECRET_HOOK}`);
      }) as typeof fetch,
      (async () => new Response('no', { status: 500 })) as typeof fetch,
    ]) {
      const lines: string[] = [];
      await deliverSpendAlert(alert, SECRET_HOOK, { log: (l) => lines.push(l), fetcher });
      assert.equal(lines.length, 2);
      assert.match(lines[1] ?? '', /"spendAlertDelivery":"failed"/);
      for (const line of lines) assert.doesNotMatch(line, /SECRET|hooks\.example/);
    }
  });

  it('reaches a real loopback receiver', async () => {
    const received: Array<{ type?: string; body: string }> = [];
    const server = createServer((req, res) => {
      const chunks: Buffer[] = [];
      req.on('data', (c: Buffer) => chunks.push(c));
      req.on('end', () => {
        received.push({ type: req.headers['content-type'], body: Buffer.concat(chunks).toString('utf8') });
        res.end('ok');
      });
    });
    await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
    try {
      const { port } = server.address() as AddressInfo;
      await deliverSpendAlert(alert, `http://127.0.0.1:${port}/hook`, { log: () => {} });
    } finally {
      server.close();
    }
    assert.equal(received.length, 1);
    assert.equal(received[0]?.type, 'application/json');
    assert.deepEqual(JSON.parse(received[0]?.body ?? '{}').alert, alert);
  });
});
