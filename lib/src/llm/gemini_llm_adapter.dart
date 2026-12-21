import 'dart:convert';

import 'package:http/http.dart' as http;

import 'llm_adapter.dart';
import 'llm_message.dart';
import 'llm_tool.dart';
import 'openai_llm_adapter.dart' show LlmException;

/// LLM adapter for the Gemini generateContent API.
class GeminiLlmAdapter implements LlmAdapter {
  /// Creates a Gemini adapter.
  GeminiLlmAdapter({
    required this.apiKey,
    this.model = 'gemini-2.5-flash',
    Uri? endpoint,
    http.Client? client,
  })  : endpoint = endpoint ??
            Uri.parse(
                'https://generativelanguage.googleapis.com/v1beta/models/'
                '$model:generateContent'),
        _client = client ?? http.Client();

  /// API key sent as `x-goog-api-key`.
  final String apiKey;

  /// Model name passed to the provider.
  final String model;

  /// generateContent endpoint.
  final Uri endpoint;
  final http.Client _client;

  int _callCounter = 0;

  /// Sends [messages] and [tools] to generateContent.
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
        'x-goog-api-key': apiKey,
        'content-type': 'application/json',
      },
      body: jsonEncode(<String, Object?>{
        if (system.isNotEmpty)
          'systemInstruction': <String, Object?>{
            'parts': <Object?>[
              <String, Object?>{'text': system},
            ],
          },
        'contents': _contentsToJson(messages),
        if (tools.isNotEmpty)
          'tools': <Object?>[
            <String, Object?>{
              'functionDeclarations': <Object?>[
                for (final tool in tools)
                  <String, Object?>{
                    'name': tool.name,
                    'description': tool.description,
                    'parameters': _sanitizeSchema(tool.parameters),
                  },
              ],
            },
          ],
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw LlmException(
          'Gemini request failed (${response.statusCode}): ${response.body}');
    }

    try {
      final decoded = jsonDecode(response.body) as Map<String, Object?>;
      final candidates = decoded['candidates'] as List<Object?>?;
      if (candidates == null || candidates.isEmpty) {
        throw const LlmException('Gemini response did not contain candidates.');
      }
      final content =
          (candidates.first! as Map<Object?, Object?>).cast<String, Object?>()[
              'content'] as Map<Object?, Object?>?;
      final parts = (content?['parts'] as List<Object?>?) ??
          const <Object?>[];
      final text = StringBuffer();
      final calls = <LlmToolCall>[];
      for (final part in parts) {
        if (part is! Map<Object?, Object?>) continue;
        final p = part.cast<String, Object?>();
        final txt = p['text'];
        if (txt is String) text.write(txt);
        final fc = p['functionCall'];
        if (fc is Map<Object?, Object?>) {
          final call = fc.cast<String, Object?>();
          final args = call['args'];
          calls.add(LlmToolCall(
            id: call['id'] as String? ??
                'gemini_call_${_callCounter++}',
            name: call['name'] as String? ?? '',
            arguments: args is Map<Object?, Object?>
                ? args.cast<String, Object?>()
                : <String, Object?>{},
          ));
        }
      }
      return LlmResponse(
        content: text.toString(),
        toolCall: calls.isEmpty ? null : calls.first,
        toolCalls: calls,
      );
    } on LlmException {
      rethrow;
    } on FormatException catch (e) {
      throw LlmException('Gemini response was not valid JSON: $e');
    } on TypeError catch (e) {
      throw LlmException('Gemini response had an unexpected shape: $e');
    }
  }

  List<Object?> _contentsToJson(List<LlmMessage> messages) {
    // functionResponse needs the function name for each tool call id.
    final nameById = <String, String>{
      for (final m in messages)
        for (final call in m.toolCalls) call.id: call.name,
    };

    final out = <Map<String, Object?>>[];
    void add(String role, List<Object?> parts) {
      if (parts.isEmpty) return;
      final last = out.isEmpty ? null : out.last;
      if (last != null && last['role'] == role) {
        (last['parts']! as List<Object?>).addAll(parts);
      } else {
        out.add(<String, Object?>{'role': role, 'parts': <Object?>[...parts]});
      }
    }

    for (final message in messages) {
      switch (message.role) {
        case LlmRole.system:
          break; // Sent as systemInstruction, not as a turn.
        case LlmRole.tool:
          add('user', <Object?>[
            <String, Object?>{
              'functionResponse': <String, Object?>{
                'name': nameById[message.toolCallId] ?? '',
                if (message.toolCallId != null) 'id': message.toolCallId,
                'response': _toolResponse(message.content),
              },
            },
          ]);
        case LlmRole.user:
        case LlmRole.assistant:
          final role = message.role == LlmRole.assistant ? 'model' : 'user';
          add(role, <Object?>[
            if (message.content.isNotEmpty ||
                (message.toolCalls.isEmpty && message.imageBase64 == null))
              <String, Object?>{'text': message.content},
            if (message.imageBase64 != null)
              <String, Object?>{
                'inlineData': <String, Object?>{
                  'mimeType': message.imageMimeType ?? 'image/png',
                  'data': message.imageBase64,
                },
              },
            for (final call in message.toolCalls)
              <String, Object?>{
                'functionCall': <String, Object?>{
                  'name': call.name,
                  'args': call.arguments,
                  if (call.id.isNotEmpty) 'id': call.id,
                },
              },
          ]);
      }
    }
    return out;
  }

  Map<String, Object?> _toolResponse(String content) {
    Object? decoded;
    try {
      decoded = jsonDecode(content);
    } on FormatException {
      decoded = null;
    }
    // ponytail: JSON object results are exposed under `result`; anything
    // else is wrapped so `response` stays a Struct as Gemini requires.
    return <String, Object?>{
      'result': decoded is Map<Object?, Object?>
          ? decoded.cast<String, Object?>()
          : <String, Object?>{'content': content},
    };
  }

  /// Uppercases schema `type` values and drops keys Gemini rejects.
  Object? _sanitizeSchema(Object? value) {
    if (value is Map<Object?, Object?>) {
      return <String, Object?>{
        for (final entry in value.entries)
          if (entry.key != 'additionalProperties' &&
              entry.key != r'$schema')
            entry.key.toString():
                entry.key == 'type' && entry.value is String
                    ? (entry.value! as String).toUpperCase()
                    : _sanitizeSchema(entry.value),
      };
    }
    if (value is List<Object?>) {
      return <Object?>[for (final v in value) _sanitizeSchema(v)];
    }
    return value;
  }
}
