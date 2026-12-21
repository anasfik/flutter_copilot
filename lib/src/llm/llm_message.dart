import 'llm_adapter.dart';

/// Chat message role.
enum LlmRole { system, user, assistant, tool }

/// Chat message sent to an LLM adapter.
class LlmMessage {
  /// Creates a chat message.
  const LlmMessage({
    required this.role,
    required this.content,
    this.toolCallId,
    this.toolCalls = const <LlmToolCall>[],
    this.imageBase64,
    this.imageMimeType,
  });

  /// Message role.
  final LlmRole role;

  /// Message content.
  final String content;

  /// Tool call id for tool-role messages.
  final String? toolCallId;

  /// Tool calls made by an assistant message (tool-history pairing).
  final List<LlmToolCall> toolCalls;

  /// Base64-encoded image attached to this message, if any.
  final String? imageBase64;

  /// MIME type of [imageBase64] (e.g. `image/png`).
  final String? imageMimeType;

  /// Creates a system message.
  factory LlmMessage.system(String content) =>
      LlmMessage(role: LlmRole.system, content: content);

  /// Creates a user message.
  factory LlmMessage.user(String content) =>
      LlmMessage(role: LlmRole.user, content: content);

  /// Creates an assistant message.
  factory LlmMessage.assistant(String content) =>
      LlmMessage(role: LlmRole.assistant, content: content);

  /// Creates an assistant message carrying the tool calls it selected.
  factory LlmMessage.assistantWithToolCalls(List<LlmToolCall> calls) =>
      LlmMessage(
        role: LlmRole.assistant,
        content: '',
        toolCalls: calls,
      );

  /// Creates a tool result message.
  factory LlmMessage.tool(String id, String content) {
    return LlmMessage(role: LlmRole.tool, content: content, toolCallId: id);
  }
}
