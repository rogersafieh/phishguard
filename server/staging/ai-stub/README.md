# Local AI stand-in (Feature 010)

Runs the **real** Worker's AI path end to end on this computer with no Anthropic
account, no key and no billable request. Everything in the production router runs:
install-token auth, request validation, the configuration and kill-switch checks,
the install and IP limiters, the cost reservation, the Claude provider with its
per-model settings and refusal retry, response validation and stamping. The only
thing replaced is `api.anthropic.com`, by `anthropic_stub.mjs` on 127.0.0.1.

The stand-in's answers are fixed and synthetic. Like a model, they follow the
language the Worker's system prompt asks for, which is the app's language. Every
reason starts with "תשובת דמה מקומית" (Hebrew) or "Local stand-in answer" (English),
and the limitations say it is a stand-in, so a screenshot can never pass for a
model's assessment. `test/ai_stub_language.test.ts` checks both languages.

## Run

From the repository root, each in its own terminal:

```sh
node server/staging/ai-stub/anthropic_stub.mjs 8790
cd server && npx wrangler dev -c staging/ai-stub/wrangler.toml --env-file staging/ai-stub/empty.env --local
```

The Worker answers on `http://127.0.0.1:8787`. To reach it from an emulator or a
USB phone without exposing anything to the network:

```sh
adb reverse tcp:8787 tcp:8787
```

Then build or run the app with `--dart-define=API_BASE_URL=http://127.0.0.1:8787`,
or use `tool/device_test/phone_test.ps1`. The device test is
`integration_test/ai_check_live_worker_test.dart`.

## Test paths

Put one marker anywhere in the message text:

| Marker | What the stand-in does | What the app shows |
|---|---|---|
| none | a synthetic high-risk report from Claude Haiku 5.5 | a level, labelled as the stand-in |
| `STUB_REFUSE_PRIMARY` | Haiku refuses; Sonnet 5.5 answers (`tool_choice` auto) | a level from the fallback |
| `STUB_REFUSE_ALL` | both models refuse | "unknown", never a guessed level |
| `STUB_INVALID` | a report that breaks the schema | "not completed", no level |
| `STUB_ERROR` | HTTP 500 | "not completed", no level |
| `STUB_DELAY` | answers after 4 seconds | the progress view, then the report |

## What keeps it local

- `loopback.ts`: the stand-in address must be http(s) on `127.0.0.1`,
  `localhost` or `[::1]`, with no credentials. Anything else is refused as
  NOT_CONFIGURED before the SDK is built.
- `worker.ts` answers loopback hosts only (404 otherwise).
- `wrangler.toml` has `workers_dev = false`, no routes, no `account_id`, binds
  127.0.0.1, and its key is the public placeholder `local-stub-placeholder-not-a-key`.
- `empty.env` replaces `server/.dev.vars`, so no real key is ever read here.
- The stand-in binds 127.0.0.1 and logs model, status and duration only, never
  message text.
- `server/test/ai_stub_config.test.ts` holds all of the above, and checks that the
  production entry (`src/index.ts`, `wrangler.toml`, `src/types.ts`) never
  mentions the stand-in.

## What it cannot prove

Only a real request can confirm that Anthropic's API accepts the request as sent
(model ids, `anthropic-version`, `tool_choice` per model, adaptive thinking within
`max_tokens`). The stand-in enforces the documented rules; the first real call is
an owner action (`specs/010-beta-readiness/quickstart.md`, step R).
