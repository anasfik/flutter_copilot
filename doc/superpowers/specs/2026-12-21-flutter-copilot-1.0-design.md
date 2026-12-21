# flutter_copilot 1.0 product design

**Status:** Shipped as flutter_copilot 1.0.0 on 2026-12-21 (pub.dev + GitHub release `v1.0.0`). This document records the design as planned; deviations are noted under Outcome at the end.

## Intent
Turn flutter_copilot (v0.12.0 + PR #1, local master `2b921d0`) from a
promising package into a credible, publishable 1.0 product plugin.

## Problem (verified in master)
1. Custom tools invisible to the model — fixed by PR #1 (`customActionTools`).
2. Quadratic prompt blowup: `CopilotSession.actionResults` accumulates all
   steps and `PromptBuilder.buildActionResultMessages` re-sends the entire
   history twice every step; fake assistant text instead of real
   `tool_calls`/`tool` messages.
3. Screenshot fallback is fake for vision models: base64 PNG is stuffed into
   scene JSON text; no multimodal content part exists.
4. No cancellation, no LLM timeout — a hung provider hangs the run forever.
5. Fresh clone fails `flutter analyze` (example `env.g.dart` codegen).
6. No CI, no GitHub release, no publish dry-run.
7. Only an OpenAI-compatible adapter; key-in-app quickstart with no
   backend-proxy guidance; no packaged UI widget (only in example).

## Goals (1.0)
- Merge PR #1 locally (done, FF to `2b921d0`); keep its semantics + tests.
- Linear prompt history: per step, one assistant message carrying structured
  tool calls + one `tool` result message per executed call. Old
  `buildActionResultMessages` replaced by `buildToolHistory`.
- Real multimodal: `LlmMessage.imageBase64`/`imageMimeType`; session attaches
  the screenshot to the scene message instead of JSON text. OpenAI adapter
  emits `image_url` content parts only when an image is present.
- `CopilotController.cancel()` + `CopilotConfig.llmTimeout` (default 60s)
  enforced in session around every LLM call (covers all adapters, incl. retry).
- Native `AnthropicLlmAdapter` and `GeminiLlmAdapter` implementing the same
  `LlmAdapter` interface (tools, tool results, images, system separation).
- Packaged `CopilotPanel` widget in `lib/` (goal field, run/cancel, status).
- Example without codegen: `--dart-define` env (no envied/build_runner).
- Backend-proxy example (Cloudflare Worker) + README key-security section.
- CI workflow (analyze lib+test, flutter test), version 1.0.0, CHANGELOG,
  README providers/security sections, `pub publish --dry-run` clean.

## Non-goals
- Deploying the proxy, pushing to GitHub, or publishing to pub.dev
  (approval-gated, done only on explicit go).
- Streaming responses, embeddings, non-Flutter targets.
- Hosted docs site generator; README + `doc/` markdown suffice for 1.0.

## Constraints
- Public API stays backward compatible except
  `PromptBuilder.buildActionResultMessages` (session-internal behaviour;
  builder is exported but its old method is replaced, noted in CHANGELOG).
- Deps stay stdlib + `http` only. No new packages.
- TDD per wave: failing test first, then minimal code, full suite green.

## Failure modes
- Cancel during LLM call: result discarded, run returns `CopilotCancelled`.
- LLM timeout: `LlmException('LLM request timed out ...')` -> existing
  retry/failure path.
- Malformed provider JSON: adapters throw `LlmException`, never raw casts.
- Gemini has no tool-call ids: synthetic ids `gemini_<index>`; tool results
  keyed by function name.

## Acceptance
`flutter test` all pass, `flutter analyze` (root, incl. example) clean,
`dart pub publish --dry-run` succeeds, example builds for web.

## Outcome (2026-12-21)

All goals delivered in 1.0.0 (85 unit/widget tests pass, root analyze clean,
example web build passes, Gemini adapter verified with a live smoke test).
Deviations from the plan:

- A GitHub Actions CI workflow was added for the release, then removed at
  maintainer direction (no GitHub Actions reliance). Live provider
  verification uses the opt-in `test/live_smoke_test.dart` instead
  (`--dart-define` keys; skipped by default).
- Tool-schema conversion for Anthropic/Gemini lives inside the adapters
  rather than as `LlmTool.toAnthropicToolJson` / `toGeminiToolJson`.
- Gemini synthetic call ids are `gemini_call_<n>` (counter); tool results
  are keyed by function name resolved from the call history.
- Push, publish, and the `v1.0.0` GitHub release happened on explicit
  approval after dry-run and live smoke tests passed.
