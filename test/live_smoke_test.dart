// Opt-in live provider smoke tests.
//
// These tests are SKIPPED unless API keys are supplied at run time via
// `--dart-define`, so the default `flutter test` run never touches the
// network and never needs credentials:
//
//   flutter test test/live_smoke_test.dart \
//     --dart-define=OPENAI_API_KEY=... \
//     --dart-define=ANTHROPIC_API_KEY=... \
//     --dart-define=GEMINI_API_KEY=...
//
// Each test makes ONE real provider request asking the model to call the
// built-in `tap` tool, and asserts a well-formed tool call comes back.
import 'package:flutter_copilot/flutter_copilot.dart';
import 'package:flutter_test/flutter_test.dart';

const _openAiKey = String.fromEnvironment('OPENAI_API_KEY');
const _openAiModel = String.fromEnvironment('OPENAI_MODEL', defaultValue: 'gpt-4.1');
const _anthropicKey = String.fromEnvironment('ANTHROPIC_API_KEY');
const _anthropicModel =
    String.fromEnvironment('ANTHROPIC_MODEL', defaultValue: 'claude-sonnet-4-5');
const _geminiKey = String.fromEnvironment('GEMINI_API_KEY');
const _geminiAltKey = String.fromEnvironment('GOOGLE_GENERATIVE_AI_API_KEY');
const _geminiModel =
    String.fromEnvironment('GEMINI_MODEL', defaultValue: 'gemini-2.5-flash');

List<LlmMessage> _messages() => <LlmMessage>[
      LlmMessage.system(
        'You are a UI automation assistant. When asked to tap something, '
        'always call the tap tool.',
      ),
      LlmMessage.user('Tap the UI element with id "n42".'),
    ];

Future<void> _expectTapCall(LlmAdapter adapter) async {
  final response = await adapter
      .complete(messages: _messages(), tools: copilotTools)
      .timeout(const Duration(seconds: 60));
  expect(
    response.allToolCalls,
    isNotEmpty,
    reason: 'provider returned no tool call (content: ${response.content})',
  );
  final call = response.allToolCalls.first;
  expect(call.name, 'tap');
  expect(call.arguments['id'], isA<String>());
  expect(call.id, isNotEmpty);
}

void main() {
  test(
    'live OpenAI adapter returns a tap tool call',
    () => _expectTapCall(OpenAILlmAdapter(apiKey: _openAiKey, model: _openAiModel)),
    skip: _openAiKey.isEmpty
        ? 'OPENAI_API_KEY not provided via --dart-define'
        : false,
  );

  test(
    'live Anthropic adapter returns a tap tool call',
    () => _expectTapCall(
      AnthropicLlmAdapter(apiKey: _anthropicKey, model: _anthropicModel),
    ),
    skip: _anthropicKey.isEmpty
        ? 'ANTHROPIC_API_KEY not provided via --dart-define'
        : false,
  );

  final geminiKey = _geminiKey.isNotEmpty ? _geminiKey : _geminiAltKey;
  test(
    'live Gemini adapter returns a tap tool call',
    () => _expectTapCall(GeminiLlmAdapter(apiKey: geminiKey, model: _geminiModel)),
    skip: geminiKey.isEmpty
        ? 'GEMINI_API_KEY not provided via --dart-define'
        : false,
  );
}
