import 'dart:async';

import 'package:flutter/material.dart';

import '../copilot_controller.dart';
import '../copilot_run_result.dart';
import '../logging/copilot_event.dart';

/// Minimal ready-made UI for running copilot goals.
///
/// Drop it inside a [CopilotApp] subtree (the controller is resolved from
/// the widget tree) or pass a [controller] explicitly:
///
/// ```dart
/// CopilotPanel()
/// ```
///
/// Shows a goal text field, Run/Cancel actions while a run is active, a
/// status line derived from the run result, and the latest copilot events.
class CopilotPanel extends StatefulWidget {
  /// Creates a copilot panel.
  const CopilotPanel({
    this.controller,
    this.hintText = 'Describe what the copilot should do…',
    this.initialGoal,
    this.onResult,
    super.key,
  });

  /// Controller to run goals on. When null, resolved from the nearest
  /// `CopilotApp` ancestor via [CopilotController.of].
  final CopilotController? controller;

  /// Placeholder text for the goal field.
  final String hintText;

  /// Initial text of the goal field.
  final String? initialGoal;

  /// Called with the result whenever a run finishes.
  final ValueChanged<CopilotRunResult>? onResult;

  @override
  State<CopilotPanel> createState() => _CopilotPanelState();
}

class _CopilotPanelState extends State<CopilotPanel> {
  final _goal = TextEditingController();
  final _events = <String>[];
  StreamSubscription<CopilotEvent>? _subscription;
  CopilotController? _subscribed;
  bool _running = false;
  String _status = 'Idle';

  CopilotController get _controller =>
      widget.controller ?? _subscribed!;

  @override
  void initState() {
    super.initState();
    _goal.text = widget.initialGoal ?? '';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = widget.controller;
    if (controller == null && _subscribed == null) {
      _subscribe(CopilotController.of(context));
    } else if (controller != null && controller != _subscribed) {
      _subscribe(controller);
    }
  }

  void _subscribe(CopilotController controller) {
    _subscription?.cancel();
    _subscribed = controller;
    _subscription = controller.events.listen((event) {
      if (!mounted) return;
      setState(() {
        _events.add(_describe(event));
        if (_events.length > 50) _events.removeAt(0);
      });
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _goal.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final goal = _goal.text.trim();
    if (goal.isEmpty || _running) return;
    setState(() {
      _running = true;
      _status = 'Running…';
    });
    final result = await _controller.run(goal);
    if (!mounted) return;
    setState(() {
      _running = false;
      _status = switch (result) {
        CopilotCompleted(:final summary) => 'Completed: $summary',
        CopilotFailed(:final reason) => 'Failed: $reason',
        CopilotCancelled() => 'Cancelled',
        CopilotMaxStepsExceeded(:final steps) =>
          'Stopped after $steps steps',
      };
    });
    widget.onResult?.call(result);
  }

  String _describe(CopilotEvent event) => switch (event) {
        CopilotStarted(:final goal) => 'Started: $goal',
        CopilotSceneCaptured(:final scene) =>
          'Captured ${scene.nodes.length} nodes',
        CopilotLlmRequestStarted(:final step) => 'Thinking (step $step)…',
        CopilotLlmRequestSucceeded() => 'Plan received',
        CopilotLlmRequestFailed(:final message) =>
          'LLM request failed: $message',
        CopilotActionPlanned(:final action) =>
          'Action: ${action.runtimeType}',
        CopilotActionExecuted(:final result) =>
          result.success ? 'Done: ${result.message}' : 'Failed: ${result.message}',
        CopilotConfirmationRequested(:final reason) =>
          'Confirmation requested: $reason',
        CopilotConfirmationResolved(:final approved) =>
          approved ? 'Confirmation approved' : 'Confirmation denied',
        CopilotFinished(:final message) => 'Finished: $message',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerLowest,
      elevation: 2,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _goal,
                    enabled: !_running,
                    decoration: InputDecoration(
                      hintText: widget.hintText,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _run(),
                  ),
                ),
                const SizedBox(width: 8),
                if (_running)
                  FilledButton(
                    onPressed: () => _controller.cancel(),
                    child: const Text('Cancel'),
                  )
                else
                  FilledButton(
                    onPressed: _run,
                    child: const Text('Run'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                if (_running)
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                if (_running) const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _status,
                    style: theme.textTheme.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            if (_events.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 160),
                child: ListView.builder(
                  shrinkWrap: true,
                  reverse: true,
                  itemCount: _events.length,
                  itemBuilder: (_, i) => Text(
                    _events[_events.length - 1 - i],
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
