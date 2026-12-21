import 'dart:convert';

import 'package:http/http.dart' as http;

import 'llm_adapter.dart';
import 'llm_message.dart';
import 'llm_tool.dart';
import 'openai_llm_adapter.dart' show LlmException;

/// LLM adapter for the Anthropic Messages API.
class AnthropicLlmAdapter implements LlmAdapter {
  /// Creates an Anthropic adapter.
  AnthropicLlmAdapter({
    required this.apiKey,
    this.model = 'claude-sonnet-4-5',
    this.maxTokens = 4096,
    Uri? endpoint,
    http.Client? client,
  })  : endpoint =
            endpoint ?? Uri.parse('https://api.anthropic.com/v1/messages'),
        _client = client ?? http.Client();

  /// API key sent as `x-api-key`.
  final String apiKey;

  /// Model name passed to the provider.
  final String model;

  /// Maximum output tokens (required by the Messages API).
  final int maxTokens;

  /// Messages endpoint.
  final Uri endpoint;
  final http.Client _client;

  /// Sends [messages] and [tools] to the Messages API.
  @override
  Future<LlmResponse> complete({
    required List<LlmMessage> messages,
    required List<LlmTool> tools,
  }) async {
    final system = <String>[
      for (final m in messages)
        if (m.role == LlmRole.system && m.content.isNotEmpty) m.content,
    ].join('\n');

    final response = await _client.post(
      endpoint,
      headers: <String, String>{
        'x-api-key': apiKey,
        'anthropic-version': '2023-06-01',
        'content-type': 'application/json',
      },
      body: jsonEncode(<String, Object?>{
        'model': model,
        'max_tokens': maxTokens,
        if (system.isNotEmpty) 'system': system,
        'messages': _messagesToJson(messages),
        if (tools.isNotEmpty)
          'tools': <Object?>[
            for (final tool in tools)
              <String, Object?>{
                'name': tool.name,
                'description': tool.description,
                'input_schema': tool.parameters,
              },
          ],
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw LlmException(
          'Anthropic request failed (${response.statusCode}): ${response.body}');
    }

    try {
      final decoded = jsonDecode(response.body) as Map<String, Object?>;
      final blocks = decoded['content'] as List<Object?>? ??
          const <Object?>[];
      final text = StringBuffer();
      final calls = <LlmToolCall>[];
      for (final block in blocks) {
        if (block is! Map<Object?, Object?>) continue;
        final b = block.cast<String, Object?>();
        if (b['type'] == 'text') {
          text.write(b['text'] as String? ?? '');
        } else if (b['type'] == 'tool_use') {
          final input = b['input'];
          calls.add(LlmToolCall(
            id: b['id'] as String? ?? '',
            name: b['name'] as String? ?? '',
            arguments: input is Map<Object?, Object?>
                ? input.cast<String, Object?>()
                : <String, Object?>{},
          ));
        }
      }
      return LlmResponse(
        content: text.toString(),
        toolCall: calls.isEmpty ? null : calls.first,
        toolCalls: calls,
      );
    } on FormatException catch (e) {
      throw LlmException('Anthropic response was not valid JSON: $e');
    } on TypeError catch (e) {
      throw LlmException('Anthropic response had an unexpected shape: $e');
    }
  }

  List<Object?> _messagesToJson(List<LlmMessage> messages) {
    final out = <Map<String, Object?>>[];
    void add(String role, List<Object?> blocks) {
      if (blocks.isEmpty) return;
      final last = out.isEmpty ? null : out.last;
      if (last != null && last['role'] == role) {
        (last['content']! as List<Object?>).addAll(blocks);
      } else {
        out.add(<String, Object?>{'role': role, 'content': <Object?>[...blocks]});
      }
    }

    for (final message in messages) {
      switch (message.role) {
        case LlmRole.system:
          break; // Sent top-level, not as a message.
        case LlmRole.tool:
          add('user', <Object?>[
            <String, Object?>{
              'type': 'tool_result',
              'tool_use_id': message.toolCallId ?? '',
              'content': message.content,
            },
          ]);
        case LlmRole.user:
        case LlmRole.assistant:
          final blocks = <Object?>[
            // ponytail: text block even when content is empty is skipped only
            // when the message carries tool calls or an image.
            if (message.content.isNotEmpty ||
                (message.toolCalls.isEmpty && message.imageBase64 == null))
              <String, Object?>{'type': 'text', 'text': message.content},
            if (message.imageBase64 != null)
              <String, Object?>{
                'type': 'image',
                'source': <String, Object?>{
                  'type': 'base64',
                  'media_type': message.imageMimeType ?? 'image/png',
                  'data': message.imageBase64,
                },
              },
            for (final call in message.toolCalls)
              <String, Object?>{
                'type': 'tool_use',
                'id': call.id,
                'name': call.name,
                'input': call.arguments,
              },
          ];
          add(message.role.name, blocks);
      }
    }
    return out;
  }
}
