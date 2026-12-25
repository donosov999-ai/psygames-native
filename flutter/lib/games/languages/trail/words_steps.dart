import 'dart:convert';

import '../../../shell/authored_hub_trail.dart';
import '../../../shell/l10n.dart';
import '../../../shell/level_transition.dart';
import '../../../shell/shared_state.dart';
import '../../../shell/trail_step_preview.dart';
import '../json_asset.dart';
import 'course.dart';
import 'progress.dart';
import 'words_sources.dart';

const wordGamesTrailAsset = 'assets/levels/word-games-trail.json';

String languageCourseTaskId(String key) => 'language-course/$key';
const _prefix = 'language-course/';

bool languageCourseHasAttempt(
  SharedState state,
  String profile,
  String host,
  String id, {
  required Iterable<String> languages,
}) {
  if (!id.startsWith(_prefix)) return false;
  final task = id.substring(_prefix.length);
  for (final base in languages) {
    for (final target in languages) {
      if (target == base) continue;
      final key = LanguageTrailProgress.guestKey(
        profile,
        base,
        target,
        host,
        task,
      );
      try {
        if (LanguageTrailProgress.read(state, key).attempt?.key != task) {
          continue;
        }
        // The native guest doesn't consume this old snapshot. After a confirmed
        // native win it must no longer take priority over the next unplayed step.
        return !AuthoredTrailProgress.read(
          state,
          profile,
          host,
        ).containsKey(id);
      } on FormatException {
        // A damaged optional snapshot must not block the map.
      } on TypeError {
        // The guest itself will offer recovery when opened.
      }
    }
  }
  return false;
}

/// The previous pinned entry shared per-direction progress with SRS. Copy the
/// old snapshot exactly once; the lessons and the source keys are not edited.
Future<void> importWordsTrail(
  SharedState state,
  LanguageTrailCourse course, {
  required String profile,
  required String host,
  required String base,
  required String target,
}) async {
  final marker = 'psygames_${host}_imported_v1_$profile';
  if (state.activeProfile != profile || state.get(marker) == '1') return;
  final prior = LanguageTrailProgress.read(
    state,
    LanguageTrailProgress.keyFor(profile, base, target),
  );
  final stages = course.stages.map((stage) => stage.key).toSet();
  final key = AuthoredTrailProgress.key(profile, host);
  final stars = AuthoredTrailProgress.read(state, profile, host);
  for (final saved in prior.stars.entries) {
    if (!stages.contains(saved.key) || saved.value < 1 || saved.value > 3) {
      continue;
    }
    final id = languageCourseTaskId(saved.key);
    if (saved.value > (stars[id] ?? 0)) stars[id] = saved.value;
  }
  if (stars.isNotEmpty) await state.set(key, jsonEncode(stars));
  if (state.activeProfile != profile) return;
  final active = prior.attempt;
  if (active != null && stages.contains(active.key)) {
    final guestKey = LanguageTrailProgress.guestKey(
      profile,
      base,
      target,
      host,
      active.key,
    );
    if (state.get(guestKey) == null) {
      await LanguageTrailProgress(attempt: active).save(state, guestKey);
    }
  }
  if (state.activeProfile == profile) await state.set(marker, '1');
}

String wordCourseGameRoute(
  TrailStage board, {
  String? base,
  String? target,
  String? secondTarget,
  bool bilingual = false,
}) => _wordModeRoute(
  board.mode,
  base: base,
  target: target,
  secondTarget: secondTarget,
  bilingual: bilingual,
);

String _wordModeRoute(
  TrailMode mode, {
  String? base,
  String? target,
  String? secondTarget,
  required bool bilingual,
}) => Uri(
  path: '/games/${mode.id}',
  queryParameters: {
    'sourceLang': ?base,
    'targetLang': ?target,
    if (bilingual) 'bilingual': '1',
    if (bilingual) 'lang2': ?secondTarget,
    if (mode == TrailMode.vocabulary) 'direction': 'recognize',
    if (mode == TrailMode.sorting) 'mode': 'baskets',
  },
).toString();

AuthoredTrailStep wordCourseStep(
  TrailStage board, {
  String? base,
  String? target,
  String? secondTarget,
  bool bilingual = false,
}) {
  final id = languageCourseTaskId(board.key);
  return AuthoredTrailStep(
    id,
    L.t(board.mode.title),
    (context, state, host, {skipAction}) => LevelTransition.play(
      context,
      state: state,
      host: host,
      step: LadderTransit(
        game: wordCourseGameRoute(
          board,
          base: base,
          target: target,
          secondTarget: secondTarget,
          bilingual: bilingual,
        ),
        taskId: id,
      ),
      skipAction: skipAction,
    ),
    preview: TrailStepPreview(taskId: id, route: '/games/${board.mode.id}'),
  );
}

List<AuthoredTrailStep> collectWordsPlaylists(
  LanguageTrailCourse course, {
  required String base,
  required String target,
  String? secondTarget,
  required bool bilingual,
  required List<AuthoredTrailStep> optionalGames,
}) => [
  // Keep the published IDs and source order for legacy save migration.
  for (final board in [...course.stages, ...wordsAnagramBoards])
    wordCourseStep(
      board,
      base: base,
      target: target,
      secondTarget: secondTarget,
      bilingual: bilingual,
    ),
  ...optionalGames,
  for (final entry in nativeWordsGameLevels())
    _levelStep(
      'words-native-v1/${entry.mode.id}/l${entry.level}',
      _wordModeRoute(
        entry.mode,
        base: base,
        target: target,
        secondTarget: secondTarget,
        bilingual: bilingual,
      ),
      L.t(entry.mode.title),
      entry.level,
    ),
];

Future<List<AuthoredTrailStep>> additionalWordGames({
  String target = 'en',
}) async {
  final data = await loadJsonAsset(wordGamesTrailAsset) as Map;
  if (data['version'] != 1) {
    throw const FormatException('Unknown word games trail');
  }
  return [
    for (final row in (data['steps'] as List).cast<Map>())
      _game(
        row['id'] as String,
        Uri.parse(row['route'] as String),
        row['gameLevel'] as int,
        target,
      ),
  ];
}

AuthoredTrailStep _game(String id, Uri route, int level, String target) {
  final phonemic = route.path == '/games/phonemic-fluency';
  if (!phonemic && route.path != '/games/story-recall') {
    throw FormatException('Unknown native word game: ${route.path}');
  }
  final launch = route
      .replace(
        queryParameters: {...route.queryParameters, 'targetLang': target},
      )
      .toString();
  return _levelStep(id, launch, L.t(phonemic ? 'phonemic' : 'story'), level);
}

AuthoredTrailStep _levelStep(
  String id,
  String route,
  String label,
  int level,
) => AuthoredTrailStep(
  id,
  label,
  (context, state, host, {skipAction}) => LevelTransition.play(
    context,
    state: state,
    host: host,
    step: LadderTransit(game: route, gameLevel: level, taskId: id),
    skipAction: skipAction,
  ),
  level: level,
  preview: TrailStepPreview(taskId: id, route: Uri.parse(route).path),
);
