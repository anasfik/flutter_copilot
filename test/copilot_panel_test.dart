import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_copilot/flutter_copilot.dart';

class _SlowAdapter implements LlmAdapter {
  final completer = Completer<LlmResponse>();

  @override
  Future<LlmResponse> complete({
    required List<LlmMessage> messages,
    required List<LlmTool> tools,
  }) =>
      completer.future;
}

void main() {
  testWidgets('run button completes and shows summary', (tester) async {
    await tester.pumpWidget(
      CopilotApp(
        config: CopilotConfig(llm: FakeLlmAdapter(const <LlmToolCall>[])),
        child: const MaterialApp(
          home: Scaffold(body: CopilotPanel()),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'do the thing');
    await tester.tap(find.text('Run'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Completed'), findsWidgets);
    expect(find.textContaining('Fake plan completed.'), findsWidgets);
    expect(find.text('Cancel'), findsNothing);
  });

  testWidgets('cancel is visible while running and cancels the run',
      (tester) async {
    final adapter = _SlowAdapter();
    final controller =
        CopilotController(CopilotConfig(llm: adapter));
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CopilotPanel(controller: controller)),
      ),
    );

    await tester.enterText(find.byType(TextField), 'slow goal');
    await tester.tap(find.text('Run'));
    await tester.pump();

    expect(find.text('Cancel'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    adapter.completer.complete(const LlmResponse(
      toolCall: LlmToolCall(
        id: 'c1',
        name: 'done',
        arguments: <String, Object?>{'summary': 'should not run'},
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('Cancelled'), findsWidgets);
  });
}
