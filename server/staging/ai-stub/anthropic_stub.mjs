// Feature 010 (T1011): a LOCAL stand-in for the Anthropic Messages API, so the
// real Worker (staging/ai-stub/worker.ts) can run its whole AI path with no
// account, no key and no billable request.
//
// It is NOT a model. Its answers are fixed and synthetic, in the language the
// Worker's system prompt asks for (Hebrew or English, Feature 010), and every
// reason says so ("תשובת דמה מקומית" / "Local stand-in answer"), so a
// screenshot can never be mistaken for a real AI assessment.
//
// It does enforce the request rules the real API documents for the models the
// Worker uses, so a request the real API would refuse is refused here too:
//   - only claude-haiku-5-5 and claude-sonnet-5-5;
//   - no temperature, top_p or top_k (API version 2026-10-21);
//   - no thinking budget (budget_tokens), and no prefill;
//   - claude-sonnet-5-5 rejects a forced tool_choice ("any" or "tool").
//
// Markers in the message select a path, for tests:
//   STUB_REFUSE_PRIMARY  the primary (Haiku) refuses; the fallback answers
//   STUB_REFUSE_ALL      every attempt refuses
//   STUB_INVALID         the answer breaks the report schema
//   STUB_ERROR           HTTP 500
//   STUB_DELAY           the answer takes 4 seconds
//
// Privacy: it logs the model, the status and the duration. Never the text.
// Binds to 127.0.0.1 only.
//
// Run (from server/): node staging/ai-stub/anthropic_stub.mjs [port]

import { createServer } from 'node:http';

const HOST = '127.0.0.1';
const PORT = Number(process.argv[2] ?? 8790);
const MODELS = new Set(['claude-haiku-5-5', 'claude-sonnet-5-5']);
const FORCED_TOOL_REJECTED = new Set(['claude-sonnet-5-5']);
const TOOL = 'emit_risk_report';
/// The fixed wording, per answer language.
const WORDING = {
  he: {
    label: 'תשובת דמה מקומית: ',
    urgency: 'ההודעה לוחצת לפעול מהר.',
    payment: 'ההודעה מבקשת תשלום או פרטי כרטיס.',
    link: 'ההודעה מפנה לקישור. אל תפתחו אותו מתוך ההודעה.',
    none: 'לא נמצאו בהודעה סימנים מובהקים.',
    actions: ['אל תלחצו על קישורים בהודעה.', 'פנו לגוף הרלוונטי דרך האתר או המספר הרשמיים שלו.'],
    limitation: 'זו תשובת דמה מקומית לבדיקות, ולא הערכה של מודל.',
  },
  en: {
    label: 'Local stand-in answer: ',
    urgency: 'The message pushes you to act fast.',
    payment: 'The message asks for a payment or card details.',
    link: 'The message points to a link. Do not open it from the message.',
    none: 'No clear signs were found in the message.',
    actions: ['Do not tap links in the message.', 'Contact the organisation through its official website or phone number.'],
    limitation: "This is a local stand-in answer for testing, not a model's assessment.",
  },
};

/// The answer language the Worker's system prompt asks for, as a real model
/// would follow it: the app's language, not the message's.
function languageOf(body) {
  return /strings in English\b/.test(String(body.system ?? '')) ? 'en' : 'he';
}

function error(status, type, message) {
  return { status, body: { type: 'error', error: { type, message } } };
}

function validate(body) {
  if (!MODELS.has(body.model)) {
    return error(404, 'not_found_error', `model: ${String(body.model)}`);
  }
  for (const key of ['temperature', 'top_p', 'top_k']) {
    if (key in body) return error(400, 'invalid_request_error', `${key}: not supported`);
  }
  if (body.thinking && 'budget_tokens' in body.thinking) {
    return error(400, 'invalid_request_error', 'thinking.budget_tokens: not supported');
  }
  const forced = body.tool_choice && ['any', 'tool'].includes(body.tool_choice.type);
  if (forced && FORCED_TOOL_REJECTED.has(body.model)) {
    return error(400, 'invalid_request_error',
      'tool_choice: type "tool" and "any" are not supported for this model.');
  }
  const messages = Array.isArray(body.messages) ? body.messages : [];
  if (messages.length === 0 || messages.at(-1).role !== 'user') {
    return error(400, 'invalid_request_error', 'messages: the last message must be a user turn');
  }
  if (!(typeof body.max_tokens === 'number' && body.max_tokens > 0)) {
    return error(400, 'invalid_request_error', 'max_tokens: required');
  }
  if (!Array.isArray(body.tools) || !body.tools.some((t) => t.name === TOOL)) {
    return error(400, 'invalid_request_error', 'tools: the report tool is missing');
  }
  return null;
}

/// The synthetic assessment for [text]. Plain signals only; not a model.
function assessment(text, language) {
  const w = WORDING[language];
  const hasLink = /https?:\/\/|www\./i.test(text);
  const urgent = /דחוף|מיד|היום|חסום|urgent|immediately|blocked|suspend/i.test(text);
  const payment = /תשלום|לתשלום|כרטיס|אשראי|pay|payment|card/i.test(text);
  const reasons = [];
  if (urgent) reasons.push({ category: 'urgency', text: `${w.label}${w.urgency}` });
  if (payment) reasons.push({ category: 'payment_request', text: `${w.label}${w.payment}` });
  if (hasLink) reasons.push({ category: 'url_structure', text: `${w.label}${w.link}` });
  if (reasons.length === 0) {
    reasons.push({ category: 'other', text: `${w.label}${w.none}` });
  }
  const riskLevel = reasons.length >= 2 ? 'high' : hasLink || urgent || payment ? 'medium' : 'low';
  return {
    riskLevel,
    reasons,
    recommendedActions: [...w.actions],
    limitations: [w.limitation],
    urlFindings: [],
  };
}

function message(body, content, stopReason) {
  const userText = String(body.messages.at(-1).content ?? '');
  return {
    id: `msg_stub_${Date.now()}`,
    type: 'message',
    role: 'assistant',
    model: body.model,
    content,
    stop_reason: stopReason,
    stop_sequence: null,
    stop_details: stopReason === 'refusal'
      ? { type: 'refusal', category: null, explanation: 'synthetic refusal' }
      : null,
    usage: {
      input_tokens: 600 + Math.ceil(Buffer.byteLength(userText, 'utf8') / 3),
      output_tokens: stopReason === 'refusal' ? 5 : 320,
    },
  };
}

function respond(body) {
  const invalid = validate(body);
  if (invalid) return invalid;
  const text = String(body.messages.at(-1).content ?? '');
  const primary = body.model === 'claude-haiku-5-5';
  if (text.includes('STUB_ERROR')) return error(500, 'api_error', 'synthetic upstream error');
  if (text.includes('STUB_REFUSE_ALL') || (primary && text.includes('STUB_REFUSE_PRIMARY'))) {
    return { status: 200, body: message(body, [], 'refusal') };
  }
  const input = assessment(text, languageOf(body));
  if (text.includes('STUB_INVALID')) input.riskLevel = 'critical';
  const toolUse = { type: 'tool_use', id: `toolu_stub_${Date.now()}`, name: TOOL, input };
  return { status: 200, body: message(body, [toolUse], 'tool_use') };
}

const server = createServer((request, response) => {
  const started = Date.now();
  const chunks = [];
  request.on('data', (chunk) => chunks.push(chunk));
  request.on('end', async () => {
    let result;
    let model = '-';
    if (request.method !== 'POST' || !request.url.startsWith('/v1/messages')) {
      result = error(404, 'not_found_error', 'not found');
    } else if (!(request.headers['x-api-key'] || request.headers.authorization) || !request.headers['anthropic-version']) {
      // SDK 1.x sends the key as `Authorization: Bearer`; older SDKs as x-api-key.
      result = error(401, 'authentication_error', 'missing key or version header');
    } else {
      try {
        const body = JSON.parse(Buffer.concat(chunks).toString('utf8'));
        model = String(body.model);
        if (String(body.messages?.at(-1)?.content ?? '').includes('STUB_DELAY')) {
          await new Promise((resolve) => setTimeout(resolve, 4000));
        }
        result = respond(body);
      } catch {
        result = error(400, 'invalid_request_error', 'body is not JSON');
      }
    }
    response.writeHead(result.status, { 'content-type': 'application/json' });
    response.end(JSON.stringify(result.body));
    // Model, status and duration only: never the text.
    console.log(`stub model=${model} status=${result.status} ms=${Date.now() - started}`);
  });
});

server.listen(PORT, HOST, () => {
  // The bound port, so a test can start it on port 0.
  const { port } = server.address();
  console.log(`anthropic stand-in listening on http://${HOST}:${port} (synthetic answers only)`);
});
