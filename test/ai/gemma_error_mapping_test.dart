import 'dart:async';

import 'package:flutter_edge_ai/flutter_edge_ai.dart' as edge;
import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/gemma/edge_ai_runtime.dart';

void main() {
  (AiErrorKind, String?) map(Object e) {
    final x = EdgeAiGemmaRuntime.mapError(e);
    return (x.kind, x.code);
  }

  test('runtime failures get a specific kind and code', () {
    expect(map(const edge.ContextLimitException('1234 > 4096')), (
      AiErrorKind.contextFull,
      'GEMMA-KONTEXT',
    ));
    expect(
      map(
        const edge.IncompleteStructuredOutputException(
          'cut',
          end: edge.TurnEnd.outputLimit,
          partialText: '{"paragraphs":[',
        ),
      ),
      (AiErrorKind.replyTooLong, 'GEMMA-LÄNGD'),
    );
    expect(
      map(
        const edge.IncompleteStructuredOutputException(
          'full',
          end: edge.TurnEnd.contextLimit,
          partialText: '',
        ),
      ),
      (AiErrorKind.contextFull, 'GEMMA-KONTEXT'),
    );
    expect(
      map(const edge.NonConformingStructuredOutputException('x', text: 'y')),
      (AiErrorKind.badResponse, 'GEMMA-JSON'),
    );
    expect(map(const edge.ResponseFormatUnsupportedException('no')), (
      AiErrorKind.onDeviceError,
      'GEMMA-FORMAT',
    ));
    expect(map(TimeoutException('slow')), (AiErrorKind.timeout, 'GEMMA-TID'));
    expect(map(StateError('closed')), (
      AiErrorKind.onDeviceError,
      'GEMMA-STÄNGD',
    ));
    expect(map(Exception('Input token count exceeds the context window')), (
      AiErrorKind.contextFull,
      'GEMMA-KONTEXT',
    ));
    expect(map(Exception('native crash')), (
      AiErrorKind.onDeviceError,
      'GEMMA-FEL',
    ));
  });

  test('messages are Swedish, honest about the phone, and carry the code', () {
    for (final kind in [
      AiErrorKind.contextFull,
      AiErrorKind.replyTooLong,
      AiErrorKind.modelLoadFailed,
      AiErrorKind.onDeviceError,
    ]) {
      final m = AiException(kind, code: 'GEMMA-X').message;
      expect(m, contains('telefonen'));
      expect(m, isNot(contains('AI-tjänsten')));
      expect(m, endsWith('(kod GEMMA-X)'));
    }
    expect(
      const AiException(AiErrorKind.contextFull).message,
      isNot(contains('kod')),
    );
  });

  test('the log line has the type and a short message, never the reply', () {
    final d = EdgeAiGemmaRuntime.describe(
      edge.IncompleteStructuredOutputException(
        'cut',
        end: edge.TurnEnd.outputLimit,
        partialText: 'HEMLIG ANVÄNDARTEXT',
      ),
    );
    expect(d, startsWith('IncompleteStructuredOutputException: cut'));
    expect(d, isNot(contains('HEMLIG')));
    expect(
      EdgeAiGemmaRuntime.describe(Exception('x' * 1000)).length,
      lessThan(400),
    );
  });

  test('every answer schema is well formed for the runtime', () {
    // ResponseFormat.jsonSchema throws ArgumentError on a malformed schema.
    for (final idea in [false, true]) {
      for (final onDevice in [false, true]) {
        final schema = answerSchema(ideaMode: idea, onDevice: onDevice);
        expect(() => edge.ResponseFormat.jsonSchema(schema), returnsNormally);
        expect(
          _keywords(schema).difference(edge.ResponseFormat.dialect),
          isEmpty,
        );
      }
    }
  });
}

Set<String> _keywords(Object? node) => switch (node) {
  Map() => {
    ...node.keys.cast<String>().where((k) => k != 'properties'),
    for (final e in node.entries)
      if (e.key == 'properties')
        for (final p in (e.value as Map).values) ..._keywords(p)
      else if (e.key == 'items')
        ..._keywords(e.value),
  },
  _ => {},
};
