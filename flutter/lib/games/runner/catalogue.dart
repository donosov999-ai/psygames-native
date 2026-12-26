import 'package:flutter/material.dart';

import '../../shell/hub_screen.dart' show HubCard;
import '../../shell/l10n.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import 'cognitive_runner_kind.dart';
import 'followup_runner_kind.dart';
import 'lab_runner_kind.dart';
import 'native_board_runner.dart';
import 'pilot_screen.dart';
import 'runner_hubs.dart';
import 'runner_result.dart';
import 'tube_runner_mode.dart';

/// Один 3D-забег: адрес, хаб, подписи и экран. Отсюда берут всё — маршруты приложения,
/// списки в хабах и проба полноты; второго списка раннеров нет.
class RunnerEntry {
  const RunnerEntry(this.route, this.hub, this.titleKey, this._screen, [this._descKey]);

  final String route;
  final RunnerHub hub;
  final String titleKey;
  final String? _descKey;
  final Widget Function(SharedState state) _screen;

  String get descKey => _descKey ?? '${titleKey}Desc';

  /// В списке «3D-забеги» хвост «· 3D-забег» у каждой строки лишний.
  String get shortTitle => L.t(titleKey).split(' · ').first;

  /// `/games/water-sort-runner` → `runner_water_sort`: ключ звёзд в общей памяти.
  String get gameId => gameIdOf(route);

  static String gameIdOf(String route) =>
      'runner_${route.split('/').last.replaceFirst(RegExp(r'-runner$'), '').replaceAll('-', '_')}';

  Widget screen(SharedState state, {VoidCallback? onNext, VoidCallback? onLevels}) => RunnerResultScope(
    onPassed: (stars) => saveRunnerStars(state, gameId, stars),
    onNext: onNext,
    onLevels: onLevels,
    child: _screen(state),
  );
}

/// Звёзды первого уровня: худший повтор не отнимает лучший результат.
Future<void> saveRunnerStars(SharedState state, String gameId, int stars) async {
  final store = SharedLevelStore(state);
  final saved = await store.readStars(gameId);
  if ((saved[1] ?? 0) >= stars) return;
  await store.writeStars(gameId, {...saved, 1: stars});
}

final List<RunnerEntry> runnerCatalogue = List.unmodifiable([
  RunnerEntry(vocabularyRunnerRoute, RunnerHub.words, 'runnerPilotWords',
      (s) => VocabularyRunnerEntry(state: s)),
  RunnerEntry(lexicalRunnerRoute, RunnerHub.words, 'runnerLexical', (s) => LexicalRunnerEntry(state: s)),
  RunnerEntry(semanticRunnerRoute, RunnerHub.words, 'runnerSemantic', (s) => SemanticRunnerEntry(state: s)),
  RunnerEntry(phonemeRunnerRoute, RunnerHub.hearing, 'runnerPhoneme', (s) => PhonemeRunnerEntry(state: s)),
  RunnerEntry(sudokuRunnerRoute, RunnerHub.sudoku, 'runnerPilotSudoku', (s) => SudokuRunnerEntry(state: s)),
  RunnerEntry(rotationFlightRoute, RunnerHub.spatial, 'runnerRotationFlight',
      (s) => RunnerPilotScreen.rotationFlight(state: s)),
  RunnerEntry(spaceRunnerRoute, RunnerHub.spatial, 'runnerPilotFlight', (s) => RunnerPilotScreen.orbit(state: s)),
  RunnerEntry(sokobanRunnerRoute, RunnerHub.spatial, 'runnerSokoban', (s) => SokobanRunnerEntry(state: s)),
  RunnerEntry(goodsRunnerRoute, RunnerHub.sorting, 'runnerPilotGoods', (s) => GoodsRunnerEntry(state: s)),
  for (final (mode, title) in const [
    (TubeRunnerMode.water, 'runnerPilotWater'),
    (TubeRunnerMode.balls, 'runnerPilotBalls'),
    (TubeRunnerMode.nuts, 'runnerPilotNuts'),
  ])
    RunnerEntry(mode.route, RunnerHub.sorting, title, (s) => WaterRunnerEntry(state: s, mode: mode)),
  RunnerEntry(hanoiRunnerRoute, RunnerHub.sorting, 'runnerPilotHanoi', (s) => RunnerPilotScreen.hanoi(sharedState: s)),
  RunnerEntry(visualRunnerRoute, RunnerHub.search, 'runnerVisualSearch', (s) => RunnerPilotScreen.visual(sharedState: s)),
  RunnerEntry(schulteRunnerRoute, RunnerHub.search, 'runnerSchulte', (s) => RunnerPilotScreen.schulte(sharedState: s)),
  RunnerEntry(sprintRunnerRoute, RunnerHub.counting, 'runnerPilotSprint', (s) => RunnerPilotScreen.sprint(state: s)),
  RunnerEntry(patternRunnerRoute, RunnerHub.counting, 'runnerPattern', (s) => RunnerPilotScreen.pattern(sharedState: s)),
  RunnerEntry(scaleRunnerRoute, RunnerHub.counting, 'runnerScale', (s) => RunnerPilotScreen.scale(sharedState: s)),
  RunnerEntry(digitSpanRunnerRoute, RunnerHub.memorySpan, 'runnerDigitSpan',
      (s) => RunnerPilotScreen.digitSpan(sharedState: s)),
  RunnerEntry(wordPairsRunnerRoute, RunnerHub.mnemonics, 'runnerWordPairs', (s) => WordPairsRunnerEntry(state: s)),
  RunnerEntry(flankerRunnerRoute, RunnerHub.attention, 'runnerFlanker', (s) => RunnerPilotScreen.flanker(sharedState: s)),
  RunnerEntry(stroopRunnerRoute, RunnerHub.attention, 'runnerStroop', (s) => RunnerPilotScreen.stroop(sharedState: s)),
  RunnerEntry(scholarsRunnerRoute, RunnerHub.chess, 'runnerScholars', (s) => ScholarsRunnerEntry(state: s)),
  RunnerEntry(breathRunnerRoute, RunnerHub.relaxation, 'runnerBreath', (s) => BreathRunnerEntry(state: s)),
  for (final kind in NativeBoardKind.values)
    RunnerEntry(kind.route, kind.hub, kind.titleKey, (s) => NativeBoardRunnerEntry(kind: kind, state: s),
        kind.descriptionKey),
  for (final kind in CognitiveRunnerKind.values)
    RunnerEntry(kind.route, kind.hub, kind.titleKey, (s) => CognitiveRunnerEntry(kind: kind, state: s),
        kind.descriptionKey),
  for (final kind in <RunnerScenario>[...FollowupRunnerKind.values, ...LabRunnerKind.values])
    RunnerEntry(kind.route, kind.hub, kind.titleKey, (s) => FollowupRunnerEntry(kind: kind, state: s),
        kind.descriptionKey),
]);

/// Ключи, которые едут в карточку хаба полем, а не вызовом `L.t`: сборщик словарей берёт их отсюда.
const runnerHubKeys = ['runnersHubTitle', 'runnersHubDesc'];

int runnerStarsOf(SharedState state, RunnerEntry entry) {
  final key = '${SharedState.prefix}${entry.gameId}_stars_${SharedState.progressProfile(state.activeProfile)}';
  return decodeLevelStars(state.get(key))[1] ?? 0;
}

/// Уровень игры хаба — первый ещё не пройденный забег. Всё пройдено — последний.
int runnerLevelOf(SharedState state, RunnerHub hub) {
  final entries = runnersOf(hub);
  final next = entries.indexWhere((e) => runnerStarsOf(state, e) == 0);
  return next < 0 ? entries.length : next + 1;
}

/// Уровень для карточки хаба; не наша карточка — null.
int? runnerCardLevel(SharedState state, String route) {
  for (final hub in RunnerHub.values) {
    if (runnerListRoute(hub) == route) return runnerLevelOf(state, hub);
  }
  return null;
}

String runnerListRoute(RunnerHub hub) => '/games/${hub.id}-3d';

List<RunnerEntry> runnersOf(RunnerHub hub) =>
    [for (final entry in runnerCatalogue) if (entry.hub == hub) entry];

/// Маршруты забегов и игр хабов — для карты нативных экранов оболочки.
Map<String, Widget Function(SharedState)> get runnerRoutes => {
  if (runnerPilotEnabled) ...{
    for (final entry in runnerCatalogue) entry.route: entry.screen,
    for (final hub in RunnerHub.values)
      if (runnersOf(hub).isNotEmpty) runnerListRoute(hub): (s) => RunnerJourneyScreen(state: s, hub: hub),
  },
};

/// Обложка входа в забеги — своя у каждого хаба. Обложки самих хабов лежат отдельно
/// (`assets/aurora_hubs/`) и не меняются.
String runnerTile(RunnerHub hub) => 'assets/runner_pilot/tiles/${hub.id}.webp';

/// Одна игра на хаб: забеги раздела — её уровни (решение Дениса 26.12.2026: без списков).
List<HubCard> runnerCardsOf(String hubRoute) => [
  if (runnerPilotEnabled)
    for (final hub in RunnerHub.values)
      if ('/games/${hub.id}' == hubRoute && runnersOf(hub).isNotEmpty)
        HubCard(
          route: runnerListRoute(hub),
          icon: 'rocket',
          nameKey: 'runnersHubTitle',
          descKey: 'runnersHubDesc',
          type: null,
          coverAsset: runnerTile(hub),
        ),
];

/// Игра «3D-забеги» одного хаба: открывается сразу на текущем забеге, дальше — по уровням.
class RunnerJourneyScreen extends StatefulWidget {
  const RunnerJourneyScreen({super.key, required this.state, required this.hub});
  final SharedState state;
  final RunnerHub hub;

  @override
  State<RunnerJourneyScreen> createState() => _RunnerJourneyScreenState();
}

class _RunnerJourneyScreenState extends State<RunnerJourneyScreen> {
  late final _entries = runnersOf(widget.hub);
  late int _index = runnerLevelOf(widget.state, widget.hub) - 1;

  Future<void> _chooseLevel() async {
    final chosen = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              for (final (i, entry) in _entries.indexed)
                Tooltip(
                  message: entry.shortTitle,
                  child: InkWell(
                    key: ValueKey('runner-level-${i + 1}'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.pop(context, i),
                    child: Ink(
                      width: 72,
                      height: 64,
                      decoration: BoxDecoration(
                        color: i == _index
                            ? Theme.of(context).colorScheme.primaryContainer
                            : Theme.of(context).colorScheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('${i + 1}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                          RunnerStars(runnerStarsOf(widget.state, entry), size: 16),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (chosen != null && mounted) setState(() => _index = chosen);
  }

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: ValueKey(_entries[_index].route),
    child: _entries[_index].screen(
      widget.state,
      onNext: _index + 1 < _entries.length ? () => setState(() => _index++) : null,
      onLevels: _chooseLevel,
    ),
  );
}
