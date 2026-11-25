// T531: static boundary tests for Feature 005.
//
//   AC-05-2  src/url/ (FR-24) does not import src/intel/, and has no network code.
//   I8       the lookup path imports nothing that writes, and contains no writes.
//   S9       no SQL is built by interpolating values into a template literal.
//   S26      src/intel/ never imports the provisional brand registry.
//   S28      no intel route is registered in the Worker before M4, and no
//            review/administration route ever.
//   S29/P2   the lookup path cannot reach the alert sink or console.
//   — and src/intel/ makes no network request of its own.

import assert from 'node:assert/strict';
import { readdirSync, readFileSync, statSync } from 'node:fs';
import { join, relative } from 'node:path';
import { describe, it } from 'node:test';
import { fileURLToPath } from 'node:url';

const SRC = fileURLToPath(new URL('../../src/', import.meta.url));

function filesUnder(dir: string): string[] {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    if (statSync(path).isDirectory()) return filesUnder(path);
    return path.endsWith('.ts') ? [path] : [];
  });
}

const read = (path: string) => readFileSync(path, 'utf8');
const rel = (path: string) => relative(SRC, path).replace(/\\/g, '/');
const importsOf = (text: string) => [...text.matchAll(/from\s+'([^']+)'/g)].map((m) => m[1] ?? '');

const intelFiles = filesUnder(join(SRC, 'intel'));
const lookupFiles = filesUnder(join(SRC, 'intel', 'lookup'));

describe('Feature 005 boundaries', () => {
  it('FR-24 (src/url/) never imports the intel module (AC-05-2)', () => {
    for (const file of filesUnder(join(SRC, 'url'))) {
      assert.ok(!importsOf(read(file)).some((i) => i.includes('intel')), rel(file));
    }
  });

  it('the intel module never imports the provisional brand registry (S26)', () => {
    for (const file of intelFiles) {
      const text = read(file);
      assert.ok(!/brand_registry|brands\.source|\/brand\.ts/.test(importsOf(text).join(' ')), rel(file));
    }
  });

  it('the intel module performs no network access of its own', () => {
    for (const file of intelFiles) {
      const code = read(file).replace(/\/\/.*$/gm, '');
      assert.ok(!/\bfetch\s*\(|XMLHttpRequest|WebSocket|connect\(/.test(code), rel(file));
    }
  });

  it('evaluation tooling is imported by no runtime intel code', () => {
    for (const file of intelFiles) {
      if (rel(file).startsWith('intel/eval/')) continue;
      assert.ok(!importsOf(read(file)).some((i) => i.includes('/eval/')), rel(file));
    }
  });

  it('the lookup path imports no writer and no alert sink (I8, S29)', () => {
    for (const file of lookupFiles) {
      for (const spec of importsOf(read(file))) {
        assert.ok(!/\/sync\/|\/review\/|alerts|schema\.ts$/.test(spec), `${rel(file)} imports ${spec}`);
      }
    }
  });

  it('the lookup path contains no write statement and no console call', () => {
    for (const file of lookupFiles) {
      const code = read(file).replace(/\/\/.*$/gm, '');
      assert.ok(!/\b(INSERT|UPDATE|DELETE|REPLACE|CREATE|DROP)\b/.test(code), rel(file));
      assert.ok(!/console\./.test(code), rel(file));
    }
  });

  it('only the alert sink may write to the console in the intel module', () => {
    for (const file of intelFiles) {
      if (rel(file) === 'intel/alerts.ts') continue;
      assert.ok(!/console\./.test(read(file).replace(/\/\/.*$/gm, '')), rel(file));
    }
  });

  it('no SQL interpolates values (S9): template literals in SQL only splice constants', () => {
    const allowed = new Set(['${FENCE}', '${VISIBLE_AT}', '${isActive}', '${isTarget}', '${holes}', '${sql}']);
    for (const file of intelFiles) {
      for (const match of read(file).matchAll(/`[^`]*\b(SELECT|INSERT|UPDATE|DELETE)\b[^`]*`/g)) {
        for (const hole of match[0].matchAll(/\$\{[^}]+\}/g)) {
          assert.ok(allowed.has(hole[0]), `${rel(file)}: ${hole[0]}`);
        }
      }
    }
  });

  it('the Worker registers no intel route before M4, and no review route ever (S28)', () => {
    const router = read(join(SRC, 'router.ts'));
    const index = read(join(SRC, 'index.ts'));
    for (const text of [router, index]) {
      assert.ok(!/intel/i.test(text), 'an intel route or import exists');
      assert.ok(!/\/admin|\/review/i.test(text), 'an administration route exists');
    }
  });
});
