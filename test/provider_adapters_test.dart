import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_copilot/flutter_copilot.dart';

const _tool = LlmTool(
  name: 'tap',
  description: 'Tap',
  parameters: <String, Object?>{
    'type': 'object',
    'additionalProperties': false,
    'properties': <String, Object?>{
      'id': <String, Object?>{'type': 'string'},
    },
    'required': <String>['id'],
  },
);

List<LlmMessage> _history() => <LlmMessage>[
      LlmMessage.system('SYS'),
      LlmMessage.user('goal'),
      const LlmMessage(
        role: LlmRole.user,
        content: 'scene',
        imageBase64: 'QUJD',
        imageMimeType: 'image/png',
      ),
      LlmMessage.assistantWithToolCalls(const <LlmToolCall>[
        LlmToolCall(
          id: 'c1',
          name: 'tap',
          arguments: <String, Object?>{'id': 'n1'},
        ),
      ]),
      LlmMessage.tool('c1', '{"success":true}'),
    ];

void main() {
  group('AnthropicLlmAdapter', () {
    test('sends system, tools, image, tool_use and tool_result correctly',
        () async {
      late Map<String, Object?> body;
      final adapter = AnthropicLlmAdapter(
        apiKey: 'test-key',
        client: MockClient((request) async {
          body = jsonDecode(request.body) as Map<String, Object?>;
          return http.Response(
            jsonEncode(<String, Object?>{
              'content': <Object?>[
                <String, Object?>{'type': 'text', 'text': 'hi'},
                <String, Object?>{
                  'type': 'tool_use',
                  'id': 'toolu_1',
                  'name': 'tap',
                  'input': <String, Object?>{'id': 'n1'},
                },
              ],
            }),
            200,
            headers: const <String, String>{'content-type': 'application/json'},
          );
        }),
      );

      final response = await adapter.complete(
        messages: _history(),
        tools: const <LlmTool>[_tool],
      );

      expect(body['system'], 'SYS');
      expect(body['max_tokens'], isA<int>());
      final messages = body['messages']! as List<Object?>;
      expect(messages.every((m) => (m! as Map)['role'] != 'system'), isTrue);

      final blocks = <Map<String, Object?>>[
        for (final m in messages)
          for (final b in ((m! as Map)['content'] as List<Object?>))
            (b! as Map).cast<String, Object?>(),
      ];
      final image =
          blocks.firstWhere((b) => b['type'] == 'image');
      expect((image['source'] as Map)['media_type'], 'image/png');
      expect((image['source'] as Map)['data'], 'QUJD');

      final toolUse =
          blocks.firstWhere((b) => b['type'] == 'tool_use');
      expect(toolUse['id'], 'c1');
      expect(toolUse['name'], 'tap');
      expect(toolUse['input'], <String, Object?>{'id': 'n1'});

      final toolResult =
          blocks.firstWhere((b) => b['type'] == 'tool_result');
      expect(toolResult['tool_use_id'], 'c1');
      expect(toolResult['content'], '{"success":true}');

      final tools = body['tools']! as List<Object?>;
      final tool = (tools.single! as Map).cast<String, Object?>();
      expect(tool['name'], 'tap');
      expect(tool['input_schema'], containsPair('type', 'object'));

      final call = response.allToolCalls.single;
      expect(call.id, 'toolu_1');
      expect(call.name, 'tap');
      expect(call.arguments, <String, Object?>{'id': 'n1'});
      expect(response.content, 'hi');
    });

    test('non-2xx throws LlmException', () async {
      final adapter = AnthropicLlmAdapter(
        apiKey: 'bad',
        client: MockClient((_) async => http.Response('nope', 401)),
      );
      await expectLater(
        adapter.complete(messages: _history(), tools: const <LlmTool>[_tool]),
        throwsA(isA<LlmException>()),
      );
    });
  });

  group('GeminiLlmAdapter', () {
    test('sends systemInstruction, declarations, image, function pairing',
        () async {
      late Map<String, Object?> body;
      late Uri uri;
      final adapter = GeminiLlmAdapter(
        apiKey: 'test-key',
        client: MockClient((request) async {
          uri = request.url;
          body = jsonDecode(request.body) as Map<String, Object?>;
          return http.Response(
            jsonEncode(<String, Object?>{
              'candidates': <Object?>[
                <String, Object?>{
                  'content': <String, Object?>{
                    'parts': <Object?>[
                      <String, Object?>{
                        'functionCall': <String, Object?>{
                          'name': 'tap',
                          'args': <String, Object?>{'id': 'n1'},
                        },
                      },
                    ],
                  },
                },
              ],
            }),
            200,
            headers: const <String, String>{'content-type': 'application/json'},
          );
        }),
      );

      final response = await adapter.complete(
        messages: _history(),
        tools: const <LlmTool>[_tool],
      );

      expect(uri.toString(), contains('generateContent'));
      final system = body['systemInstruction']! as Map;
      expect(((system['parts']! as List).single! as Map)['text'], 'SYS');

      final contents = body['contents']! as List<Object?>;
      expect(
        contents.map((c) => (c! as Map)['role']),
        everyElement(anyOf('user', 'model')),
      );
      final parts = <Map<String, Object?>>[
        for (final c in contents)
          for (final p in ((c! as Map)['parts']! as List))
            (p! as Map).cast<String, Object?>(),
      ];

      final inline =
          parts.firstWhere((p) => p.containsKey('inlineData'));
      expect((inline['inlineData']! as Map)['mimeType'], 'image/png');
      expect((inline['inlineData']! as Map)['data'], 'QUJD');

      final fc = parts.firstWhere((p) => p.containsKey('functionCall'));
      expect((fc['functionCall']! as Map)['name'], 'tap');
      expect((fc['functionCall']! as Map)['args'],
          <String, Object?>{'id': 'n1'});

      final fr = parts.firstWhere((p) => p.containsKey('functionResponse'));
      final responseMap = (fr['functionResponse']! as Map).cast<String, Object?>();
      expect(responseMap['name'], 'tap');
      expect((responseMap['response']! as Map)['result'],
          containsPair('success', true));

      final decl = ((body['tools']! as List).single! as Map)['functionDeclarations']! as List;
      final params = ((decl.single! as Map)['parameters']! as Map)
          .cast<String, Object?>();
      expect(params['type'], 'OBJECT');
      expect(params.containsKey('additionalProperties'), isFalse);

      final call = response.allToolCalls.single;
      expect(call.name, 'tap');
      expect(call.arguments, <String, Object?>{'id': 'n1'});
      expect(call.id, isNotEmpty);
    });

    test('non-2xx throws LlmException', () async {
      final adapter = GeminiLlmAdapter(
        apiKey: 'bad',
        client: MockClient((_) async => http.Response('nope', 400)),
      );
      await expectLater(
        adapter.complete(messages: _history(), tools: const <LlmTool>[_tool]),
        throwsA(isA<LlmException>()),
      );
    });
  });
}
