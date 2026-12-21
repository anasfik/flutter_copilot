## Unreleased

- Documentation rework: corrected the README architecture tree and data-flow diagram (`SceneEnhancer` is no longer in the session path; the packaged `CopilotPanel` is documented), added an "Upgrading to 1.0.0" migration subsection, softened the absolute "no screenshots" claims (the fallback is optional), marked the Performance table as indicative, rewrote `example/README.md` for `--dart-define` config, and recorded the shipped outcome in the 1.0 design spec and implementation plan.

## 1.0.0

First stable release. Everything since 0.12.0, hardened for production use.

### New providers

- Added `AnthropicLlmAdapter` (Claude models, native `/v1/messages` API: top-level `system`, `tool_use`/`tool_result` blocks, base64 images).
- Added `GeminiLlmAdapter` (Gemini models, native `generateContent` API: `systemInstruction`, `functionCall`/`functionResponse` parts, `inlineData` images; schema sanitized to Gemini's uppercase-type dialect).
- All three adapters share one conversion contract: the internal history uses OpenAI-style `tool_calls`/`role: tool` messages, and each adapter translates losslessly to its provider's native format (including merging consecutive same-role messages where the provider requires it).

### New: packaged UI widget

- Added `CopilotPanel` — a drop-in prompt field with Run/Cancel, live event feed, and status line. Use it bare inside `CopilotApp`, or pass an explicit `controller`.

### New: run control

- Added `CopilotController.cancel()` — stops the active run at the next step boundary; a response that arrives after cancellation is never executed. Safe to call when idle.
- Added `CopilotConfig.llmTimeout` (default 60s, `Duration.zero` disables) — bounds every LLM request so a hung provider call fails the run with a clear reason instead of hanging forever.

### Fixed: linear, provider-correct tool history

- The loop no longer re-sends the entire accumulated action-result history on every step (that grew token cost quadratically and used a fake assistant message). Each step now appends one assistant `tool_calls` message plus one `tool` result message per executed call — the standard shape every provider expects.

### Fixed: screenshots are actually visible to the model

- Screenshot fallback now travels as a real multimodal content part (OpenAI `image_url`, Anthropic base64 image block, Gemini `inlineData`) instead of base64 text stuffed into the scene JSON, which no vision model could see. `SceneEnhancer` is no longer used by the session (the class remains exported for direct use).

### Security

- README and example now steer you away from embedding a raw API key in the app binary (extractable by anyone). The example reads `--dart-define` values — ideally an `OPENAI_ENDPOINT` pointing at a backend proxy — and ships a minimal Cloudflare Worker proxy (`example/backend_proxy/worker.js`) that injects the key server-side.

### Example & repo hygiene

- Example app no longer needs `build_runner`/`envied` codegen: config comes from `String.fromEnvironment`, so a fresh clone passes `flutter analyze` at the repo root with zero setup.
- Added opt-in live provider smoke tests (`test/live_smoke_test.dart`, skipped unless keys are passed via `--dart-define`).

### Breaking changes (vs 0.12.0)

- `PromptBuilder.buildActionResultMessages` removed; use `buildToolHistory`.
- `CopilotSession` no longer accepts a `SceneEnhancer` constructor parameter.
- `LlmMessage` gained `toolCalls`, `imageBase64`, and `imageMimeType` fields (additive, non-breaking for readers; constructors unchanged).
- Custom tools (added in the unpublished 0.13.0 line, shipped in 1.0.0): `CopilotConfig.customActionTools` is required for custom handlers to be visible to the model. See the 0.13.0 section below for details.

## 0.13.0

Never published standalone; shipped as part of 1.0.0.

- Added `CopilotConfig.customActionTools` — custom tool descriptors merged into the LLM tool definitions. Without this, registered `customActions` were invisible to the model, which only ever saw the 18 built-in tools.
- Custom-first dispatch: a tool call whose name is registered in `customActions` now runs through the handler with its raw arguments in every execution path (including batched calls); the handler owns the argument shape, so non-built-in-shaped arguments no longer abort the run as "invalid tool call".
- Terminal semantics for registered `done`/`fail` handlers: `done` completes the run only when the handler reports success (a `recoverable: true` failure feeds back to the model and the loop continues); `fail` ends the run with the handler's message.
- A custom descriptor named like a built-in tool overrides that built-in definition; the built-in set itself is never modified.
- Fixed a double-execution bug: the second execution pass re-ran tool calls that a registered handler had already executed (a custom tool could run twice per response). The pass now skips every call whose name has a registered handler.

## 0.12.0

- Added retry/recovery engine with configurable exponential backoff for transient LLM failures.
- Added custom tools extension API — register `CustomActionHandler` implementations for developer-defined actions.
- Added analytics/metrics collection with `CopilotMetrics` and `MetricsCollector` for success rates, duration, and step counts.
- Added conversation memory engine with `MemoryStore` interface and `InMemoryStore` for multi-turn context.
- Added parallel action execution — independent batched actions run concurrently via `Future.wait`.
- Added optional screenshot fallback for widgets with poor semantics.
- Added `@immutable` annotations to all immutable classes.
- Added dartdoc comments to all public APIs with code examples.
- Added Limitations, Performance, and Migration Guide sections to README.
- Refactored `CopilotSession` — extracted `PromptBuilder`, DRY terminal states with `_finish()` helper.
- Fixed hardcoded pointer IDs in `ActionExecutor` — now uses auto-incrementing counter.
- Fixed missing exports for `CustomAction` and `CustomActionHandler`.

## 0.11.0

- Expanded action set to 18 types: tap, long_press, type_text, clear_text, replace_text, set_text_selection, keyboard_action, scroll, drag, long_press_drag, slider_to_value, adjust_value, dismiss, system_back, request_confirmation, wait, done, fail.
- Added action batching — model can call multiple independent tools in one response.
- Added `CopilotAccessMode` with `fullAccess` and `askBeforeSensitiveActions`.
- Added `CopilotConfirmationRequest` and `CopilotConfirmationCallback` for user approval flows.
- Improved safety policy with custom `blockedLabels` patterns (String and RegExp).
- Added `CopilotRunResult` sealed types: `CopilotCompleted`, `CopilotFailed`, `CopilotCancelled`, `CopilotMaxStepsExceeded`.
- Rewrote README with full architecture docs, badges, API reference, and use cases.
- Fixed `FlagsCollection` analysis for Flutter 3.44.2 compatibility.
- Redesigned example app with interactive font scale, add task dialog, commerce demo semantics, profile save feedback, and copilot panel auto-scroll.

## 0.10.0

- Added explicit platform support for Android, iOS, Linux, macOS, Windows, and Web.
- Redesigned example app with polished Material 3 UI and improved UX.
- Added proper state management with `AppState` and `AppStateScope`.
- Added themed components: `CopilotPanel`, `PromptInput`, `StatCard`, `SectionHeader`.
- Improved accessibility semantics for copilot actions.
- Updated dependencies.

## 0.9.1

- Initial MVP package.
- Added `CopilotApp`, `CopilotController`, and `CopilotSession`.
- Added semantics scene capture and compression.
- Added provider-agnostic LLM adapter interface.
- Added fake and OpenAI LLM adapters.
- Added UI action executor for tap, text input, scroll, and wait.
- Added default safety policy for destructive labels.
- Added example app and focused tests.
