// Feature 010 (T1011): the loopback rule of the local AI stand-in Worker. A
// module of its own, with no Workers-only import, so Node tests can load it.

/// Hosts the stand-in Worker answers, and the only hosts the stand-in may live on.
export const LOOPBACK_HOSTS: ReadonlySet<string> = new Set([
  'localhost',
  '127.0.0.1',
  '[::1]',
]);

/// Returns the origin of [value] when it is an http(s) URL on a loopback host
/// with no credentials, else null.
export function loopbackBaseUrl(value: string | undefined): string | null {
  if (value === undefined) return null;
  let url: URL;
  try {
    url = new URL(value);
  } catch {
    return null;
  }
  if (url.protocol !== 'http:' && url.protocol !== 'https:') return null;
  if (!LOOPBACK_HOSTS.has(url.hostname)) return null;
  if (url.username !== '' || url.password !== '') return null;
  return url.origin;
}
