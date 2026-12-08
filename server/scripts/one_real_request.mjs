// Feature 010 (T1031): sends ONE analyse request to a Worker running on this
// computer, for the owner's first real AI request (quickstart step R).
//
// With a real key in server/.dev.vars, that one request is billable (a
// fraction of a cent; at most 6 cents is reserved). So the script:
//   - sends nothing unless --authorise-one-billable-request is given; without
//     it, it only prints what it would send and what it may cost;
//   - talks only to 127.0.0.1 (no host option exists);
//   - sends exactly one request, never retries, and sends a fixed synthetic
//     message (no personal data; the link uses the reserved .example domain);
//   - never sees, reads or prints the key: the Worker holds it.
//
// One request to the Worker is one Anthropic request, or two if Haiku refuses
// and the Worker retries once on Sonnet. Both are billed, both are inside the
// 6-cent reservation, and both count against the daily ceiling.
//
// Run from the repository root, with the Worker started by
// `cd server; npm run dev:real-test` (port 8788; forces a 50-cent daily ceiling,
// alerts at 50/80/100 % and no webhook, whatever server/.dev.vars says):
//   node server/scripts/one_real_request.mjs                       (dry: nothing sent)
//   node server/scripts/one_real_request.mjs --language en --authorise-one-billable-request

import { randomBytes, randomUUID } from 'node:crypto';

const MESSAGES = {
  he: 'דחוף: החבילה שלך מעוכבת במכס. לשחרור יש לשלם 7.90 ש"ח עד הערב בקישור: https://parcel-pay.example/il',
  en: 'URGENT: your parcel is held at customs. Pay 7.90 ILS by tonight to release it: https://parcel-pay.example/il',
};
const STAND_IN_LABELS = ['תשובת דמה מקומית', 'Local stand-in answer'];

function argument(name, fallback) {
  const index = process.argv.indexOf(name);
  return index === -1 ? fallback : process.argv[index + 1];
}

const authorised = process.argv.includes('--authorise-one-billable-request');
const language = argument('--language', 'he');
const port = Number(argument('--port', '8788'));

if (!(language in MESSAGES) || !Number.isInteger(port) || port < 1 || port > 65535) {
  console.error('Usage: node server/scripts/one_real_request.mjs [--language he|en] [--port 8788] [--authorise-one-billable-request]');
  process.exit(2);
}

const url = `http://127.0.0.1:${port}/v1/analyze`;
const body = {
  requestId: randomUUID(),
  text: MESSAGES[language],
  localeHint: language,
  clientVersion: '1.0.0+1',
};

console.log(`Target:   ${url} (this computer only)`);
console.log(`Language: ${language} (the answer is written in it)`);
console.log(`Message:  ${body.text}`);
console.log('Models:   claude-haiku-5-5 first. Only if Haiku refuses does the Worker make a');
console.log('          SECOND Anthropic request, to claude-sonnet-5-5; both are billed.');
console.log('Cost:     typically well under 0.1 cent with Haiku; at most about 2.8 cents for');
console.log('          this message if Sonnet answers. The Worker reserves 6 cents first');
console.log('          (both models at their limits) and settles the real figure afterwards.');
console.log('Budget:   started with `npm run dev:real-test`, the Worker refuses any check that');
console.log('          could take the day past 50 cents, and logs alerts at 50, 80 and 100 %.');

if (!authorised) {
  console.log('\nNothing was sent. To send this one request, add --authorise-one-billable-request.');
  process.exit(0);
}

console.log(`\nSending one request (requestId ${body.requestId}) ...`);
const started = Date.now();
let response;
try {
  response = await fetch(url, {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      // A fresh, random install token: this request is not tied to any device.
      'X-Install-Token': randomBytes(30).toString('base64url'),
      'X-Client-Version': '1.0.0+1',
    },
    body: JSON.stringify(body),
    signal: AbortSignal.timeout(40_000),
  });
} catch (error) {
  console.error(`No answer from ${url}: ${error.cause?.code ?? error.name}.`);
  console.error('Is the Worker running (quickstart step B)? Nothing was charged if it never answered.');
  process.exit(1);
}

const seconds = ((Date.now() - started) / 1000).toFixed(1);
const report = await response.json().catch(() => ({}));
console.log(`HTTP ${response.status} in ${seconds} s`);

if (!response.ok) {
  const code = report?.error?.code ?? 'unknown';
  console.log(`Error code: ${code}`);
  const advice = {
    NOT_CONFIGURED: 'The Worker has no key, or DISABLED is true. Nothing was sent to Anthropic.',
    RATE_LIMITED: 'A limit or the daily ceiling refused the request. Nothing was sent to Anthropic.',
    SCHEMA_INVALID: 'Anthropic answered, but not in the expected shape. Keep the requestId; the request needs adjusting, not the key.',
    UPSTREAM_ERROR: 'Anthropic refused or failed. Check the Worker log (status only) and the Console; keep the requestId.',
    UPSTREAM_TIMEOUT: 'No answer in time. Check the Console usage page before trying again.',
  }[code];
  if (advice) console.log(advice);
  process.exit(1);
}

const texts = [
  ...(report.reasons ?? []).map((r) => r.text),
  ...(report.recommendedActions ?? []),
  ...(report.limitations ?? []),
];
console.log(`Model:    ${report.modelVersion}`);
console.log(`Policy:   ${report.policyVersion}`);
console.log(`Level:    ${report.riskLevel}`);
for (const reason of report.reasons ?? []) console.log(`Reason:   [${reason.category}] ${reason.text}`);
for (const limitation of report.limitations ?? []) console.log(`Limit:    ${limitation}`);
if (texts.some((t) => STAND_IN_LABELS.some((label) => t.includes(label)))) {
  console.log('\nThis answer came from the LOCAL STAND-IN, not from Anthropic: nothing was billed.');
} else {
  console.log('\nThis was a real answer. Check its cost in the Anthropic Console (Usage).');
}
