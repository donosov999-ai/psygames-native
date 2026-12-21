import 'dart:convert';

import '../../../shell/shared_state.dart';
import '../word_lang.dart';
import 'model.dart';

class CourseDraft {
  const CourseDraft({
    this.picked = const [],
    this.found = const [],
    this.opened = const {},
    this.solved = const {},
    this.dealId,
    this.trial,
    this.solvedCount,
  });

  final List<int> picked;
  final List<String> found;
  final Map<String, int> opened;
  final Set<String> solved;

  /// Раздача и позиция внутри неё: классика курса возобновляет то же слово,
  /// а не первое. Поля опциональны: старые черновики без них читаются как
  /// черновик текущего (нулевого) вопроса.
  final String? dealId;
  final int? trial;
  final int? solvedCount;

  Map<String, Object> toJson() => {
    'picked': picked,
    'found': found,
    'opened': opened,
    'solved': solved.toList()..sort(),
    'dealId': ?dealId,
    'trial': ?trial,
    'solvedCount': ?solvedCount,
  };

  static CourseDraft fromJson(Map<String, dynamic> json) => CourseDraft(
    picked: (json['picked'] as List? ?? const []).cast<int>(),
    found: (json['found'] as List? ?? const []).cast<String>(),
    opened: Map<String, int>.from(json['opened'] as Map? ?? const {}),
    solved: (json['solved'] as List? ?? const []).cast<String>().toSet(),
    dealId: json['dealId'] as String?,
    trial: json['trial'] as int?,
    solvedCount: json['solvedCount'] as int?,
  );
}

class CourseDraftStore {
  const CourseDraftStore(this.state);

  final SharedState state;

  String keyFor(AnagramCourseConfig config, AnagramMode mode, int level) =>
      '${SharedState.prefix}${config.progressId}_draft_${mode.name}_$level';

  Future<CourseDraft?> load(
    AnagramCourseConfig config,
    AnagramMode mode,
    int level,
  ) async {
    final raw = state.get(keyFor(config, mode, level));
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return CourseDraft.fromJson(decoded);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<void> save(
    AnagramCourseConfig config,
    AnagramMode mode,
    int level,
    CourseDraft draft,
  ) => state.set(keyFor(config, mode, level), jsonEncode(draft.toJson()));

  Future<void> clear(AnagramCourseConfig config, AnagramMode mode, int level) =>
      state.remove(keyFor(config, mode, level));
}
