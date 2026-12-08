// Feature 010 (T1042): delivers a spending alert (durable/spend_alerts.ts).
//
// Always: one structured line in the Worker's log ("spendAlert"), visible in
// `wrangler tail` or Workers Logs. Optionally: one POST to ALERT_WEBHOOK_URL,
// a Slack-compatible JSON body ({"text": ..., "alert": {...}}).
//
// Privacy and safety:
//  - the body and the log line carry only the alert's own fields;
//  - the webhook address is a secret (its path is often the credential): it
//    is never logged, not even when delivery fails;
//  - only https:// is used, or http:// to the computer's own loopback for
//    local testing; an address with user information is refused;
//  - delivery never throws and gives up after 3 seconds: an alert can be
//    lost, but it can never break or slow a check beyond that, and the hard
//    ceiling does not depend on it.

import type { SpendAlert } from '../durable/spend_alerts.ts';

export const ALERT_TIMEOUT_MS = 3_000;

const LOOPBACK = new Set(['127.0.0.1', 'localhost', '[::1]']);

/// The webhook to call, or null: unset, unparseable, not https (except
/// loopback http), or carrying credentials.
export function alertWebhook(raw: string | undefined): URL | null {
  const value = (raw ?? '').trim();
  if (value === '') return null;
  let url: URL;
  try {
    url = new URL(value);
  } catch {
    return null;
  }
  if (url.username !== '' || url.password !== '') return null;
  if (url.protocol === 'https:') return url;
  if (url.protocol === 'http:' && LOOPBACK.has(url.hostname)) return url;
  return null;
}

/// An amount in the alert's unit: dollars, or cents when the ceiling is
/// under a dollar (local tests), where dollars to two decimals would read
/// "$0.00".
function amount(cents: number, inCents: boolean): string {
  return inCents ? `${cents.toFixed(2)} cents` : `$${(cents / 100).toFixed(2)}`;
}

/// The one-line, human-readable sentence of an alert (English: it is read by
/// the operator, not by users).
export function alertText(alert: SpendAlert): string {
  const inCents = alert.ceilingCents < 100;
  const spent = amount(alert.spentCents, inCents);
  const ceiling = amount(alert.ceilingCents, inCents);
  if (alert.kind === 'ceiling_reached') {
    return (
      `PhishGuard AI: the daily AI spending ceiling refused a check on ${alert.day} (UTC), ` +
      `with ${spent} of ${ceiling} spent. AI checks are refused whenever one could pass ` +
      `the ceiling, until it resets at 00:00 UTC; link checks continue.`
    );
  }
  return (
    `PhishGuard AI: AI spending on ${alert.day} (UTC) passed ${alert.percent}% ` +
    `of the daily ceiling: ${spent} of ${ceiling}.`
  );
}

export interface DeliveryDeps {
  fetcher?: typeof fetch;
  log?: (line: string) => void;
}

/// Logs [alert] and, when a webhook is configured, posts it. Never throws.
export async function deliverSpendAlert(
  alert: SpendAlert,
  webhookUrl: string | undefined,
  deps: DeliveryDeps = {},
): Promise<void> {
  // eslint-disable-next-line no-console -- the operator's alert line.
  const log = deps.log ?? ((line: string) => console.warn(line));
  const fetcher = deps.fetcher ?? fetch;
  const webhook = alertWebhook(webhookUrl);
  log(JSON.stringify({ spendAlert: alert, webhook: webhook !== null }));
  if (webhook === null) return;
  try {
    const response = await fetcher(webhook.toString(), {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ text: alertText(alert), alert }),
      signal: AbortSignal.timeout(ALERT_TIMEOUT_MS),
    });
    if (!response.ok) {
      log(JSON.stringify({ spendAlertDelivery: 'failed', status: response.status }));
    }
  } catch {
    log(JSON.stringify({ spendAlertDelivery: 'failed', status: 'no-response' }));
  }
}
