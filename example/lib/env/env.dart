/// Compile-time environment for the example app.
///
/// Values come from `--dart-define` flags (never from a committed .env):
///
/// ```bash
/// flutter run --dart-define=OPENAI_API_KEY=sk-... \
///   --dart-define=OPENAI_MODEL=gpt-4.1 \
///   --dart-define=OPENAI_ENDPOINT=https://your-proxy.example/v1/chat/completions
/// ```
///
/// Prefer OPENAI_ENDPOINT pointing at a backend proxy (see
/// example/backend_proxy/) so no real API key ships inside the app.
abstract final class Env {
  static const String openaiApiKey =
      String.fromEnvironment('OPENAI_API_KEY');

  static const String openaiModel =
      String.fromEnvironment('OPENAI_MODEL', defaultValue: 'gpt-4.1');

  static const String openaiEndpoint =
      String.fromEnvironment('OPENAI_ENDPOINT');
}
