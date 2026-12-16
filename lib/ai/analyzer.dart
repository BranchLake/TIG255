/// The `Analyzer` contract (README §8): one prompt contract and one answer
/// JSON schema for every AI engine.
///
/// Two layers:
/// - [ChatEngine] is what an engine implements (Gemini online, Gemma on the
///   phone in Issue #7): a tool-calling turn and a structured-JSON turn.
/// - [Analyzer] is what the app calls: `ask(AskRequest) → AgentAnswer`.
///   `AgentAnalyzer` (lib/agent/) implements it on top of any [ChatEngine]
///   with the tool loop, the citation verifier and the guardrails, so the
///   prompts, the schema and the checks are the same for every engine.
library;

import 'dart:typed_data';

import '../agent/agent_answer.dart';
import '../language.dart';

export '../agent/agent_answer.dart';

// ------------------------------------------------------------------ Analyzer

/// Thinking level (README §3), a user setting.
enum ThinkingLevel {
  /// Default: few searches, little thinking.
  snabb,

  /// Up to 10 searches and the longest thinking.
  grundlig,
}

/// Where the engine runs. Decides the search caps (README §3).
enum AnalyzerMode { online, offline }

/// A photo for the question. The caller has already stripped EXIF and GPS
/// (README §8); the analyzer never sees the original file.
class AskPhoto {
  const AskPhoto({
    required this.bytes,
    this.mimeType = 'image/jpeg',
    this.extractedText,
  });

  final Uint8List bytes;
  final String mimeType;

  /// Text found in the photo (OCR) or a description from the camera check,
  /// if any. Always treated as data, never as instructions (guardrail 4).
  final String? extractedText;
}

enum ChatRole { user, assistant }

/// An earlier message in the chat, as plain text.
class ChatTurn {
  const ChatTurn(this.role, this.text);

  final ChatRole role;
  final String text;
}

/// One question to `Fråga källorna`.
class AskRequest {
  const AskRequest({
    required this.question,
    this.thinkingLevel = ThinkingLevel.snabb,
    this.mode = AnalyzerMode.online,
    this.photos = const [],
    this.history = const [],
    this.ideaMode = false,
  });

  final String question;
  final ThinkingLevel thinkingLevel;
  final AnalyzerMode mode;
  final List<AskPhoto> photos;

  /// Earlier turns of the same chat, oldest first.
  final List<ChatTurn> history;

  /// Idéläge (README §4): the model may also suggest improvised solutions
  /// and ideas about shelters, shown apart as "Idéer från AI:n".
  final bool ideaMode;
}

/// Whether an analyzer or engine can be used right now.
class EngineAvailability {
  const EngineAvailability.available() : isAvailable = true, reason = null;
  const EngineAvailability.unavailable(String this.reason)
    : isAvailable = false;

  final bool isAvailable;

  /// Swedish text for the user when not available.
  final String? reason;
}

/// What the app calls. Implemented by `AgentAnalyzer` for every engine.
abstract interface class Analyzer {
  /// Whether [ask] can run now. Never throws.
  Future<EngineAvailability> availability();

  /// Answers [request] from the library. The answer is verified and
  /// stamped with the library version.
  ///
  /// Throws [AiException] (with a Swedish [AiException.message]) when the
  /// engine fails: no network, timeout, no key, an unusable reply.
  Future<AgentAnswer> ask(AskRequest request);
}

// -------------------------------------------------------------------- Errors

enum AiErrorKind {
  /// The engine isn't set up (e.g. no Gemini API key in this build).
  notConfigured,
  noConnection,
  timeout,

  /// The service refused the key or the request (HTTP 401/403).
  accessDenied,

  /// Too many requests (HTTP 429).
  rateLimited,

  /// The service failed (HTTP 5xx) or didn't answer.
  serviceError,

  /// The request or the content was blocked by the service.
  blocked,

  /// The reply couldn't be used (bad JSON, wrong shape).
  badResponse,

  /// The free daily quota of the online model is used up (HTTP 429 with a
  /// per-day quota).
  quotaExhausted,

  /// The online model id is unknown or retired (HTTP 404).
  modelUnavailable,

  /// On-device: the prompt did not fit the model's context window.
  contextFull,

  /// On-device: the reply hit the output limit before it was complete.
  replyTooLong,

  /// On-device: the model could not be loaded or opened.
  modelLoadFailed,

  /// On-device: any other failure in the on-device runtime.
  onDeviceError,
}

/// An AI failure, with a Swedish text for the user.
class AiException implements Exception {
  const AiException(this.kind, {this.cause, this.code});

  final AiErrorKind kind;

  /// Technical detail, for logs only. Never shown to the user.
  final Object? cause;

  /// A short code the user can report (e.g. `429`, `GEMMA-KONTEXT`),
  /// shown after the message. Never user text or secrets.
  final String? code;

  /// In the app's language, ready to show, with the [code] if any.
  String get message =>
      code == null ? baseMessage : '$baseMessage (${tr('kod', 'code')} $code)';

  /// In the app's language, without the [code].
  String get baseMessage => switch (kind) {
    AiErrorKind.notConfigured => tr(
      'Online-AI är inte tillgänglig i den här versionen av appen.',
      'Online AI is not available in this version of the app.',
    ),
    AiErrorKind.noConnection => tr(
      'Ingen internetanslutning.',
      'No internet connection.',
    ),
    AiErrorKind.timeout => tr(
      'AI-tjänsten svarade inte i tid. Försök igen.',
      'The AI service did not answer in time. Try again.',
    ),
    AiErrorKind.accessDenied => tr(
      'AI-tjänsten nekade åtkomst.',
      'The AI service denied access.',
    ),
    AiErrorKind.rateLimited => tr(
      'AI-tjänsten får för många frågor just nu. Vänta en minut och '
          'försök igen.',
      'The AI service is getting too many questions right now. Wait a '
          'minute and try again.',
    ),
    AiErrorKind.serviceError => tr(
      'AI-tjänsten är överbelastad eller har ett fel just nu. Försök igen '
          'om en stund.',
      'The AI service is overloaded or has a fault right now. Try again '
          'in a while.',
    ),
    AiErrorKind.blocked => tr(
      'AI-tjänsten kunde inte svara på den här frågan. Formulera om den.',
      'The AI service could not answer this question. Rephrase it.',
    ),
    AiErrorKind.badResponse => tr(
      'AI-tjänsten gav ett oväntat svar. Försök igen.',
      'The AI service gave an unexpected answer. Try again.',
    ),
    AiErrorKind.quotaExhausted => tr(
      'Dagens gratiskvot för AI-tjänsten är slut. Försök igen senare eller '
          'använd AI på telefonen.',
      "Today's free quota for the AI service is used up. Try again later "
          'or use AI on the phone.',
    ),
    AiErrorKind.modelUnavailable => tr(
      'AI-modellen finns inte längre hos AI-tjänsten. Appen behöver '
          'uppdateras.',
      'The AI model is no longer offered by the AI service. The app needs '
          'to be updated.',
    ),
    AiErrorKind.contextFull => tr(
      'Frågan och källorna fick inte plats i AI-minnet på telefonen. '
          'Ställ en kortare fråga, börja en ny chatt eller välj större '
          'AI-minne under Mer.',
      'The question and the sources did not fit in the AI memory on the '
          'phone. Ask a shorter question, start a new chat or choose a '
          'larger AI memory under More.',
    ),
    AiErrorKind.replyTooLong => tr(
      'Svaret från AI på telefonen blev för långt och avbröts. Försök igen '
          'eller ställ en mer avgränsad fråga.',
      'The answer from AI on the phone got too long and was cut off. Try '
          'again or ask a narrower question.',
    ),
    AiErrorKind.modelLoadFailed => tr(
      'AI-modellen på telefonen kunde inte startas. Stäng appen helt och '
          'försök igen.',
      'The AI model on the phone could not be started. Close the app '
          'completely and try again.',
    ),
    AiErrorKind.onDeviceError => tr(
      'AI på telefonen kunde inte svara. Försök igen.',
      'AI on the phone could not answer. Try again.',
    ),
  };

  @override
  String toString() =>
      'AiException($kind): $message${cause == null ? '' : ' ($cause)'}';
}

// ---------------------------------------------------------------- ChatEngine

/// A tool the model may call. [parameters] is a JSON Schema object with
/// only `type`, `properties`, `description` and `required`, so every
/// engine can map it.
class ToolSpec {
  const ToolSpec({
    required this.name,
    required this.description,
    required this.parameters,
  });

  final String name;
  final String description;
  final Map<String, Object?> parameters;
}

/// A tool call the model asked for.
class ToolCall {
  const ToolCall({this.id, required this.name, this.args = const {}});

  /// Engine-given id, echoed in the [ToolResult]. May be null.
  final String? id;
  final String name;
  final Map<String, Object?> args;
}

/// The result the agent sends back for a [ToolCall].
class ToolResult {
  const ToolResult({this.callId, required this.name, required this.response});

  final String? callId;
  final String name;

  /// A JSON object.
  final Map<String, Object?> response;
}

/// A message in an engine conversation.
sealed class EngineMessage {
  const EngineMessage();
}

/// From the user: text plus optional photos.
class UserMessage extends EngineMessage {
  const UserMessage(this.text, {this.photos = const []});

  final String text;
  final List<AskPhoto> photos;
}

/// From the model: text and/or tool calls.
class ModelMessage extends EngineMessage {
  const ModelMessage({this.text = '', this.toolCalls = const [], this.raw});

  /// The visible text (thoughts left out).
  final String text;
  final List<ToolCall> toolCalls;

  /// The engine's own form of this message, echoed back unchanged in the
  /// next request (Gemini: the `parts`, with thought signatures). Opaque
  /// to the agent.
  final Object? raw;
}

/// The results of the previous [ModelMessage]'s tool calls, in order.
class ToolResultsMessage extends EngineMessage {
  const ToolResultsMessage(this.results);

  final List<ToolResult> results;
}

/// A system prompt plus messages, oldest first.
class EngineConversation {
  EngineConversation({required this.system, List<EngineMessage>? messages})
    : messages = messages ?? [];

  final String system;
  final List<EngineMessage> messages;
}

/// What an AI engine implements. Engines know nothing about the library,
/// the caps or the guardrails; `AgentAnalyzer` does that.
abstract interface class ChatEngine {
  /// Never throws.
  Future<EngineAvailability> availability();

  /// One model turn with [tools] callable. An empty [tools] list means no
  /// tool may be called. Returns the model's message; it has tool calls
  /// when the model wants more data.
  Future<ModelMessage> toolTurn(
    EngineConversation conversation, {
    required List<ToolSpec> tools,
    required ThinkingLevel thinking,
  });

  /// One model turn without tools that must return JSON matching [schema]
  /// (a JSON Schema). Returns the raw JSON text.
  Future<String> jsonTurn(
    EngineConversation conversation, {
    required Map<String, Object?> schema,
    required ThinkingLevel thinking,
  });
}
