import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_copilot/flutter_copilot.dart';

void main() {
  test('cancel during in-flight LLM call: cancelled, nothing executed',
      () async {
    final llm = _CompleterLlm(
      LlmResponse(
        toolCall: LlmToolCall(
          id: 'c1',
          name: 'tap',
          arguments: const <String, Object?>{'id': 'n1'},
        ),
      ),
    );
    final executor = _CountingExecutor();
    var cancelled = false;
    final session = CopilotSession(
      goal: 'Tap settings',
      config: CopilotConfig(llm: llm, settleDelay: Duration.zero),
      emit: (_) {},
      capture: _FakeCapture(),
      executor: executor,
      isCancelled: () => cancelled,
    );

    final running = session.run();
    await llm.called.future;
    cancelled = true;
    llm.release();

    final result = await running;
    expect(result, isA<CopilotCancelled>());
    expect(executor.count, 0,
        reason: 'a cancelled run must never execute stale tool calls');
  });

  testWidgets('controller.cancel() cancels the active run', (tester) async {
    final llm = _CompleterLlm(
      LlmResponse(
        toolCall: LlmToolCall(
          id: 'c1',
          name: 'tap',
          arguments: const <String, Object?>{'id': 'n1'},
        ),
      ),
    );
    final controller = CopilotController(
      CopilotConfig(llm: llm, settleDelay: Duration.zero),
    );
    addTearDown(controller.dispose);

    final running = controller.run('Tap settings');
    await tester.pump();
    controller.cancel();
    llm.release();

    expect(await running, isA<CopilotCancelled>());
  });

  test('LLM call exceeding llmTimeout fails instead of hanging', () async {
    final session = CopilotSession(
      goal: 'Tap settings',
      config: CopilotConfig(
        llm: _HangingLlm(),
        settleDelay: Duration.zero,
        llmTimeout: const Duration(milliseconds: 50),
      ),
      emit: (_) {},
      capture: _FakeCapture(),
      executor: _CountingExecutor(),
    );

    final result = await session.run();
    expect(result, isA<CopilotFailed>());
    expect((result as CopilotFailed).reason, contains('timed out'));
  });
}

class _CompleterLlm implements LlmAdapter {
  _CompleterLlm(this.response);
  final LlmResponse response;
  final called = Completer<void>();
  final _release = Completer<void>();

  void release() {
    if (!_release.isCompleted) _release.complete();
  }

  @override
  Future<LlmResponse> complete({
    required List<LlmMessage> messages,
    required List<LlmTool> tools,
  }) async {
    if (!called.isCompleted) called.complete();
    await _release.future;
    return response;
  }
}

class _HangingLlm implements LlmAdapter {
  @override
  Future<LlmResponse> complete({
    required List<LlmMessage> messages,
    required List<LlmTool> tools,
  }) async {
    await Future<void>.delayed(const Duration(seconds: 2));
    return const LlmResponse(
      toolCall: LlmToolCall(
        id: 'c1',
        name: 'done',
        arguments: <String, Object?>{'summary': 'Late.'},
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

class _CountingExecutor extends ActionExecutor {
  var count = 0;

  @override
  Future<ActionResult> execute(
      CopilotAction action, SceneGraph latestScene) async {
    count++;
    return ActionResult.success('Tapped Settings.');
  }
}
