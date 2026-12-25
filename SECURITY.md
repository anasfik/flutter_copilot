# Security policy

This policy covers `flutter_copilot`, including its provider adapters, UI action execution, semantic scene handling, and bundled example.

Please report a suspected vulnerability privately by emailing [work@gwhyyy.com](mailto:work@gwhyyy.com). Do not open a public issue or pull request containing vulnerability details, credentials, or private user data.

Treat user goals, semantic labels, model messages, and optional screenshots as potentially sensitive. Scene JSON is sent to the configured model provider; when screenshot context is enabled, an image may also be sent. Keep screenshots disabled where they are unnecessary and avoid exposing sensitive UI to the copilot. Do not embed long-lived provider API keys in distributed apps.

Keep approval gates and denied targets appropriate to the host app. Do not rely on model output as authorization; independently protect consequential operations and custom tool handlers. Never bypass approval for testing against real accounts or data.

A useful report includes:

- The package version, Flutter/Dart version, platform, provider and model.
- A minimal fixture or fake-adapter reproduction that shows the relevant scene/action and safety policy, with no real account data.
- Whether screenshot capture, custom tools, or confirmation policies are enabled, and the expected versus actual behavior.

When practical, reproduce against the latest published release and state the exact version you tested. Coordinate disclosure with the maintainer before publishing technical details. There is no guaranteed response or fix deadline.

For ordinary bugs, feature requests, or usage questions without sensitive information, use [GitHub Issues](https://github.com/anasfik/flutter_copilot/issues).
