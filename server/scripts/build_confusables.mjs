// Generates `src/url/data/unicode/confusables_map.ts` from the vendored
// UTS #39 confusables.txt.
//
// WHY A BUILD STEP
// ----------------
// Same reasons as the Public Suffix List (see build_psl.mjs): the Worker does
// ZERO network requests, and parsing a 745 KB file with a comment on every
// line on each cold start would waste the Workers Free startup budget. The
// comments — which are more than half the file — are stripped here, once.
//
// WHY HEX CODE POINTS RATHER THAN THE CHARACTERS THEMSELVES
// ---------------------------------------------------------
// The obvious encoding is a template literal holding the characters directly.
// It is not safe: the data contains 1 backtick, 15 backslashes and 4 dollar
// signs, any of which would either break the generated module or silently
// change its meaning. Hex code points contain only `0-9A-F` and spaces, so the
// generated string cannot be misparsed, and it stays compact (~80 KB).
//
// Run: npm run build:confusables
// `test/url/confusables_generated.test.ts` fails if the output is stale.

import { createHash } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const dataDir = join(here, '..', 'src', 'url', 'data', 'unicode');
const source = join(dataDir, 'confusables.txt');
const target = join(dataDir, 'confusables_map.ts');

/**
 * Extracts the mappings and the file's own version/date markers.
 *
 * Format, from the file's own header:
 *   `<source cp> ; <target cp>+ ; MA\t# ( x → y ) NAME → NAME`
 * The source side is a single code point on every line; this is asserted
 * rather than assumed, because the whole encoding below depends on it.
 */
export function parseConfusables(raw) {
  /** @type {Array<{ source: string, target: string }>} */
  const entries = [];
  let version = 'unknown';
  let date = 'unknown';

  for (const line of raw.split('\n')) {
    const trimmed = line.trim();

    if (trimmed.startsWith('# Version:')) {
      version = trimmed.slice('# Version:'.length).trim();
      continue;
    }
    if (trimmed.startsWith('# Date:')) {
      date = trimmed.slice('# Date:'.length).trim();
      continue;
    }
    if (trimmed === '' || trimmed.startsWith('#')) {
      continue;
    }

    // Drop the trailing `# comment` before splitting on `;`, so a `;` inside
    // a character name cannot be read as a field separator.
    const hash = trimmed.indexOf('#');
    const data = hash === -1 ? trimmed : trimmed.slice(0, hash);
    const fields = data.split(';');
    if (fields.length < 2) {
      continue;
    }

    const sourceCps = fields[0].trim().split(/\s+/).filter(Boolean);
    const targetCps = fields[1].trim().split(/\s+/).filter(Boolean);
    if (sourceCps.length === 0 || targetCps.length === 0) {
      continue;
    }

    if (sourceCps.length !== 1) {
      throw new Error(
        `confusables.txt line has a multi-code-point source, which this ` +
          `encoding cannot represent: ${JSON.stringify(trimmed)}`,
      );
    }

    for (const cp of [...sourceCps, ...targetCps]) {
      if (!/^[0-9A-F]{4,6}$/.test(cp)) {
        throw new Error(`unexpected code point spelling: ${JSON.stringify(cp)}`);
      }
    }

    entries.push({ source: sourceCps[0], target: targetCps.join(' ') });
  }

  return { entries, version, date };
}

/** Renders the generated TypeScript module. */
export function render({ entries, version, date, digest }) {
  // One line per mapping: `<source hex> <target hex>...`. Only hex digits and
  // spaces, so no escaping is possible or needed.
  const table = entries
    .map((entry) => `${entry.source} ${entry.target}`)
    .join('\n');

  if (/[^0-9A-F \n]/.test(table)) {
    throw new Error('the encoded table contains an unexpected character');
  }

  return `// GENERATED FILE — DO NOT EDIT.
// Produced by scripts/build_confusables.mjs from
// src/url/data/unicode/confusables.txt.
// Regenerate with \`npm run build:confusables\`;
// test/url/confusables_generated.test.ts fails if this file and the source
// disagree.
//
// UNICODE LICENSE V3 — Copyright © 1991-2026 Unicode, Inc.
// This file is derived from a Unicode Data File. Permission is granted free of
// charge to deal in the Data Files without restriction, provided the copyright
// and permission notice appears with all copies or in the associated
// documentation. The unmodified source file and the full licence text are kept
// beside this file as confusables.txt and LICENSE-unicode.txt; see
// src/url/data/unicode/README.md for provenance and the update procedure.

/// The source file's own \`# Version:\` marker, reported as \`sourceVersion\` on
/// every piece of evidence derived from it.
export const CONFUSABLES_VERSION = '${version}';

/// The source file's own \`# Date:\` marker.
export const CONFUSABLES_DATE = '${date}';

/// SHA-256 of the vendored confusables.txt, so staleness is detectable
/// without the file.
export const CONFUSABLES_SOURCE_DIGEST = '${digest}';

/// Number of mappings, for the generated-file integrity test.
export const CONFUSABLES_ENTRY_COUNT = ${entries.length};

/// Every mapping, one per line, as \`<source cp> <target cp>...\` in hex.
///
/// The source side is a single code point on every line — asserted at build
/// time, verified across all ${entries.length} lines of version ${version}.
export const CONFUSABLES_TABLE = \`${table}\`;
`;
}

const raw = readFileSync(source, 'utf8');
const { entries, version, date } = parseConfusables(raw);
const digest = createHash('sha256').update(raw, 'utf8').digest('hex');
writeFileSync(target, render({ entries, version, date, digest }), 'utf8');

console.log(
  `confusables_map.ts: ${entries.length} mappings, version ${version}, ` +
    `digest ${digest.slice(0, 12)}…`,
);
