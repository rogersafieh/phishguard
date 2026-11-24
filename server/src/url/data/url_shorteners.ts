// Known link-shortening services.
//
// WHAT THIS LIST IS FOR — AND WHAT IT IS NOT
// ------------------------------------------
// Being shortened is NOT evidence of phishing. Newsletters, airlines, banks
// and government services all shorten links. The only thing a hit on this list
// establishes is a LIMITATION: the destination cannot be seen without
// following the link, and this engine never follows anything.
//
// Absence from the list establishes nothing at all — there are thousands of
// shorteners and this is a short, hand-kept list of widely used ones.
//
// GOVERNANCE (same procedure the brand registry will use)
//  - Source: public, well-known services; each entry is the service's own
//    primary short domain.
//  - Review: an entry is added only if the service's purpose is URL
//    shortening. A domain that merely has a short name is not a shortener.
//  - Correction: remove the entry, bump SHORTENER_LIST_VERSION, and add the
//    case to test/url/corpus so the regression is permanent.

/// Version of this list, reported as `sourceVersion` on every finding derived
/// from it. Date of last review.
export const SHORTENER_LIST_VERSION = 'shorteners-2026-11-23';

/// Registrable domains of link-shortening services.
export const SHORTENER_DOMAINS: ReadonlySet<string> = new Set([
  'bit.ly',
  'bitly.com',
  'buff.ly',
  'cutt.ly',
  'goo.gl',
  'is.gd',
  'lnkd.in',
  'ow.ly',
  'rb.gy',
  'rebrand.ly',
  's.id',
  'shorturl.at',
  't.co',
  't.ly',
  'tiny.cc',
  'tinyurl.com',
  'v.gd',
  'vk.cc',
]);
