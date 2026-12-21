import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_copilot/flutter_copilot.dart';

void main() {
  testWidgets('sends per-step tool history exactly once, no quadratic resend',
      (tester) async {
    final llm = _RecordingLlm();
    final session = CopilotSession(
      goal: 'Tap settings twice',
      config: CopilotConfig(llm: llm, settleDelay: Duration.zero),
      emit: (_) {},
      capture: _FakeCapture(),
      executor: _OkExecutor(),
    );

    final result = await session.run();
    expect(result, isA<CopilotCompleted>());
    expect(llm.calls, hasLength(3), reason: 'tap, tap, done');

    // Third request: history holds step1+step2 exactly once.
    final third = llm.calls[2];
    final toolMessages =
        third.where((m) => m.role == LlmRole.tool).toList();
    expect(toolMessages, hasLength(2));
    expect(toolMessages.map((m) => m.toolCallId), ['c1', 'c2']);
    expect(toolMessages.first.content, contains('"success":true'));

    final assistantToolMessages = third
        .where((m) => m.role == LlmRole.assistant && m.toolCalls.isNotEmpty)
        .toList();
    expect(assistantToolMessages, hasLength(2));
    expect(assistantToolMessages.first.toolCalls.single.name, 'tap');

    // Old fake-history text must not appear anywhere.
    expect(third.any((m) => m.content.contains('Selected actions JSON')),
        isFalse);
  });

  testWidgets('attaches screenshot as image on the scene message',
      (tester) async {
    final llm = _RecordingLlm();
    final session = CopilotSession(
      goal: 'Tap settings',
      config: CopilotConfig(
        llm: llm,
        settleDelay: Duration.zero,
        enableScreenshots: true,
        screenshotAsFallback: false,
      ),
      emit: (_) {},
      capture: _FakeCapture(),
      executor: _OkExecutor(),
      screenshotCapture: _FakeScreenshot(),
    );

    final result = await session.run();
    expect(result, isA<CopilotCompleted>());

    final sceneMessages = llm.calls.first
        .where((m) => m.content.startsWith('Current screen JSON:'))
        .toList();
    expect(sceneMessages, hasLength(1));
    expect(sceneMessages.single.imageBase64, 'QUJD');
    expect(sceneMessages.single.imageMimeType, 'image/png');
    // Base64 must not be stuffed into the JSON text any more.
    expect(sceneMessages.single.content, isNot(contains('QUJD')));
  });
}

class _RecordingLlm implements LlmAdapter {
  final calls = <List<LlmMessage>>[];
  var _step = 0;

  @override
  Future<LlmResponse> complete({
    required List<LlmMessage> messages,
    required List<LlmTool> tools,
  }) async {
    calls.add(List<LlmMessage>.from(messages));
    _step++;
    if (_step < 3) {
      return LlmResponse(
        toolCall: LlmToolCall(
          id: 'c$_step',
          name: 'tap',
          arguments: const <String, Object?>{'id': 'n1'},
        ),
      );
    }
    return const LlmResponse(
      toolCall: LlmToolCall(
        id: 'c3',
        name: 'done',
        arguments: <String, Object?>{'summary': 'Done.'},
      ),
    );
  }
}

class _FakeCapture extends SceneCapture {
  @override
  SceneGraph capture() {
    return SceneGraph(
      nodes: const <SceneNode>[
        SceneNode(
          id: 'n1',
          semanticsId: 1,
          rect: Rect.fromLTWH(0, 0, 120, 48),
          label: 'Settings',
          actions: <SceneAction>{SceneAction.tap},
        ),
      ],
      idToSemanticsId: const <String, int>{'n1': 1},
    );
  }
}

class _OkExecutor extends ActionExecutor {
  @override
  Future<ActionResult> execute(
      CopilotAction action, SceneGraph latestScene) async {
    return ActionResult.success('Tapped Settings.');
  }
}

class _FakeScreenshot extends ScreenshotCapture {
  @override
  Future<String?> captureAsBase64() async => 'QUJD';
}
