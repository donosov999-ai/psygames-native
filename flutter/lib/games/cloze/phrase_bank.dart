import '../languages/json_asset.dart';
import 'model.dart';

/// Keep the original corpus available to builds that use the legacy rules.
Future<Map<String, List<ClozePhrase>>> loadClozePhrases({
  required bool pilot,
}) async {
  final paths = [
    'assets/vocab/cloze-phrases.json',
    if (pilot) 'assets/vocab/learning-cloze-phrases.json',
  ];
  final phrases = <String, List<ClozePhrase>>{};
  for (final path in paths) {
    final data = await loadJsonAsset(path) as Map;
    for (final entry in data.entries) {
      final source = (entry.value as List).cast<Map>();
      phrases
          .putIfAbsent(entry.key as String, () => [])
          .addAll(
            source.map(
              (row) =>
                  ClozePhrase(row['text'] as String, row['answerEn'] as String),
            ),
          );
    }
  }
  return phrases;
}
