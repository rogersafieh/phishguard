// T536: HMAC key rotation (plan §3.5; privacy item P4). Rotation touches only
// source indicators and holds — never user lookup data, of which none exists.

import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { keyringEntry } from '../../src/intel/crypto/keyring.ts';
import { decideHold } from '../../src/intel/review/decisions.ts';
import { collectGarbage } from '../../src/intel/sync/gc.ts';
import { acquireLease, renewLease } from '../../src/intel/sync/lease.ts';
import { beginRotation, finishRotation, runRekey } from '../../src/intel/sync/rekey.ts';
import { rollbackTo } from '../../src/intel/sync/rollback.ts';
import { feed, Harness, hosts, keyringOf, MINUTE } from './support/fixtures.ts';

async function rotated(h: Harness) {
  assert.equal(await beginRotation(h.db, 2), true);
  h.keyring = await keyringOf(1, 2);
  const lease = await acquireLease(h.db, 'rekey', h.now, MINUTE);
  assert.ok(lease);
  const result = await runRekey(h.db, lease, h.keyring, 4, () => renewLease(h.db, lease, h.now, MINUTE), h.now);
  h.db.raw.prepare('UPDATE control SET lease_token = NULL').run();
  return result;
}

describe('key rotation', () => {
  it('re-keys every visible indicator and live hold, and no lookup misses during or after', async () => {
    const h = await Harness.create();
    await h.sync(feed([...hosts('p', 10), 'synthetic-office.gov.il']));
    const before = (await h.checked('a.p-3.example.com')).matches;

    const result = await rotated(h);
    assert.equal(result.ok, true);
    if (result.ok) {
      assert.equal(result.rekeyed, 10);
      assert.equal(result.holdKeys, 1);
    }
    assert.deepEqual((await h.checked('a.p-3.example.com')).matches.map((m) => m.listedValue), before.map((m) => m.listedValue));
    const held = await h.checked('synthetic-office.gov.il');
    assert.ok(held.sources[0]?.conditions?.some((c) => c.code === 'pending_review'));

    // With ONLY the new key, everything still resolves.
    const newOnly = keyringEntry(h.keyring, 2);
    assert.ok(newOnly);
    h.keyring = { entries: [newOnly] };
    assert.equal((await h.checked('a.p-3.example.com')).matches.length, 1);
    assert.ok((await h.checked('synthetic-office.gov.il')).sources[0]?.conditions?.some((c) => c.code === 'pending_review'));
  });

  it('does not refresh staleness: a re-key is not a sync', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 5)));
    h.now += 2 * 60 * MINUTE;
    await rotated(h);
    const body = await h.checked('p-1.example.com');
    assert.equal(body.sources[0]?.conditions?.[0]?.code, 'stale');
  });

  it('a rolled-back re-key restores the old-key rows exactly', async () => {
    const h = await Harness.create();
    const g1 = await h.sync(feed(hosts('p', 5)));
    await rotated(h);
    assert.equal(g1.kind, 'activated');
    if (g1.kind !== 'activated') return;
    const lease = await acquireLease(h.db, 'operator', h.now, MINUTE);
    assert.ok(lease);
    assert.equal((await rollbackTo(h.db, lease, g1.generation, h.now)).ok, true);
    const rows = h.db.peek<{ key_version: number }>('SELECT DISTINCT key_version FROM indicators');
    assert.deepEqual(rows.map((r) => r.key_version), [1]);
    assert.equal((await h.checked('p-1.example.com')).matches.length, 1);
  });

  it('finishes only after GC has removed every old-key row', async () => {
    const h = await Harness.create();
    let current = hosts('p', 10);
    await h.sync(feed(current));
    await rotated(h);
    const lease0 = await acquireLease(h.db, 'finish-early', h.now, MINUTE);
    assert.ok(lease0);
    assert.deepEqual(await finishRotation(h.db, lease0), { ok: false, remainingOldRows: 10 });
    h.db.raw.prepare('UPDATE control SET lease_token = NULL').run();

    for (let i = 0; i < 4; i += 1) {
      h.now += MINUTE;
      current = [...current.slice(1), `later-${i}.example.com`];
      await h.sync(feed(current));
    }
    const lease = await acquireLease(h.db, 'gc', h.now, MINUTE);
    assert.ok(lease);
    await collectGarbage(h.db, lease, 3, 1000);
    assert.deepEqual(await finishRotation(h.db, lease), { ok: true, remainingOldRows: 0 });
    assert.equal(h.db.peek('SELECT 1 FROM hold_keys WHERE key_version = 1').length, 0);
    assert.equal(h.db.peek<{ rotation_to: number | null }>('SELECT rotation_to FROM control')[0]?.rotation_to, null);
  });

  it('a hold released after rotation materialises under the new key', async () => {
    const h = await Harness.create();
    await h.sync(feed([...hosts('p', 10), 'synthetic-office.gov.il']));
    await rotated(h);
    const holdId = h.db.peek<{ hold_id: number }>('SELECT hold_id FROM held_listings')[0]?.hold_id ?? -1;
    await decideHold(h.db, { holdId, decision: 'released', reviewer: 'project-owner', reason: null, nowMs: h.now });
    h.now += MINUTE;
    await h.sync(feed([...hosts('p', 10), 'synthetic-office.gov.il', 'extra.example.com']));
    const newOnly = keyringEntry(h.keyring, 2);
    assert.ok(newOnly);
    h.keyring = { entries: [newOnly] };
    assert.equal((await h.checked('synthetic-office.gov.il')).matches.length, 1);
  });
});
