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
  });

  final List<int> picked;
  final List<String> found;
  final Map<String, int> opened;
  final Set<String> solved;

  Map<String, Object> toJson() => {
    'picked': picked,
    'found': found,
    'opened': opened,
    'solved': solved.toList()..sort(),
  };

  static CourseDraft fromJson(Map<String, dynamic> json) => CourseDraft(
    picked: (json['picked'] as List? ?? const []).cast<int>(),
    found: (json['found'] as List? ?? const []).cast<String>(),
    opened: Map<String, int>.from(json['opened'] as Map? ?? const {}),
    solved: (json['solved'] as List? ?? const []).cast<String>().toSet(),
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
