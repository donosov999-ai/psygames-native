import 'json_asset.dart';

/// The learning pilot grows the shared catalog without changing the legacy
/// asset or the existing `v:<English headword>` keys. Core rows win identity
/// conflicts, including the legacy spelling of English infinitives.
Future<List<Map<String, String>>> loadLearningVocabulary() async =>
    _vocabulary ??= await _loadVocabulary();

List<Map<String, String>>? _vocabulary;

Future<List<Map<String, String>>> _loadVocabulary() async {
  final rows = <String, Map<String, String>>{};
  for (final file in const [
    'translation-vocab.json',
    'word-bank-cldr.json',
    'word-bank-modern.json',
    'word-bank-open-v2.json',
    'word-bank-everyday.json',
    'word-bank-school.json',
  ]) {
    final data = await loadJsonAsset('assets/vocab/$file') as List;
    for (final value in data) {
      final row = Map<String, String>.from(value as Map);
      final en = row['en'];
      if (en == null || en.trim().isEmpty) continue;
      final key = en.trim().toLowerCase().replaceFirst(RegExp(r'^to '), '');
      rows.putIfAbsent(key, () => Map.unmodifiable(row));
    }
  }
  return List.unmodifiable(rows.values);
}

class LearningCourse {
  const LearningCourse(this.bands, this.unranked);
  static const empty = LearningCourse({}, {});
  static LearningCourse? _loaded;

  final Map<String, List<List<String>>> bands;
  final Map<String, List<String>> unranked;

  static Future<LearningCourse> load() async => _loaded ??= await _read();

  static Future<LearningCourse> _read() async {
    final json = await loadJsonAsset(
      'assets/vocab/learning-frequency-bands.json',
    ) as Map;
    if (json['version'] != 1) throw const FormatException('Course version');
    final languages = json['languages'] as Map;
    return LearningCourse(
      {
        for (final entry in languages.entries)
          entry.key as String: [
            for (final band in (entry.value as Map)['bands'] as List)
              List<String>.from(band as List),
          ],
      },
      {
        for (final entry in languages.entries)
          entry.key as String: List<String>.from(
            (entry.value as Map)['unranked'] as List,
          ),
      },
    );
  }

  /// Advance after durable recall of four fifths of the current band.
  /// Earlier cards stay available as review and gap-filling material.
  ({int group, int mastered, int needed, bool complete})? progress(
    String lang,
    int start,
    bool Function(String) isMastered,
  ) {
    final groups = bands[lang];
    if (groups == null || groups.isEmpty) return null;
    final first = start.clamp(0, groups.length - 1);
    for (var group = first; group < groups.length; group++) {
      final ids = groups[group];
      final mastered = ids.where(isMastered).length;
      final needed = (ids.length * 4 + 4) ~/ 5;
      final last = group == groups.length - 1;
      if (mastered < needed || last) {
        return (
          group: group,
          mastered: mastered,
          needed: needed,
          complete: last && mastered >= needed,
        );
      }
    }
    return null;
  }

  /// Begin at the selected band and leave one place in five for earlier
  /// vocabulary, so placement never assumes mastery of the skipped bands.
  List<String> order(String lang, int start, Set<String> available) {
    final groups = bands[lang];
    if (groups == null) return const [];
    final index = start.clamp(0, groups.length - 1);
    final earlier = groups
        .take(index)
        .expand((group) => group)
        .where(available.contains)
        .toList();
    final target = groups
        .skip(index)
        .expand((group) => group)
        .where(available.contains)
        .toList();
    var i = 0;
    final result = <String>[
      for (final (offset, id) in target.indexed) ...[
        if ((offset + 1) % 5 == 0 && i < earlier.length) earlier[i++],
        id,
      ],
      ...earlier.skip(i),
      ...(unranked[lang] ?? const []).where(available.contains),
    ];
    return result;
  }
}
