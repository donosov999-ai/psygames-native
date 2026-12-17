import 'dart:convert';

import '../../../shell/shared_state.dart';
import 'course.dart';

class TrailAttempt {
  const TrailAttempt({
    required this.key,
    required this.prompts,
    this.index = 0,
    this.misses = 0,
    this.tiles = const [],
    this.wrong = false,
  });

  factory TrailAttempt.fromJson(Map<String, dynamic> json) => TrailAttempt(
    key: json['key'] as String,
    prompts: [
      for (final prompt in json['prompts'] as List)
        TrailPrompt.fromJson(prompt as Map<String, dynamic>),
    ],
    index: json['index'] as int,
    misses: json['misses'] as int,
    tiles: (json['tiles'] as List).cast<int>(),
    wrong: json['wrong'] as bool,
  );

  final String key;
  final List<TrailPrompt> prompts;
  final int index;
  final int misses;
  final List<int> tiles;
  final bool wrong;
  TrailPrompt get current => prompts[index];

  TrailAttempt select(List<int> next) => TrailAttempt(
    key: key,
    prompts: prompts,
    index: index,
    misses: misses,
    tiles: next,
  );

  TrailAttempt answer(bool correct) => TrailAttempt(
    key: key,
    prompts: prompts,
    index: correct ? index + 1 : index,
    misses: correct ? misses : misses + 1,
    tiles: correct ? const [] : tiles,
    wrong: !correct,
  );

  Map<String, Object> toJson() => {
    'key': key,
    'prompts': prompts.map((prompt) => prompt.toJson()).toList(),
    'index': index,
    'misses': misses,
    'tiles': tiles,
    'wrong': wrong,
  };
}

class LanguageTrailProgress {
  const LanguageTrailProgress({this.attempt, this.stars = const {}});

  factory LanguageTrailProgress.read(SharedState state, String key) {
    final raw = state.get(key);
    if (raw == null) return const LanguageTrailProgress();
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final active = data['attempt'] as Map<String, dynamic>?;
    return LanguageTrailProgress(
      stars: (data['stars'] as Map).cast<String, int>(),
      attempt: active == null ? null : TrailAttempt.fromJson(active),
    );
  }

  static String keyFor(String profile, String base, String target) =>
      '${SharedState.gamePreferenceKey('language_trail_v1')}_${base}_$target';

  static String guestKey(String profile, String base, String target, String host, String task) =>
      '${keyFor(profile, base, target)}_guest_${host}_${Uri.encodeComponent(task)}';

  final TrailAttempt? attempt;
  final Map<String, int> stars;

  TrailStage? nextIn(LanguageTrailCourse course) {
    final current = attempt;
    if (current != null) {
      return course.stages.firstWhere((stage) => stage.key == current.key);
    }
    return course.stages
        .where((stage) => !stars.containsKey(stage.key))
        .firstOrNull;
  }

  LanguageTrailProgress withAttempt(TrailAttempt next) {
    if (next.index < next.prompts.length) {
      return LanguageTrailProgress(attempt: next, stars: stars);
    }
    final result = next.misses == 0 ? 3 : (next.misses <= 2 ? 2 : 1);
    return LanguageTrailProgress(stars: {...stars, next.key: result});
  }

  Future<void> save(SharedState state, String key) => state.set(
    key,
    jsonEncode({'attempt': attempt?.toJson(), 'stars': stars}),
  );
}
