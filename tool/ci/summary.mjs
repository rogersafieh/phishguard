// Turns the Flutter JSON test report and lcov file into one CI summary.
// Usage: node tool/ci/summary.mjs <test-report.json> <lcov.info>
import { appendFileSync, readFileSync, writeFileSync } from 'node:fs';

const [reportPath, lcovPath] = process.argv.slice(2);
const names = new Map();
const result = { ran: 0, passed: 0, failed: 0, skipped: 0 };
const failures = [];

for (const line of readFileSync(reportPath, 'utf8').split('\n')) {
  if (!line.startsWith('{')) continue;
  const event = JSON.parse(line);
  if (event.type === 'testStart') names.set(event.test.id, event.test.name);
  if (event.type !== 'testDone' || event.hidden) continue;
  if (event.skipped) {
    result.skipped += 1;
    continue;
  }
  result.ran += 1;
  if (event.result === 'success') {
    result.passed += 1;
  } else {
    result.failed += 1;
    failures.push(names.get(event.testID));
  }
}

// Generated code says nothing about our tests, so it is left out.
const generated = /(\.g|\.freezed)\.dart$|app_localizations/;
let found = 0;
let hit = 0;
let counted = false;
for (const line of readFileSync(lcovPath, 'utf8').split('\n')) {
  if (line.startsWith('SF:')) counted = !generated.test(line);
  if (counted && line.startsWith('LF:')) found += Number(line.slice(3));
  if (counted && line.startsWith('LH:')) hit += Number(line.slice(3));
}
const coverage = found ? Number(((100 * hit) / found).toFixed(2)) : 0;

const text = [
  '### Flutter tests',
  '| Ran | Passed | Failed | Skipped | Line coverage |',
  '|---|---|---|---|---|',
  `| ${result.ran} | ${result.passed} | ${result.failed} | ${result.skipped} | ${coverage}% (${hit}/${found}) |`,
  ...failures.map((name) => `- FAILED: ${name}`),
  '',
].join('\n');

console.log(text);
writeFileSync('summary.json', JSON.stringify({ ...result, coverage, hit, found }));
if (process.env.GITHUB_STEP_SUMMARY) {
  appendFileSync(process.env.GITHUB_STEP_SUMMARY, text);
}

// Quality gate: coverage was 94.97% when CI was added (28.12.2026).
const minimum = 90;
if (coverage < minimum) {
  console.error(`Line coverage ${coverage}% is below the ${minimum}% minimum.`);
  process.exit(1);
}
