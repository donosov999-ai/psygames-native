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

  /// `/games/water-sort-runner` → `runner_water_sort`: ключ звёзд в общей памяти.
  String get gameId => gameIdOf(route);

  static String gameIdOf(String route) =>
      'runner_${route.split('/').last.replaceFirst(RegExp(r'-runner$'), '').replaceAll('-', '_')}';

  Widget screen(SharedState state) => RunnerResultScope(
    onPassed: (stars) => saveRunnerStars(state, gameId, stars),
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
      (s) => RunnerPilotScreen.vocabulary(state: s)),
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

String runnerListRoute(RunnerHub hub) => '/games/${hub.id}-3d';

List<RunnerEntry> runnersOf(RunnerHub hub) =>
    [for (final entry in runnerCatalogue) if (entry.hub == hub) entry];

/// Маршруты забегов и списков — для карты нативных экранов оболочки.
Map<String, Widget Function(SharedState)> get runnerRoutes => {
  if (runnerPilotEnabled) ...{
    for (final entry in runnerCatalogue) entry.route: entry.screen,
    for (final hub in RunnerHub.values)
      if (runnersOf(hub).isNotEmpty) runnerListRoute(hub): (s) => RunnerListScreen(state: s, hub: hub),
  },
};

/// Одна карточка на весь хаб: двадцать забегов подряд похоронили бы сами игры.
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
          coverAsset: 'assets/runner_pilot/cover.webp',
        ),
];

/// Список 3D-забегов одного хаба: название, правило и заработанные звёзды.
class RunnerListScreen extends StatelessWidget {
  const RunnerListScreen({super.key, required this.state, required this.hub});
  final SharedState state;
  final RunnerHub hub;

  int _stars(RunnerEntry entry) {
    final key = '${SharedState.prefix}${entry.gameId}_stars_${SharedState.progressProfile(state.activeProfile)}';
    return decodeLevelStars(state.get(key))[1] ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final entries = runnersOf(hub);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(L.t('runnersHubTitle')), centerTitle: true),
      body: SafeArea(
        child: ValueListenableBuilder(
          valueListenable: state.writes,
          builder: (context, _, _) => ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: entries.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final entry = entries[i];
              final stars = _stars(entry);
              return Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  key: ValueKey('runner-${entry.route}'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  title: Text(L.t(entry.titleKey), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(L.t(entry.descKey), maxLines: 3, overflow: TextOverflow.ellipsis),
                  ),
                  trailing: Semantics(
                    label: '$stars/3',
                    child: ExcludeSemantics(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var n = 1; n <= 3; n++)
                            Icon(
                              n <= stars ? Icons.star_rounded : Icons.star_outline_rounded,
                              size: 20,
                              color: n <= stars ? const Color(0xFFF5A623) : colors.outline,
                            ),
                        ],
                      ),
                    ),
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => entry.screen(state)),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
