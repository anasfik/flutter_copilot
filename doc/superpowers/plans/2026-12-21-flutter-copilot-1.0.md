# flutter_copilot 1.0 Implementation Plan

**Status:** Completed — shipped in 1.0.0 on 2026-12-21. Task 6's CI workflow was added for the release and then removed at maintainer direction (no GitHub Actions reliance); see the spec's Outcome section for all deviations.

**Goal:** Ship-ready 1.0: correct prompt history, real multimodal, cancel/timeout, 3 provider adapters, packaged UI, proxy example, CI.
**Spec:** `doc/superpowers/specs/2026-12-21-flutter-copilot-1.0-design.md`
**Constraints:** no new deps (http only); backward-compatible API except `buildActionResultMessages`; no commits/push/publish without explicit ask.

## Review Focus
- Cancel mid-LLM-call must return `CopilotCancelled`, never execute stale tool calls.
- Provider error JSON (non-2xx, malformed body) becomes `LlmException`, not `TypeError`.
- Tool history must pair every assistant `toolCalls` entry with a `tool` message (strict providers reject unpaired calls).
- Screenshot attached only when fallback rule triggers; absent image must not change OpenAI string-content serialization.
- Anthropic/Gemini system prompt must not leak as a user/system chat message in native formats.

### Task 1: Linear tool history + multimodal message
Files: `lib/src/llm/llm_message.dart`, `lib/src/session/prompt_builder.dart`, `lib/src/copilot_session.dart`, `lib/src/scene/scene_enhancer.dart` (remove JSON stuffing use), `lib/src/llm/openai_llm_adapter.dart`
Test: `test/tool_history_test.dart` (recording adapter: step2 messages contain assistant toolCalls + tool result for step1 exactly once; image message carries `imageBase64`)
- [x] Write failing tests; run (`flutter test test/tool_history_test.dart`) expect FAIL
- [x] `LlmMessage`: add `toolCalls`, `imageBase64`, `imageMimeType` fields + `assistantWithToolCalls` factory; `buildSceneMessage(json, {imageBase64})`
- [x] `PromptBuilder.buildToolHistory(calls, results)` replaces `buildActionResultMessages`; session appends per-step history (no accumulation resend), keeps `actionResults` only for `_finish` metrics payload
- [x] Session attaches screenshot to scene message; OpenAI `_messageToJson` emits content parts when image present, includes assistant `tool_calls`
- [x] Run tests PASS (full suite)

### Task 2: Cancel + LLM timeout
Files: `lib/src/copilot_config.dart` (`llmTimeout=60s`), `lib/src/copilot_session.dart`, `lib/src/copilot_controller.dart` (`cancel()`)
Test: `test/cancel_timeout_test.dart` (slow adapter + cancel -> `CopilotCancelled`, executor never called; hanging adapter + 50ms timeout -> `CopilotFailed` timeout reason)
- [x] Failing tests; verify RED
- [x] Session: `isCancelled` callback checked loop-top/after-LLM/after-settle; wrap complete with `.timeout(config.llmTimeout)` -> `LlmException`
- [x] Controller: `_cancelRequested` flag reset per run, `cancel()` sets it; `dispose()` cancels active run
- [x] Full suite PASS

### Task 3: Anthropic + Gemini adapters
Files: `lib/src/llm/anthropic_llm_adapter.dart`, `lib/src/llm/gemini_llm_adapter.dart`, `lib/src/llm/llm_tool.dart` (`toAnthropicToolJson`, `toGeminiToolJson`), exports
Test: `test/provider_adapters_test.dart` (MockClient canned JSON: request shape system/tools/tool_result/image; response tool_use/functionCall parsing; error -> LlmException)
- [x] Failing tests; verify RED
- [x] Implement adapters with injectable `http.Client`
- [x] Full suite PASS

### Task 4: Packaged CopilotPanel widget
Files: `lib/src/ui/copilot_panel.dart`, export in `lib/flutter_copilot.dart`
Test: `test/copilot_panel_test.dart` (pump panel with fake controller config, enter goal, tap Run -> completed text; cancel button visible while running)
- [x] Failing test; verify RED
- [x] Minimal Material panel: TextField, Run/Cancel, status line from `controller.events`
- [x] Full suite PASS

### Task 5: Example without codegen + proxy example
Files: `example/lib/env/env.dart` (`String.fromEnvironment`), `example/pubspec.yaml` (drop envied/build_runner), root `.gitignore`, `example/backend_proxy/worker.js` + README
- [x] `flutter analyze` root clean on fresh-clone state (no env.g.dart)
- [x] `flutter build web` in example PASS

### Task 6: Release prep 1.0.0
Files: `pubspec.yaml` 1.0.0, `CHANGELOG.md`, `README.md` (providers, cancel/timeout, security+proxy, multimodal), `.github/workflows/ci.yml`
- [x] `flutter analyze` + `flutter test` PASS
- [x] `dart pub publish --dry-run` PASS
- [x] Report diff; ask before push/publish (approval-gated)
