import '../analyzer.dart';

/// One call to the on-device model. The runtime turns it into native calls.
class GemmaRequest {
  const GemmaRequest({
    required this.system,
    required this.messages,
    this.tools = const [],
    this.jsonSchema,
    this.thinking = false,
  });

  final String system;
  final List<EngineMessage> messages;

  /// Tools the model may call. Empty when [jsonSchema] is set (the package
  /// refuses tools and thinking together with a response format).
  final List<ToolSpec> tools;

  /// When set, the reply must be JSON matching this schema.
  final Map<String, Object?>? jsonSchema;

  /// Thinking on (Grundlig). Always false together with [jsonSchema].
  final bool thinking;

  bool get hasPhotos => messages.any(
    (m) => m is UserMessage && m.photos.isNotEmpty,
  );
}

/// What the model said: text and/or tool calls.
class GemmaReply {
  const GemmaReply({this.text = '', this.toolCalls = const []});

  final String text;
  final List<ToolCall> toolCalls;
}

/// The thin layer over the native engine (flutter_edge_ai / LiteRT-LM).
/// Tests use a fake; `EdgeAiGemmaRuntime` is the real one.
abstract interface class GemmaRuntime {
  /// False on devices without native code, such as x86_64 emulators.
  bool get isSupportedHere;

  /// True when the model file is on the device.
  Future<bool> isInstalled();

  /// Runs one turn. Throws on native failure.
  Future<GemmaReply> generate(GemmaRequest request);
}
