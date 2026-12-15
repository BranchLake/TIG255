import '../../agent/agent_analyzer.dart';
import '../../agent/tools.dart';
import '../../library/library_repository.dart';
import 'gemini_engine.dart';

/// The online [AgentAnalyzer] (README §5, §8): the shared agent loop on
/// [GeminiEngine].
class GeminiAnalyzer extends AgentAnalyzer {
  GeminiAnalyzer({
    required LibraryRepository library,
    required super.retriever,
    GeminiEngine? engine,
  }) : super(
         engine: engine ?? GeminiEngine(),
         sections: RepositorySectionSource(library),
         libraryVersion: library.libraryVersion,
       );
}
