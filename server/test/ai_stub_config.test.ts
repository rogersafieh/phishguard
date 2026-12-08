// Feature 010, T1011: the local AI stand-in stays local. The Worker in
// staging/ai-stub can only reach a loopback address, answers loopback hosts
// only, is never deployable to a public URL, carries a placeholder key, and the
// stand-in never logs message text. The production Worker is untouched by it.

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { LOOPBACK_HOSTS, loopbackBaseUrl } from '../staging/ai-stub/loopback.ts';

const SERVER = fileURLToPath(new URL('../', import.meta.url));
// Line endings normalised: a Windows checkout may turn LF into CRLF.
const read = (path: string) =>
  readFileSync(SERVER + path, 'utf8').split('\r\n').join('\n');

describe('local AI stand-in', () => {
  it('accepts loopback http(s) addresses only', () => {
    assert.equal(loopbackBaseUrl('http://127.0.0.1:8790'), 'http://127.0.0.1:8790');
    assert.equal(loopbackBaseUrl('http://localhost:8790/v1'), 'http://localhost:8790');
    assert.equal(loopbackBaseUrl('http://[::1]:8790'), 'http://[::1]:8790');
    for (const refused of [
      undefined,
      '',
      'not a url',
      'https://api.anthropic.com',
      'http://10.0.2.2:8790',
      'http://192.168.1.5:8790',
      'http://127.0.0.1.example.com:8790',
      'http://user:pw@127.0.0.1:8790',
      'ftp://127.0.0.1:8790',
    ]) {
      assert.equal(loopbackBaseUrl(refused), null, String(refused));
    }
    assert.deepEqual([...LOOPBACK_HOSTS].sort(), ['127.0.0.1', '[::1]', 'localhost']);
  });

  it('its config cannot be published and holds only a placeholder key', () => {
    const toml = read('staging/ai-stub/wrangler.toml');
    assert.match(toml, /^workers_dev = false$/m);
    assert.match(toml, /^ip = "127\.0\.0\.1"$/m);
    assert.match(toml, /^inspector_ip = "127\.0\.0\.1"$/m);
    assert.match(toml, /^ANTHROPIC_API_KEY = "local-stub-placeholder-not-a-key"$/m);
    assert.match(toml, /^ANTHROPIC_STUB_BASE_URL = "http:\/\/127\.0\.0\.1:8790"$/m);
    assert.doesNotMatch(toml, /^\s*(route|routes|account_id)\s*=/m);
    assert.doesNotMatch(toml, /sk-ant-/);
    // No .dev.vars beside the config: the real one is never read.
    assert.equal(existsSync(SERVER + 'staging/ai-stub/.dev.vars'), false);
  });

  it('the stand-in binds loopback and logs no message text', () => {
    const stub = read('staging/ai-stub/anthropic_stub.mjs');
    assert.match(stub, /const HOST = '127\.0\.0\.1';/);
    const logs = stub.split('\n').filter((line) => line.includes('console.'));
    assert.equal(logs.length, 2);
    for (const line of logs) {
      assert.doesNotMatch(line, /text|content|messages|body\./, line);
    }
  });

  it('the production entry and config never mention the stand-in', () => {
    for (const path of ['src/index.ts', 'wrangler.toml', 'src/types.ts']) {
      assert.doesNotMatch(read(path), /STUB|stand-in|ai-stub/i, path);
    }
  });
});
