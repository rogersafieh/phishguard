// Generates `src/url/data/psl_rules.ts` from the vendored Public Suffix List.
//
// WHY A BUILD STEP
// ----------------
// The Worker must do ZERO network requests (M1 rule 6), so the list is
// vendored rather than fetched at runtime. Parsing a 340 KB `.dat` with its
// comments on every cold start would also waste the Workers Free startup
// budget, so the comments and blank lines are stripped here, once.
//
// The output is a plain string constant, not an array literal: one allocation
// at module load instead of ~10,000, and a far smaller parse for the JS engine.
//
// Run: npm run build:psl   (and `npm test` fails if the output is stale)

import { createHash } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { domainToASCII, fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const dataDir = join(here, '..', 'src', 'url', 'data');
const source = join(dataDir, 'public_suffix_list.dat');
const target = join(dataDir, 'psl_rules.ts');

/** Extracts the rules and the list's own version markers. */
export function parsePsl(raw) {
  const rules = [];
  let version = 'unknown';
  let commit = 'unknown';

  for (const line of raw.split('\n')) {
    const trimmed = line.trim();
    if (trimmed.startsWith('// VERSION:')) {
      version = trimmed.slice('// VERSION:'.length).trim();
      continue;
    }
    if (trimmed.startsWith('// COMMIT:')) {
      commit = trimmed.slice('// COMMIT:'.length).trim();
      continue;
    }
    // The list's own format: blank lines and `//` comments are not rules.
    if (trimmed === '' || trimmed.startsWith('//')) {
      continue;
    }
    rules.push(toAsciiRule(trimmed));
  }

  return { rules, version, commit };
}

/// Converts an internationalised rule to its punycode form.
///
/// The list writes IDN rules in Unicode (`公司.cn`, `ישראל`), but the engine
/// looks rules up against hostnames the WHATWG URL parser has already
/// canonicalised, which are always punycode. Converting here — once, at build
/// time — means the runtime needs no IDNA implementation of its own, which
/// also keeps the Worker free of a dependency workerd might not provide.
///
/// The `*.` and `!` prefixes are structure, not part of the domain.
export function toAsciiRule(rule) {
  const prefix = rule.startsWith('!') ? '!' : rule.startsWith('*.') ? '*.' : '';
  const body = rule.slice(prefix.length);
  if (!/[^\u0000-\u007f]/.test(body)) {
    return rule;
  }
  const ascii = domainToASCII(body);
  if (ascii === '') {
    throw new Error(`could not convert PSL rule to ASCII: ${rule}`);
  }
  return `${prefix}${ascii}`;
}

/** Renders the generated TypeScript module. */
export function render({ rules, version, commit, digest }) {
  // A rule is a domain label sequence, so it can never contain a backtick or
  // `${`. Assert rather than escape: a surprise here means the input is not
  // the list we think it is.
  for (const rule of rules) {
    if (rule.includes('`') || rule.includes('${') || rule.includes('\\')) {
      throw new Error(`unexpected character in PSL rule: ${JSON.stringify(rule)}`);
    }
  }

  return `// GENERATED FILE — DO NOT EDIT.
// Produced by scripts/build_psl.mjs from src/url/data/public_suffix_list.dat.
// Regenerate with \`npm run build:psl\`; test/url/psl_generated.test.ts fails
// if this file and the .dat disagree.
//
// The Public Suffix List is distributed under the Mozilla Public License,
// v. 2.0 (https://mozilla.org/MPL/2.0/). The unmodified source list is kept
// beside this file; see src/url/data/README.md for provenance and the update
// procedure.

/// The list's own \`// VERSION:\` marker. Reported as \`sourceVersion\` on every
/// piece of evidence derived from the list, so a finding can be traced to the
/// exact data that produced it.
export const PSL_VERSION = '${version}';

/// The list's own \`// COMMIT:\` marker.
export const PSL_COMMIT = '${commit}';

/// SHA-256 of the vendored .dat, so staleness is detectable without the file.
export const PSL_SOURCE_DIGEST = '${digest}';

/// Number of rules, for the generated-file integrity test.
export const PSL_RULE_COUNT = ${rules.length};

/// Every rule, newline separated, in list order.
export const PSL_RULES = \`${rules.join('\n')}\`;
`;
}

const raw = readFileSync(source, 'utf8');
const { rules, version, commit } = parsePsl(raw);
const digest = createHash('sha256').update(raw, 'utf8').digest('hex');
writeFileSync(target, render({ rules, version, commit, digest }), 'utf8');

console.log(
  `psl_rules.ts: ${rules.length} rules, version ${version}, digest ${digest.slice(0, 12)}…`,
);
