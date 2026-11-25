// T552 step: compare CERT Polska's JSON and text formats (plan A8, expiry).
//
// Prints FIELD NAMES, COUNTS and DURATION DISTRIBUTIONS only — never a listed
// value. No network access; both files come from the gated downloader.
//
// Answers:
//   - Which JSON field carries the domain, and which carry timestamps (A8)?
//   - Does domains.txt equal the JSON's records with no removal timestamp?
//     (i.e. are removed entries kept in the JSON, and excluded from the text?)
//   - From the source's OWN timestamps: how old are active entries, and how
//     long were removed entries listed? (The stated retention is 6 months.)
//   These come from one snapshot's published timestamps. They are not our
//   longitudinal observation of churn or freshness.
//
// Usage: node --experimental-strip-types staging/eval/compare_formats.ts <json> <txt>

import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

import { enclosingWorkTree } from './storage.ts';

const DAY = 24 * 60 * 60 * 1000;

function percentiles(values: number[]): Record<string, number> | null {
  if (values.length === 0) return null;
  const s = [...values].sort((a, b) => a - b);
  const at = (p: number) => s[Math.min(s.length - 1, Math.floor(p * s.length))] as number;
  const days = (x: number) => Math.round((x / DAY) * 10) / 10;
  return { n: s.length, minDays: days(s[0] as number), p10Days: days(at(0.1)), p50Days: days(at(0.5)), p90Days: days(at(0.9)), p99Days: days(at(0.99)), maxDays: days(s[s.length - 1] as number) };
}

const isStamp = (v: unknown) => typeof v === 'string' && /^\d{4}-\d{2}-\d{2}/.test(v) && Number.isFinite(Date.parse(v));

export function compareFormats(jsonBytes: Uint8Array, txtBytes: Uint8Array, txtFetchedAtMs: number) {
  const txt = new Set(new TextDecoder().decode(txtBytes).split('\n').map((l) => l.trim()).filter((l) => l !== '' && !l.startsWith('#')));
  const parsed = JSON.parse(new TextDecoder().decode(jsonBytes)) as unknown;
  const records = (Array.isArray(parsed)
    ? parsed
    : Object.values(parsed as Record<string, unknown>).find((v) => Array.isArray(v)) ?? []) as Record<string, unknown>[];

  // The domain field: the string field whose values most often appear in the text list.
  const hits: Record<string, number> = {};
  const fieldNull: Record<string, number> = {};
  const fieldPresent: Record<string, number> = {};
  for (const r of records.slice(0, 20_000)) {
    for (const [k, v] of Object.entries(r)) {
      if (typeof v === 'string' && txt.has(v.trim().toLowerCase())) hits[k] = (hits[k] ?? 0) + 1;
    }
  }
  for (const r of records) {
    for (const [k, v] of Object.entries(r)) {
      if (v === null || v === '') fieldNull[k] = (fieldNull[k] ?? 0) + 1;
      else fieldPresent[k] = (fieldPresent[k] ?? 0) + 1;
    }
  }
  const domainField = Object.entries(hits).sort((a, b) => b[1] - a[1])[0]?.[0] ?? null;
  const stampFields = Object.keys(fieldPresent).filter((k) => records.some((r) => isStamp(r[k])));
  const removalField = stampFields.find((k) => /delet|remov|expir|end|until/i.test(k)) ?? null;
  const insertField = stampFields.find((k) => /insert|add|creat|list|start|since|first/i.test(k)) ?? null;

  let inTxt = 0;
  let notInTxt = 0;
  let activeByJson = 0;
  let activeByJsonInTxt = 0;
  let removedByJsonInTxt = 0;
  const jsonDomains = new Set<string>();
  const ageActive: number[] = [];
  const listedDurationRemoved: number[] = [];
  const removedAgo: number[] = [];
  for (const r of records) {
    const d = domainField === null ? undefined : (r[domainField] as string | undefined)?.trim().toLowerCase();
    if (d === undefined) continue;
    jsonDomains.add(d);
    const listedInTxt = txt.has(d);
    if (listedInTxt) inTxt += 1;
    else notInTxt += 1;
    const removedAt = removalField === null ? null : isStamp(r[removalField]) ? Date.parse(r[removalField] as string) : null;
    const insertedAt = insertField === null ? null : isStamp(r[insertField]) ? Date.parse(r[insertField] as string) : null;
    if (removedAt === null || removedAt > txtFetchedAtMs) {
      activeByJson += 1;
      if (listedInTxt) activeByJsonInTxt += 1;
      if (insertedAt !== null && listedInTxt) ageActive.push(txtFetchedAtMs - insertedAt);
    } else {
      if (listedInTxt) removedByJsonInTxt += 1;
      if (insertedAt !== null) listedDurationRemoved.push(removedAt - insertedAt);
      removedAgo.push(txtFetchedAtMs - removedAt);
    }
  }
  const txtNotInJson = [...txt].filter((d) => !jsonDomains.has(d)).length;

  return {
    note: "Source's own published timestamps, one snapshot. Not a longitudinal observation of churn or freshness.",
    jsonRecords: records.length,
    jsonFields: Object.keys(fieldPresent).sort(),
    nullOrEmptyByField: fieldNull,
    domainField,
    timestampFields: stampFields,
    insertionTimestampField: insertField,
    removalTimestampField: removalField,
    txtEntries: txt.size,
    jsonDistinctDomains: jsonDomains.size,
    jsonRecordsWhoseDomainIsInTxt: inTxt,
    jsonRecordsWhoseDomainIsNotInTxt: notInTxt,
    txtEntriesAbsentFromJson: txtNotInJson,
    jsonActiveRecords: activeByJson,
    jsonActiveRecordsInTxt: activeByJsonInTxt,
    jsonRemovedRecordsStillInTxt: removedByJsonInTxt,
    ageOfActiveEntriesAtTxtFetch: percentiles(ageActive),
    listedDurationOfRemovedEntries: percentiles(listedDurationRemoved),
    timeSinceRemovalForRemovedRecords: percentiles(removedAgo),
  };
}

if (process.argv[1] !== undefined && fileURLToPath(import.meta.url) === process.argv[1]) {
  const [jsonPath, txtPath] = process.argv.slice(2).map((p) => resolve(p));
  if (jsonPath === undefined || txtPath === undefined) {
    console.error('usage: compare_formats.ts <json> <txt>');
    process.exit(64);
  }
  for (const p of [jsonPath, txtPath]) if (enclosingWorkTree(p) !== null) throw new Error('refusing a file inside a git work tree');
  const txtAt = (JSON.parse(readFileSync(`${txtPath}.meta.json`, 'utf8')) as { at: number }).at;
  console.log(JSON.stringify(compareFormats(readFileSync(jsonPath), readFileSync(txtPath), txtAt), null, 2));
}
