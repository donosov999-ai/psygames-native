import 'dart:convert';
import 'dart:math' show Random;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../shell/authored_hub_trail.dart';
import '../../shell/hub_screen.dart' show HubCard;
import '../../shell/l10n.dart';
import '../../shell/level_transition.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail/generator.dart';
import '../../shell/trail/hub_playlist.dart';
import '../../shell/trail/hub_roster.dart';
import '../../shell/trail/credit_service.dart';
import '../../shell/trail_step_preview.dart';
import '../chess_blind/screen.dart';
import '../chess_mate_bank/screen.dart' show championshipChessCards;
import '../language_championship/hub_cards.dart';
import 'existing_cards.dart';
import '../chess_trail/source.dart';
import '../chess_trail/puzzles.dart';
import '../counter/model.dart' show counterLevelParams;
import '../counter/screen.dart' show previewCounterField;
import '../counting_hub/groups.dart';
import '../counting_trail/guest.dart' as count_guest;
import '../counting_trail/plan.dart' as count_plan;
import '../counting_trail/trail_credit.dart';
import '../find_move/screen.dart';
import '../knights_queens/ladder.dart' show KqMode;
import '../knights_queens/screen.dart';
import '../languages/trail/course.dart';
import '../languages/trail/words_steps.dart';
import '../pause/trail_plan.dart';
import '../puzzles/screen.dart';
import '../scholars_mate/lesson.dart' show ScholarsLessonFrame;
import '../scholars_mate/screen.dart';
import '../schulte/screen.dart' show SchulteTrailPreview;
import '../schulte/trail_table.dart';
import '../unified_trail/trail.dart';
import '../search_trail/guest.dart' as search_guest;
import '../search_trail/plan.dart' as search_plan;
import '../solitaire_chess/screen.dart';
import '../sudoku/hub_families.dart';
import '../sorting_hub/trail_task.dart';
import '../sorting_hub/course_groups.dart';
import '../sorting_hub/trail_siblings.dart';
import '../sorting_hub/trail_credit.dart';
import '../visual_search/screen.dart' show VisualSearchSetupField;

/// Existing beta flag remains an explicit rollback switch. Native builds
/// include the hub cards unless the build explicitly opts out.
const hubTrailsPreview = bool.fromEnvironment(
  'PSYGAMES_HUB_TRAILS_PREVIEW',
  defaultValue: true,
);

enum HubTrailKind {
  counting('/games/counting-trail', 'counting_hub_trail', 'authoredCountingTrail'),
  search('/games/search-trail', 'search_hub_trail', 'authoredSearchTrail'),
  chess('/games/chess-trail', 'chess_hub_trail', 'authoredChessTrail'),
  sorting('/games/sorting-trail', 'sorting_hub_trail', 'authoredSortingTrail'),
  mnemonics('/games/mnemonics-trail', 'mnemonics_trail', 'trailMnemonics'),
  hearing('/games/hearing-trail', 'hearing_trail', 'trailHearing'),
  relaxation('/games/relaxation-trail', 'relaxation_trail', 'trailRelax'),
  languages('/games/languages-trail', 'languages_hub_trail', 'trailLanguages'),
  puzzles('/games/puzzle-trail', 'puzzle_trail', 'trailPuzzles'),
  unified('/games/unified-trail', 'unified_trail', 'unifiedTrail');

  const HubTrailKind(this.route, this.host, this.titleKey);
  final String route, host, titleKey;

  HubCard? get previewCard => hubTrailsPreview ? HubCard(
    route: route, icon: 'apps', nameKey: titleKey, descKey: 'levelMap',
    type: null, levelKey: host,
  ) : null;

  Widget screen(SharedState state) => build(state);

  AuthoredHubTrail build(SharedState state, {AuthoredTrailWorkout? workout}) => AuthoredHubTrail(
    workout: workout,
    state: state, host: host, title: switch (this) {
      counting => L.t('authoredCountingTrail'),
      search => L.t('authoredSearchTrail'),
      chess => L.t('authoredChessTrail'),
      sorting => L.t('authoredSortingTrail'),
      mnemonics => L.t('trailMnemonics'),
      hearing => L.t('trailHearing'),
      relaxation => L.t('trailRelax'),
      languages => L.t('trailLanguages'),
      puzzles => L.t('trailPuzzles'),
      unified => L.t('unifiedTrail'),
    }, load: switch (this) {
      unified => () => loadUnifiedTrail(state),
      puzzles => () => _puzzles(state),
      _ => load,
    },
    composition: switch (this) {
      counting => AuthoredTrailComposition(
        hubRoute: '/games/counting-hub',
        trailRoute: route,
        modeGroups: countingTrailModeGroups,
      ),
      chess => AuthoredTrailComposition(
        hubRoute: '/games/chess-hub',
        trailRoute: route,
        additionalCards: championshipChessCards,
      ),
      sorting => AuthoredTrailComposition(
        hubRoute: '/games/sorting-hub',
        trailRoute: route,
        modeGroups: [
          ...sortingCourseGroups,
          ...sortingPilotGroups,
          sortingWorkshopGroup,
        ],
        sourceRoute: (step) {
          final guest = step.preview!.route;
          return guest.startsWith('/games/block-puzzles?mode=')
              ? '/games/block-puzzles' : guest;
        },
      ),
      mnemonics => AuthoredTrailComposition(
        hubRoute: '/games/mnemonics-hub',
        trailRoute: route,
      ),
      hearing => AuthoredTrailComposition(
        hubRoute: '/games/hearing-hub',
        trailRoute: route,
        additionalCards: championshipHearingCards,
        sourceRoute: (step) => Uri.parse(step.preview!.route).path,
      ),
      languages => AuthoredTrailComposition(
        hubRoute: '/games/languages-hub',
        trailRoute: route,
        additionalCards: championshipLanguageCards,
        sourceRoute: (step) => Uri.parse(step.preview!.route).path,
      ),
      relaxation => AuthoredTrailComposition(
        hubRoute: '/games/relaxation-hub',
        trailRoute: route,
        sourceRoute: (step) => Uri.parse(step.preview!.route).path,
      ),
      puzzles => _puzzleComposition,
      unified => AuthoredTrailComposition(
        hubRoute: '/games/unified-hub',
        trailRoute: route,
        rosterFromPlayable: true,
      ),
      search => AuthoredTrailComposition(
        hubRoute: '/games/search-hub',
        trailRoute: route,
        // «Трекер» стоит в «Объёме памяти», но его ступени в этой тропе остаются (Денис 02.01.2027).
        additionalCards: const [objectTrackerCard],
        preferredFirst: SchulteTrailTable.route,
        displayGroups: {
          for (final address in [
            '/games/monster-traits',
            '/games/monster-traits?mode=missing',
          ])
            address: (id: '/games/monster-traits', label: L.t('searchGroupMonsters')),
        },
      ),
    },
    hasResume: this == languages ? (id) => languageCourseHasAttempt(
      state, state.activeProfile, host, id, languages: L.locales,
    ) : null,
    loadCredit: switch (this) {
      sorting => sortingCreditService,
      counting => countingCreditService,
      _ => null,
    },
    adaptive: true,
  );

  Future<List<AuthoredTrailStep>> load() async => switch (this) {
    counting => [
      for (final step in count_plan.readTrail(await _text(count_plan.trailAsset)))
        AuthoredTrailStep(step.taskId, _label(step.route),
            level: step.gameLevel,
            (context, state, host, {skipAction}) => count_guest.playStep(context, state, host, step, skipAction: skipAction),
            preview: TrailStepPreview(
              taskId: step.taskId,
              route: step.route,
              example: step.route == '/games/counter'
                  ? previewCounterField(counterLevelParams(step.gameLevel), step.gameLevel)
                  : null,
            )),
    ],
    search => [
      for (final step in search_plan.readTrail(await _text(search_plan.trailAsset)))
        AuthoredTrailStep(step.taskId, _label(step.route),
            level: step.gameLevel,
            (context, state, host, {skipAction}) => search_guest.playStep(context, state, host, step, skipAction: skipAction),
            preview: TrailStepPreview(
              taskId: step.taskId,
              route: step.route,
              example: step.route == '/games/visual-search'
                  ? FittedBox(
                      fit: BoxFit.scaleDown,
                      child: VisualSearchSetupField(level: step.gameLevel),
                    )
                  : step.route == SchulteTrailTable.route
                  ? SchulteTrailPreview(table: SchulteTrailTable.byId[step.taskId]!)
                  : null,
            )),
    ],
    sorting => _sorting(),
    chess => await _chess(),
    mnemonics => _mnemonics(),
    hearing => _standard('lib/games/hearing_trail/catalog.json'),
    relaxation => [
      for (final step in relaxationTrailPlan())
        _practiceStep(step.id, step.route, step.level, L.t(step.titleKey)),
    ],
    languages => _languages(),
    // Экран подменяет загрузчик на loadUnifiedTrail(state), потому что общей
    // тропе нужен живой уровень каждой игры из единого прогресса.
    // «Тропу пазлов» собирает плейлист хаба: ему нужен профиль игрока.
    unified || puzzles => const <AuthoredTrailStep>[],
  };
}

final _puzzleComposition = AuthoredTrailComposition(
  hubRoute: '/games/sudoku-hub',
  trailRoute: HubTrailKind.puzzles.route,
  additionalCards: [classicalSudokuCard, ...sudokuHubExtraCards],
  modeGroups: sudokuHubSources,
  only: puzzleTrailRoutes,
  preferredFirst: puzzleTrailRoutes.first,
);

/// Все головоломки раздела и все их уровни. Своего списка заданий нет: игры берёт состав
/// карточек, уровни — плейлист хаба.
Future<List<AuthoredTrailStep>> _puzzles(SharedState state) async {
  final roster = await HubTrailRoster.forHub(
    state: state,
    hubRoute: _puzzleComposition.hubRoute,
    trailRoute: _puzzleComposition.trailRoute,
    additional: _puzzleComposition.additionalCards,
    modeGroups: _puzzleComposition.modeGroups,
    only: _puzzleComposition.only,
  );
  return [
    for (final step in await HubPlaylist.stepsFor(roster, const []))
      AuthoredTrailStep.fromPlaylist(step),
  ];
}

Future<List<AuthoredTrailStep>> _sorting() async {
  final published = [
      for (final task in SortingTrailTask.decode(await _text('assets/levels/sorting-trail-candidate.json')))
        AuthoredTrailStep(task.taskId, _label(task.route),
            (context, state, host, {skipAction}) async {
              TrailGuestCredit? credit;
              try {
                credit = (await sortingCreditService(state))
                    .guest(sortingCreditHub, task.taskId);
              } catch (error) {
                debugPrint('Sorting credit not ready: ${error.runtimeType}');
              }
              if (!context.mounted) return TransitOutcome.left;
              return LevelTransition.play(
                context, state: state, host: host, step: task.transit,
                buildGuest: task.buildGuest, credit: credit,
                skipAction: skipAction,
              );
            }, level: task.transit.gameLevel,
            preview: TrailStepPreview(taskId: task.taskId, route: task.route)),
  ];
  // Шаги, дописанные в первый список позже, идут в конец ВСЕЙ тропы. Стой они сразу за
  // прежними 325 — человека, прошедшего дальше, вернуло бы назад: тропа продолжается с
  // первого непройденного шага.
  final blockSteps = [
    for (var level = 1; level <= 10; level++)
      _blockTrailStep('block-puzzles-v1-$level', '/games/block-puzzles?mode=challenge', level),
  ];
  final first = published.take(sortingTrailFirstEdition).toList();
  final siblings = await sortingTrailSiblings();
  final previous = TrailGenerator<AuthoredTrailStep>(
    idOf: (step) => step.id,
    identityOf: (step) => [step.id, step.preview!.route],
    blockSize: 1,
    allocation: TrailAllocation.roundRobin,
  ).generate(
    [first, siblings, [...published.skip(sortingTrailFirstEdition), ...blockSteps]],
    published: first,
    opening: [for (final step in first) step.id, for (final step in siblings) step.id],
  );
  return [
    ...previous,
    for (var level = 11; level <= 20; level++)
      _blockTrailStep('block-puzzles-v2-$level', '/games/block-puzzles?mode=challenge', level),
    for (var level = 1; level <= 10; level++)
      _blockTrailStep('block-puzzles-rotate-$level', '/games/block-puzzles?mode=rotate', level),
  ];
}

AuthoredTrailStep _blockTrailStep(String id, String route, int level) =>
    AuthoredTrailStep(
      id, L.t('blockPuzzles'),
      (context, state, host, {skipAction}) => LevelTransition.play(
        context, state: state, host: host,
        step: LadderTransit(game: route, gameLevel: level, taskId: id),
        skipAction: skipAction,
      ),
      level: level,
      preview: TrailStepPreview(taskId: id, route: route),
    );

Future<String> _text(String asset) async {
  final bytes = await rootBundle.load(asset);
  return utf8.decode(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes));
}

String _label(String route) => switch (route) {
  '/games/counter' => L.t('counter'),
  '/games/pattern' => L.t('pattern'),
  '/games/math-slider' => L.t('mathSlider'),
  '/games/math-sprint' => L.t('mathSprint'),
  '/games/number-bonds' => L.t('suiteModeComposition'),
  '/games/counter?mode=mixed' => L.t('suiteModeMixed'),
  '/games/puzzles?mode=Mines' => L.t('puzzlesMines'),
  '/games/puzzles?mode=Guess' => L.t('puzzlesGuess'),
  '/games/puzzles?mode=Signpost' => L.t('puzzlesSignpost'),
  '/games/puzzles?mode=Pegs' => L.t('puzzlesPegs'),
  '/games/puzzles?mode=Inertia' => L.t('puzzlesInertia'),
  '/games/visual-search' => L.t('visualSearch'),
  '/games/find-differences' => L.t('findDiff'),
  '/games/set-game' => L.t('setGame'),
  SchulteTrailTable.route => L.t('schulteTable'),
  '/games/submarines' => L.t('submarines'),
  '/games/monster-traits' => L.t('monsterTraits'),
  '/games/monster-traits?mode=missing' => L.t('monsterMissing'),
  '/games/hidden-character' => L.t('hiddenCharacter'),
  '/games/kids-find' => L.t('kidsFind'),
  '/games/sdmt' => L.t('sdmt'),
  '/games/puzzles?mode=Map' => L.t('puzzlesMap'),
  '/games/puzzles?mode=Dominosa' => L.t('puzzlesDominosa'),
  '/games/mahjong' => L.t('mahjong'),
  '/games/proofreading' => L.t('proofreading'),
  '/games/object-tracker' => L.t('objectTracker'),
  '/games/goods-sort' => L.t('goodsSort'),
  '/games/water-sort' => L.t('waterSort'),
  '/games/ball-sort' => L.t('ballSort'),
  '/games/cake-sort' => L.t('cakeSort'),
  '/games/tower-london' => L.t('towerLondon'),
  '/games/scholars-mate' => L.t('scholarsMate'),
  '/games/find-move' => L.t('findMove'),
  '/games/knights-queens' => L.t('knightsQueens'),
  '/games/solitaire-chess' => L.t('solitaireChess'),
  '/games/chess-blind' => L.t('chessBlind'),
  '/games/faces-names' => L.t('facesNames'),
  '/games/memory-palace' => L.t('memoryPalace'),
  '/games/phoneme-pairs' => L.t('phonemePairs'),
  '/games/rhythm-pitch' => L.t('rhythmPitch'),
  '/games/chinese-tones' => L.t('chineseTones'),
  '/games/pseudoword-echo' => L.t('pseudowordEcho'),
  '/games/dictation' => L.t('dictation'),
  _ => throw FormatException('Unknown trail destination: $route'),
};

AuthoredTrailStep _practiceStep(String id, String route, int level, String label) {
  final transit = LadderTransit(game: route, gameLevel: level, taskId: id, announce: false);
  return AuthoredTrailStep(id, label, (context, state, host, {skipAction}) => LevelTransition.play(
    context, state: state, host: host, step: transit,
    skipAction: skipAction,
  ), level: level, preview: TrailStepPreview(taskId: id, route: route));
}

Future<List<AuthoredTrailStep>> _standard(String asset) async {
  final map = jsonDecode(await _text(asset)) as Map<String, Object?>;
  if (map['version'] != 1) {
    throw const FormatException('Unknown authored trail version');
  }
  return [
    for (final row in (map['steps'] as List).cast<Map<String, Object?>>())
      _standardStep(row),
  ];
}

Future<List<AuthoredTrailStep>> _mnemonics() async {
  final published = await _standard('lib/games/mnemonics_trail/catalog.json');
  AuthoredTrailStep guest(String route, String label, int level, int seed, {int? trials}) {
    final id = 'mnemonics-native/v1/${Uri.parse(route).pathSegments.last}/$level-$seed';
    return AuthoredTrailStep(
      id, label,
      (context, state, host, {skipAction}) => LevelTransition.play(
        context, state: state, host: host,
        step: LadderTransit(
          game: '$route?mnemonicsSeed=$seed${trials == null ? '' : '&mnemonicsTrials=$trials'}',
          gameLevel: level, taskId: id,
        ),
        skipAction: skipAction,
      ),
      level: level,
      preview: TrailStepPreview(taskId: id, route: route),
    );
  }
  return TrailGenerator<AuthoredTrailStep>(
    idOf: (step) => step.id,
    identityOf: (step) => [step.id, step.preview!.route],
    blockSize: 1,
    allocation: TrailAllocation.roundRobin,
  ).generate([
    published,
    [
      for (var level = 1; level <= 4; level++)
        guest('/games/rmet', L.t('rmet'), level, 54000 + level, trials: level <= 2 ? 9 : 18),
    ],
    [
      for (var level = 1; level <= 15; level++)
        guest('/games/word-pairs', L.t('wordPairs'), level, 54100 + level),
    ],
  ], published: published);
}

Future<List<AuthoredTrailStep>> _languages() async {
  final words = (await LanguageTrailCourse.load()).stages;
  final hearing = await _standard('lib/games/hearing_trail/catalog.json');
  final wordBoards = words.map(wordCourseStep).toList();
  final generator = TrailGenerator<AuthoredTrailStep>(
    idOf: (step) => step.id,
    identityOf: (step) => step.id,
    blockSize: 1,
    allocation: TrailAllocation.roundRobin,
  );
  final prior = generator.generate([wordBoards, hearing]);
  return generator.generate([
    wordBoards, hearing, await additionalWordGames(),
  ], published: prior);
}

AuthoredTrailStep _standardStep(Map<String, Object?> row) {
  final id = row['id'] as String;
  final route = row['route'] as String;
  final level = row['gameLevel'] as int;
  if (id.isEmpty || level < 1) {
    throw const FormatException('Invalid authored trail step');
  }
  final transit = LadderTransit(game: route, gameLevel: level, taskId: id);
  return AuthoredTrailStep(
    id,
    _label(Uri.parse(route).path),
    (context, state, host, {skipAction}) => LevelTransition.play(
      context,
      state: state,
      host: host,
      step: transit,
      skipAction: skipAction,
    ),
    level: level,
    preview: TrailStepPreview(taskId: id, route: route),
  );
}

Future<List<AuthoredTrailStep>> _chess() async {
  const asset = 'lib/games/chess_trail/chess-trail.candidate.json';
  final map = jsonDecode(await _text(asset)) as Map<String, Object?>;
  if (map['version'] != 1) throw const FormatException('Unknown chess trail version');
  final published = (map['steps'] as List).cast<Map<String, Object?>>().map((row) {
    final id = row['taskId'] as String;
    final route = row['route'] as String;
    final params = row['params'] as Map<String, Object?>;
    final mode = params['mode'] as String;
    final track = ChessTrailTrack.values.firstWhere((t) => t.route == route && t.mode == mode);
    final level = params['level'] as int;
    final seed = params['seed'] as int;
    final intro = params['intro'] == true;
    final guest = switch (track) {
      ChessTrailTrack.mate => (SharedState s) => ScholarsMateScreen(state: s, seed: seed),
      ChessTrailTrack.find => (SharedState s) => FindMoveScreen(state: s, seed: seed),
      ChessTrailTrack.queens => (SharedState s) => KnightsQueensScreen(state: s, seed: seed),
      ChessTrailTrack.tour => (SharedState s) => KnightsQueensScreen(state: s, seed: seed, initialMode: KqMode.tour),
      ChessTrailTrack.solitaire => (SharedState s) => SolitaireChessScreen(state: s, seed: seed),
      ChessTrailTrack.memory => (SharedState s) => ChessBlindScreen(state: s, random: Random(seed)),
    };
    final first = track == ChessTrailTrack.mate ? (row['round'] as List).firstOrNull : null;
    final fen = first is List && first.length > 1 ? first[1] as String? : null;
    return AuthoredTrailStep(
      id, _label(route),
      (context, state, host, {skipAction}) => LevelTransition.play(
        context, state: state, host: host,
        step: LadderTransit(game: intro ? '$route?chessAuthoredStarter=1' : route,
            gameLevel: level, taskId: id),
        buildGuest: guest,
        skipAction: skipAction,
      ),
      level: level,
      preview: TrailStepPreview(
        taskId: id,
        route: route,
        example: fen == null ? null : CompactGameExample(
          child: Center(
            child: ScholarsLessonBoard(
              frame: ScholarsLessonFrame(
                fen: fen,
                whiteBottom: fen.split(' ')[1] == 'w',
              ),
              side: 136,
            ),
          ),
        ),
      ),
    );
  }).toList(growable: false);
  final puzzles = [
    for (final task in readChessPuzzleTrail(await _text(chessPuzzleTrailAsset)))
          AuthoredTrailStep(
            task.id,
            _label(chessPuzzleRoute(task.mode)),
            (context, state, host, {skipAction}) => LevelTransition.play(
              context, state: state, host: host,
              step: LadderTransit(
                game: chessPuzzleRoute(task.mode), taskId: task.id, gameLevel: task.level,
              ),
              buildGuest: (state) =>
                  PuzzlesScreen(state: state, mode: task.mode, fixedTask: task),
              skipAction: skipAction,
            ),
            level: task.level,
            preview: TrailStepPreview(taskId: task.id, route: chessPuzzleRoute(task.mode)),
          ),
  ];
  return TrailGenerator<AuthoredTrailStep>(
    idOf: (task) => task.id,
    identityOf: (task) => [task.id, task.preview!.route],
    blockSize: 1,
    allocation: TrailAllocation.roundRobin,
  ).generate([published, puzzles], published: published);
}
