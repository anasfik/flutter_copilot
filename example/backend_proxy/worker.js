/**
 * Minimal Cloudflare Worker proxy for the flutter_copilot example.
 *
 * Why: an API key compiled into a Flutter app can be extracted by anyone
 * with the binary. Point the app at this Worker instead and keep the real
 * key server-side:
 *
 *   flutter run --dart-define=OPENAI_ENDPOINT=https://<your-worker>/v1/chat/completions
 *
 * Setup:
 *   npx wrangler secret put OPENAI_API_KEY
 *   npx wrangler deploy
 *
 * Only OpenAI-compatible chat-completions requests are forwarded; the
 * Worker strips any client-supplied Authorization header and injects its
 * own key.
 */

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (request.method !== 'POST' || url.pathname !== '/v1/chat/completions') {
      return Response.json({ error: 'not found' }, { status: 404 });
    }
    if (!env.OPENAI_API_KEY) {
      return Response.json(
        { error: 'proxy is not configured (missing OPENAI_API_KEY secret)' },
        { status: 500 },
      );
    }

    const headers = new Headers(request.headers);
    headers.set('Authorization', `Bearer ${env.OPENAI_API_KEY}`);
    headers.set('Content-Type', 'application/json');

    const upstream = await fetch(
      'https://api.openai.com/v1/chat/completions',
      { method: 'POST', headers, body: request.body },
    );

    return new Response(upstream.body, {
      status: upstream.status,
      headers: { 'Content-Type': 'application/json' },
    });
  },
};
