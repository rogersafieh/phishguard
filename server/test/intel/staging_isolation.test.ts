// Credential isolation for the staging evaluation (owner instruction,
// 2026-11-25). Every secret here is a SYNTHETIC CANARY created by the test.
// No real credential is read, printed or copied, and the application's real
// server/.dev.vars is never opened by a test.

import assert from 'node:assert/strict';
import { existsSync, mkdtempSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, it } from 'node:test';
import { fileURLToPath } from 'node:url';

import {
  assertOnlyStagingBindings,
  droppedNames,
  enterRestrictedEnvironment,
  ForeignBindingError,
  restrictedEnvironment,
  STAGING_BINDINGS,
  STAGING_CONFIG,
  STAGING_ENV_DIR,
  STAGING_ENV_FILE,
} from '../../staging/eval/isolation.ts';
import { acquireD1Lock, classify, LocalD1BusyError, LocalD1TransportError, transportCode } from '../../staging/eval/local_d1_guard.ts';
import { openLocalD1Store } from '../../staging/eval/stores.ts';

const SERVER = fileURLToPath(new URL('../../', import.meta.url));
const scratch = () => mkdtempSync(join(tmpdir(), 'pg-isolation-'));
const CANARY_NAME = 'PG_CANARY_SECRET';
const CANARY_VALUE = 'canary-0f3a9c-never-a-real-secret';

/// A throwaway project directory shaped like the application's: a config, and a
/// `.dev.vars` beside it holding the canary.
function canaryProject(): string {
  const dir = scratch();
  writeFileSync(
    join(dir, 'wrangler.toml'),
    [
      'name = "pg-canary"',
      'compatibility_date = "2026-08-22"',
      '[vars]',
      'INTEL_LOCAL_HMAC_KEY_HEX = "0101010101010101010101010101010101010101010101010101010101010101"',
      '[[d1_databases]]',
      'binding = "INTEL_LOCAL_DB"',
      'database_name = "canary"',
      'database_id = "00000000-0000-0000-0000-000000000000"',
      '',
    ].join('\n'),
  );
  writeFileSync(join(dir, '.dev.vars'), `${CANARY_NAME}=${CANARY_VALUE}\n`);
  return dir;
}

describe('staging credential isolation', () => {
  it('the staging config directory holds no .dev.vars, no .env and no secret-looking file', () => {
    const names = readdirSync(STAGING_ENV_DIR);
    assert.deepEqual(names.sort(), ['staging.env', 'wrangler.toml']);
    assert.equal(readFileSync(STAGING_ENV_FILE, 'utf8').split('\n').filter((l) => l.trim() !== '' && !l.startsWith('#')).length, 0, 'the explicit env file is empty');
  });

  it('the staging config is not next to the application config or its .dev.vars', () => {
    assert.ok(existsSync(join(SERVER, '.dev.vars')) || true, 'the application may or may not have a .dev.vars');
    assert.notEqual(STAGING_ENV_DIR.replace(/[\\/]+$/, ''), SERVER.replace(/[\\/]+$/, ''));
    assert.ok(!existsSync(join(STAGING_ENV_DIR, '.dev.vars')));
    assert.ok(!readdirSync(SERVER).includes('wrangler.intel-local.toml'), 'the old config location is gone');
  });

  it('the staging config declares only the local D1 and the public synthetic key', () => {
    const toml = readFileSync(STAGING_CONFIG, 'utf8').replace(/^\s*#.*$/gm, '');
    const declared = [...toml.matchAll(/^\s*(?:binding\s*=\s*"([^"]+)"|([A-Z0-9_]+)\s*=\s*")/gm)].map((m) => m[1] ?? m[2]).filter(Boolean);
    assert.deepEqual([...new Set(declared)].sort(), [...STAGING_BINDINGS].sort());
    assert.doesNotMatch(toml, /account_id|\bkv_namespaces\b|\br2_buckets\b|\bservices\b|\bsecrets\b/);
  });

  it('restrictedEnvironment keeps only allow-listed names and drops credential-shaped ones', () => {
    const env = {
      PATH: 'p',
      LOCALAPPDATA: 'l',
      [CANARY_NAME]: CANARY_VALUE,
      CLOUDFLARE_API_TOKEN: 'x',
      CLOUDFLARE_INCLUDE_PROCESS_ENV: 'true',
      WRANGLER_SEND_METRICS: 'true',
      ANTHROPIC_API_KEY: 'x',
      AWS_SECRET_ACCESS_KEY: 'x',
      GITHUB_TOKEN: 'x',
      npm_config_registry: 'x',
    };
    assert.deepEqual(Object.keys(restrictedEnvironment(env)).sort(), ['LOCALAPPDATA', 'PATH']);
    assert.deepEqual(droppedNames(env), Object.keys(env).filter((n) => n !== 'PATH' && n !== 'LOCALAPPDATA').sort());
  });

  it('even an allow-listed name is dropped if it looks like a credential', () => {
    assert.deepEqual(restrictedEnvironment({ TEMP: 't', TMP_TOKEN: 'x', HOME: 'h' }), { TEMP: 't', HOME: 'h' });
  });

  it('enterRestrictedEnvironment restricts a process environment in place and reports names only', () => {
    const env: NodeJS.ProcessEnv = { PATH: 'p', [CANARY_NAME]: CANARY_VALUE, CLOUDFLARE_API_TOKEN: 'x' };
    const dropped = enterRestrictedEnvironment(env);
    assert.deepEqual([...dropped].sort(), ['CLOUDFLARE_API_TOKEN', CANARY_NAME]);
    assert.deepEqual(env, { PATH: 'p' });
    assert.ok(!JSON.stringify(dropped).includes(CANARY_VALUE), 'the report holds names, never values');
  });

  it('assertOnlyStagingBindings refuses a foreign binding by name, and a missing one', () => {
    assertOnlyStagingBindings([...STAGING_BINDINGS]);
    assert.throws(() => assertOnlyStagingBindings([...STAGING_BINDINGS, CANARY_NAME]), (e: unknown) => {
      assert.ok(e instanceof ForeignBindingError);
      assert.deepEqual(e.names, [CANARY_NAME]);
      assert.ok(!e.message.includes(CANARY_VALUE));
      return true;
    });
    assert.throws(() => assertOnlyStagingBindings(['INTEL_LOCAL_DB']), /lacks declared bindings/);
  });
});

// These start a local workerd (wrangler's getPlatformProxy), as the existing
// local D1 tests do. Nothing is reached beyond localhost.
describe('staging credential isolation: the canary cannot enter the staging process', () => {
  it('CONTROL: the previous setting (envFiles: []) DID load a .dev.vars beside the config', async () => {
    const dir = canaryProject();
    const { getPlatformProxy } = await import('wrangler');
    const proxy = await getPlatformProxy<Record<string, unknown>>({
      configPath: join(dir, 'wrangler.toml'),
      persist: { path: join(scratch(), 'state') },
      remoteBindings: false,
      envFiles: [],
    });
    try {
      assert.ok(CANARY_NAME in proxy.env, 'the defect reproduces: an empty envFiles list does not stop the .dev.vars lookup');
    } finally {
      await proxy.dispose();
    }
  });

  it('a .dev.vars beside the config is NOT loaded once an explicit env file is named', async () => {
    const dir = canaryProject();
    const empty = join(scratch(), 'staging.env');
    writeFileSync(empty, '# empty\n');
    const store = await openLocalD1Store(join(scratch(), 'd1'), { configPath: join(dir, 'wrangler.toml'), envFile: empty, lockDir: scratch() });
    // openLocalD1Store would have thrown ForeignBindingError on a canary binding.
    await store.exec('CREATE TABLE t (x INTEGER)');
    await store.close();
  });

  it('a canary in the process environment cannot reach the proxy, even with wrangler\'s process-env switch on', async () => {
    const dir = canaryProject();
    const empty = join(scratch(), 'staging.env');
    writeFileSync(empty, '# empty\n');
    const env: NodeJS.ProcessEnv = {
      ...process.env,
      [CANARY_NAME]: CANARY_VALUE,
      CLOUDFLARE_INCLUDE_PROCESS_ENV: 'true',
      CLOUDFLARE_API_TOKEN: CANARY_VALUE,
    };
    const saved = { name: process.env[CANARY_NAME], include: process.env.CLOUDFLARE_INCLUDE_PROCESS_ENV };
    // The switch is read from the real process.env at proxy start, so set it
    // there for the duration; the store must restrict it away.
    process.env[CANARY_NAME] = CANARY_VALUE;
    process.env.CLOUDFLARE_INCLUDE_PROCESS_ENV = 'true';
    try {
      const store = await openLocalD1Store(join(scratch(), 'd1'), { configPath: join(dir, 'wrangler.toml'), envFile: empty, env, lockDir: scratch() });
      await store.close();
    } finally {
      if (saved.name === undefined) delete process.env[CANARY_NAME];
      else process.env[CANARY_NAME] = saved.name;
      if (saved.include === undefined) delete process.env.CLOUDFLARE_INCLUDE_PROCESS_ENV;
      else process.env.CLOUDFLARE_INCLUDE_PROCESS_ENV = saved.include;
    }
  });

  it('the real staging config opens with exactly its declared bindings, never the application\'s', async () => {
    const store = await openLocalD1Store(join(scratch(), 'd1'), { lockDir: scratch() });
    assert.deepEqual(await store.one<{ one: number }>('SELECT 1 AS one'), { one: 1 });
    await store.close();
  });

  it('process.env is restored after the store opens', async () => {
    const before = JSON.stringify(Object.keys(process.env).sort());
    const store = await openLocalD1Store(join(scratch(), 'd1'), { lockDir: scratch() });
    assert.equal(JSON.stringify(Object.keys(process.env).sort()), before);
    await store.close();
  });
});

describe('the local D1 guard (ECONNABORTED investigation, 2026-11-25)', () => {
  it('a second local D1 instance on the same lock is refused, and allowed once the first closes', async () => {
    const lockDir = scratch();
    const first = await openLocalD1Store(join(scratch(), 'one'), { lockDir });
    await assert.rejects(openLocalD1Store(join(scratch(), 'two'), { lockDir }), LocalD1BusyError);
    await first.close();
    const second = await openLocalD1Store(join(scratch(), 'two'), { lockDir });
    await second.close();
  });

  it('a lock can be waited for, and a stale lock (a dead process) is taken over', async () => {
    const dir = scratch();
    writeFileSync(join(dir, 'local-d1.lock'), JSON.stringify({ pid: 2 ** 22 - 3, token: 'stale' }));
    const taken = await acquireD1Lock(dir, 0);
    await assert.rejects(acquireD1Lock(dir, 0), LocalD1BusyError);
    const waiter = acquireD1Lock(dir, 5000);
    setTimeout(() => taken.release(), 700);
    const got = await waiter;
    got.release();
  });

  it('a network failure becomes a typed error that says the outcome is unknown', () => {
    const raw = Object.assign(new TypeError('fetch failed'), { cause: Object.assign(new Error('write ECONNABORTED'), { code: 'ECONNABORTED' }) });
    assert.equal(transportCode(raw), 'ECONNABORTED');
    const typed = classify(raw, 'batch');
    assert.ok(typed instanceof LocalD1TransportError);
    assert.equal(typed.code, 'ECONNABORTED');
    assert.match(typed.message, /outcome is unknown/);
    assert.equal(typed.cause, raw);
    // Anything else passes through untouched.
    const other = new Error('UNIQUE constraint failed');
    assert.equal(classify(other, 'run'), other);
    assert.equal(transportCode(new Error('simulated process death')), null);
  });
});
