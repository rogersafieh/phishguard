// Measures the URL engine against the Cloudflare Workers Free limits.
//
// The numbers that matter (owner decision Q2 — design for the Free plan):
//   CPU per request        10 ms   ← the binding constraint
//   Worker startup         1 s     ← the PSL tables are built here
//   Memory per isolate     128 MB
//   Bundle size            64 MiB uncompressed
//
// Node is not workerd, so treat these as indicative rather than as a
// measurement of production. They are the right order of magnitude because
// both run V8 and the engine is pure string work with no I/O.
//
// Run: node scripts/bench_url.mjs

import { readFileSync, readdirSync, statSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const srcDir = join(here, '..', 'src', 'url');

function mib(bytes) {
  return `${(bytes / 1024 / 1024).toFixed(2)} MiB`;
}

function ms(value) {
  return `${value.toFixed(3)} ms`;
}

// ---------------------------------------------------------------- cold start
const beforeMemory = process.memoryUsage().heapUsed;
const beforeImport = performance.now();
const { analyseUrlsInText } = await import('../src/url/index.ts');
const importMs = performance.now() - beforeImport;

// The PSL tables are built lazily at module scope, so the first real call is
// what proves they are ready; measure it separately from steady state.
const beforeFirst = performance.now();
analyseUrlsInText('https://www.bankleumi.co.il/');
const firstCallMs = performance.now() - beforeFirst;
const afterMemory = process.memoryUsage().heapUsed;

// ------------------------------------------------------------- steady state
const messages = [
  'חשבונך נחסם. אמת כאן: https://bankleumi.co.il@evil.ru/verify',
  'משלוח ממתין: https://israelpost.co.il.verify-pay.top/he ושלם 12.90 ש"ח',
  'Doc: https://docs.google.com/document/d/1A2b3C4d5E6f7G8h9I0jKlMnOp/edit',
  'اضغط هنا https://pay.example/ar لإتمام الدفع',
  'ההזמנה שלך bit.ly/3xYzAbC והמעקב parcelsapp.com/en/tracking/RR123456789IL',
  'הפגישה ב-15/03/2026 בשעה 9:00, גרסה 2.0.1, ת.ד. 1234 — אין כאן קישור',
];

// A worst case for the engine: the maximum text the API accepts, filled with
// distinct links so every stage does real work.
const worstCase = Array.from(
  { length: 25 },
  (_, i) => `https://sub${i}.a.b.c.example${i}.co.il/path/${i}?q=${i}`,
).join(' ').padEnd(5000, ' ש');

function timeOne(text, iterations) {
  const samples = [];
  for (let i = 0; i < iterations; i += 1) {
    const start = performance.now();
    analyseUrlsInText(text);
    samples.push(performance.now() - start);
  }
  samples.sort((a, b) => a - b);
  return {
    p50: samples[Math.floor(samples.length * 0.5)] ?? 0,
    p95: samples[Math.floor(samples.length * 0.95)] ?? 0,
    max: samples[samples.length - 1] ?? 0,
  };
}

// Warm up so JIT state is steady before measuring.
for (let i = 0; i < 200; i += 1) {
  for (const message of messages) {
    analyseUrlsInText(message);
  }
}

const typical = timeOne(messages.join(' '), 2000);
const worst = timeOne(worstCase, 500);

// ------------------------------------------------------------------- sizes
let sourceBytes = 0;
for (const file of readdirSync(srcDir, { recursive: true, encoding: 'utf8' })) {
  const full = join(srcDir, file);
  if (statSync(full).isFile()) {
    sourceBytes += statSync(full).size;
  }
}
const pslDat = statSync(join(srcDir, 'data', 'public_suffix_list.dat')).size;
const pslTs = statSync(join(srcDir, 'data', 'psl_rules.ts')).size;
const ruleCount = readFileSync(join(srcDir, 'data', 'psl_rules.ts'), 'utf8')
  .split('PSL_RULE_COUNT = ')[1]
  ?.split(';')[0];

console.log(`
URL engine benchmark (Node ${process.version}, not workerd)
==========================================================
cold start
  module import                 ${ms(importMs)}
  first analyse (builds tables) ${ms(firstCallMs)}
  heap growth after init        ${mib(afterMemory - beforeMemory)}
                                (Workers: 1 s startup, 128 MB per isolate)

steady state — typical message (6 messages joined, 5 URLs)
  p50 ${ms(typical.p50)}   p95 ${ms(typical.p95)}   max ${ms(typical.max)}

steady state — worst case (5,000 chars, 25 distinct URLs)
  p50 ${ms(worst.p50)}   p95 ${ms(worst.p95)}   max ${ms(worst.max)}
                                (Workers Free: 10 ms CPU per request)

size
  engine source total           ${mib(sourceBytes)}
  vendored PSL (.dat, not bundled) ${mib(pslDat)}
  generated psl_rules.ts        ${mib(pslTs)}  (${ruleCount?.trim()} rules)
                                (Workers: 64 MiB uncompressed bundle)
`);
