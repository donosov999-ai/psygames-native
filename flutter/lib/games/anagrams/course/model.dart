import '../model.dart';
import '../ring.dart';

const anagramCourseContentVersion = '2026.12.20.1';

enum AnagramCourseKind { native, foreign }

class AnagramCourseConfig {
  const AnagramCourseConfig({
    required this.kind,
    required this.baseLanguage,
    required this.targetLanguage,
    this.secondLanguage,
    this.contentVersion = anagramCourseContentVersion,
  });

  final AnagramCourseKind kind;
  final String baseLanguage;
  final String targetLanguage;
  final String? secondLanguage;
  final String contentVersion;

  String get progressId =>
      'anagrams-course-${kind.name}-$baseLanguage-$targetLanguage-${secondLanguage ?? 'none'}-$contentVersion';

  void validate() {
    if (baseLanguage.isEmpty || targetLanguage.isEmpty) {
      throw ArgumentError('Course languages must not be empty');
    }
    if (kind == AnagramCourseKind.native) {
      if (baseLanguage != targetLanguage || secondLanguage != null) {
        throw ArgumentError('Native course uses one language');
      }
      return;
    }
    if (baseLanguage == targetLanguage ||
        secondLanguage == baseLanguage ||
        secondLanguage == targetLanguage) {
      throw ArgumentError('Foreign course languages must be distinct');
    }
  }
}

class CourseTarget {
  const CourseTarget({
    required this.word,
    required this.rank,
    required this.translations,
  });

  final String word;
  final int rank;
  final Map<String, String> translations;
}

class CoursePack {
  const CoursePack({required this.id, required this.pack});

  final String id;
  final WordPack pack;
}

class CourseRing {
  const CourseRing({
    required this.id,
    required this.ring,
    required this.trapCount,
  });

  final String id;
  final Ring ring;
  final int trapCount;
}
