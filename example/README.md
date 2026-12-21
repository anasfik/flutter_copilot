# flutter_copilot example

Interactive demo app for `flutter_copilot` using the real `OpenAILlmAdapter`.
Configuration comes from `--dart-define` values (see `lib/env/env.dart`) — no
`.env` file and no code generation step.

Run it with a key baked in at build time (development only; anything in the
binary can be extracted):

```bash
cd example
flutter pub get
flutter run --dart-define=OPENAI_API_KEY=sk-...
```

Or keep the key server-side: deploy `backend_proxy/worker.js` (a minimal
Cloudflare Worker that injects the key from a secret), then point the app at it:

```bash
flutter run --dart-define=OPENAI_ENDPOINT=https://your-worker.example.workers.dev/v1/chat/completions
```

For another OpenAI-compatible provider, set `OPENAI_ENDPOINT` to its
`/chat/completions` URL and `OPENAI_MODEL` to a tool-calling model it serves.

Try prompts such as:

- Open settings and enable dark mode
- Go to profile, set the display name and email, then save
- Open tasks and mark Write release notes as done
- Go to tasks and show only active tasks
- Open settings and enable notifications and weekly email
- Open settings and set the font scale slider high
- Add the starter kit to the cart
- Open tasks and swipe Archive old invoices away
- Open tasks, search for release, then clear the search
- Reset demo data after asking me for confirmation

The app includes tabs, forms, switches, segmented controls, a slider,
cart buttons, search, pull-to-refresh, dismiss/confirmation flows, and a live
copilot event log so you can watch the agent plan and act through Flutter
semantics.
