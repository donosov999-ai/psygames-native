import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'games/runner/cognitive_runner_kind.dart';
import 'games/runner/followup_runner_kind.dart';
import 'games/runner/lab_runner_kind.dart';
import 'games/runner/native_board_runner.dart';
import 'games/runner/pilot_screen.dart';
import 'games/runner/tube_runner_mode.dart';
import 'shell/app_theme.dart';
import 'shell/l10n.dart';
import 'shell/shared_state.dart';

/// Standalone native QA entrypoint. Does not start the hybrid shell or WebView.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await L.load(
    const String.fromEnvironment('RUNNER_PREVIEW_LOCALE', defaultValue: 'ru'),
  );
  runApp(
    RunnerPilotPreview(
      state: SharedState(await SharedPreferences.getInstance()),
    ),
  );
}

class RunnerPilotPreview extends StatelessWidget {
  const RunnerPilotPreview({super.key, this.state});
  final SharedState? state;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: classicShellTheme(Brightness.light),
    home: _Picker(state: state),
  );
}

class _Picker extends StatelessWidget {
  const _Picker({this.state});
  final SharedState? state;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('PsyGames · 3D')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: runnerPreviewCards(context, state),
      ),
    ),
  );
}

/// Entry metadata for the local catalogue and the handoff. This does not
/// register any route in the shipping app.
class RunnerPreviewCard extends ListTile {
  const RunnerPreviewCard({
    super.key,
    required this.entry,
    super.leading,
    super.title,
    super.subtitle,
    super.onTap,
  });

  final String entry;
}

List<RunnerPreviewCard> runnerPreviewCards(
  BuildContext context,
  SharedState? state,
) => [
  RunnerPreviewCard(
    entry: vocabularyRunnerRoute,
    key: const Key('preview-vocabulary'),
    leading: const Icon(Icons.route),
    title: Text(L.t('runnerPilotWords')),
    subtitle: Text(L.t('runnerPilotWordsDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => VocabularyRunnerEntry(state: state),
      ),
    ),
  ),
  RunnerPreviewCard(
    entry: spaceRunnerRoute,
    key: const Key('preview-flight'),
    leading: const Icon(Icons.rocket_launch),
    title: Text(L.t('runnerPilotFlight')),
    subtitle: Text(L.t('runnerPilotFlightDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => RunnerPilotScreen.orbit(state: state),
      ),
    ),
  ),
  RunnerPreviewCard(
    entry: rotationFlightRoute,
    key: const Key('preview-rotation'),
    leading: const Icon(Icons.view_in_ar),
    title: Text(L.t('runnerRotationFlight')),
    subtitle: Text(L.t('runnerRotationFlightDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => RunnerPilotScreen.rotationFlight(
          state: state,
          seed: 'spatial-lab-flight',
        ),
      ),
    ),
  ),
  RunnerPreviewCard(
    entry: sprintRunnerRoute,
    key: const Key('preview-sprint'),
    leading: const Icon(Icons.calculate_outlined),
    title: Text(L.t('runnerPilotSprint')),
    subtitle: Text(L.t('runnerPilotSprintDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => RunnerPilotScreen.sprint(state: state),
      ),
    ),
  ),
  RunnerPreviewCard(
    entry: sudokuRunnerRoute,
    key: const Key('preview-sudoku'),
    leading: const Icon(Icons.grid_on),
    title: Text(L.t('runnerPilotSudoku')),
    subtitle: Text(L.t('runnerPilotSudokuDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => SudokuRunnerEntry(state: state)),
    ),
  ),
  RunnerPreviewCard(
    entry: goodsRunnerRoute,
    key: const Key('preview-goods'),
    leading: const Icon(Icons.inventory_2_outlined),
    title: Text(L.t('runnerPilotGoods')),
    subtitle: Text(L.t('runnerPilotGoodsDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => GoodsRunnerEntry(state: state)),
    ),
  ),
  RunnerPreviewCard(
    entry: waterRunnerRoute,
    key: const Key('preview-water'),
    leading: const Icon(Icons.water_drop_outlined),
    title: Text(L.t('runnerPilotWater')),
    subtitle: Text(L.t('runnerPilotWaterDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => WaterRunnerEntry(state: state)),
    ),
  ),
  for (final mode in [TubeRunnerMode.balls, TubeRunnerMode.nuts])
    RunnerPreviewCard(
      entry: mode == TubeRunnerMode.balls ? ballsRunnerRoute : nutsRunnerRoute,
      key: ValueKey('preview-${mode.name}'),
      leading: Icon(
        mode == TubeRunnerMode.balls
            ? Icons.sports_basketball
            : Icons.settings_outlined,
      ),
      title: Text(mode.title),
      subtitle: Text(mode.description),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => WaterRunnerEntry(state: state, mode: mode),
        ),
      ),
    ),
  RunnerPreviewCard(
    entry: hanoiRunnerRoute,
    key: const Key('preview-hanoi'),
    leading: const Icon(Icons.stacked_bar_chart),
    title: Text(L.t('runnerPilotHanoi')),
    subtitle: Text(L.t('runnerPilotHanoiDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => RunnerPilotScreen.hanoi(sharedState: state),
      ),
    ),
  ),
  RunnerPreviewCard(
    entry: visualRunnerRoute,
    key: const Key('preview-visual'),
    leading: const Icon(Icons.search),
    title: Text(L.t('runnerVisualSearch')),
    subtitle: Text(L.t('runnerVisualSearchDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => RunnerPilotScreen.visual(
          sharedState: state,
          seed: 'visual-preview',
        ),
      ),
    ),
  ),
  RunnerPreviewCard(
    entry: digitSpanRunnerRoute,
    key: const Key('preview-digit'),
    leading: const Icon(Icons.pin_outlined),
    title: Text(L.t('runnerDigitSpan')),
    subtitle: Text(L.t('runnerDigitSpanDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            RunnerPilotScreen.digitSpan(sharedState: state, seed: 174),
      ),
    ),
  ),
  if (state case final shared?)
    RunnerPreviewCard(
      entry: phonemeRunnerRoute,
      key: const Key('preview-phoneme'),
      leading: const Icon(Icons.hearing),
      title: Text(L.t('runnerPhoneme')),
      subtitle: Text(L.t('runnerPhonemeDesc')),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => PhonemeRunnerEntry(state: shared, seed: 174),
        ),
      ),
    ),
  RunnerPreviewCard(
    entry: flankerRunnerRoute,
    key: const Key('preview-flanker'),
    leading: const Icon(Icons.alt_route),
    title: Text(L.t('runnerFlanker')),
    subtitle: Text(L.t('runnerFlankerDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            RunnerPilotScreen.flanker(sharedState: state, seed: 174),
      ),
    ),
  ),
  RunnerPreviewCard(
    entry: wordPairsRunnerRoute,
    key: const Key('preview-word-pairs'),
    leading: const Icon(Icons.link),
    title: Text(L.t('runnerWordPairs')),
    subtitle: Text(L.t('runnerWordPairsDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => WordPairsRunnerEntry(state: state, seed: 174),
      ),
    ),
  ),
  RunnerPreviewCard(
    entry: breathRunnerRoute,
    key: const Key('preview-breath'),
    leading: const Icon(Icons.spa_outlined),
    title: Text(L.t('runnerBreath')),
    subtitle: Text(L.t('runnerBreathDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => BreathRunnerEntry(state: state)),
    ),
  ),
  RunnerPreviewCard(
    entry: scholarsRunnerRoute,
    key: const Key('preview-scholars'),
    leading: const Icon(Icons.grid_on_outlined),
    title: Text(L.t('runnerScholars')),
    subtitle: Text(L.t('runnerScholarsDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ScholarsRunnerEntry(state: state, seed: 174),
      ),
    ),
  ),
  RunnerPreviewCard(
    entry: patternRunnerRoute,
    key: const Key('preview-pattern'),
    leading: const Icon(Icons.linear_scale),
    title: Text(L.t('runnerPattern')),
    subtitle: Text(L.t('runnerPatternDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            RunnerPilotScreen.pattern(sharedState: state, seed: '174'),
      ),
    ),
  ),
  RunnerPreviewCard(
    entry: scaleRunnerRoute,
    key: const Key('preview-scale'),
    leading: const Icon(Icons.straighten),
    title: Text(L.t('runnerScale')),
    subtitle: Text(L.t('runnerScaleDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            RunnerPilotScreen.scale(sharedState: state, seed: 'math-slider-1'),
      ),
    ),
  ),
  RunnerPreviewCard(
    entry: lexicalRunnerRoute,
    key: const Key('preview-lexical'),
    leading: const Icon(Icons.abc_outlined),
    title: Text(L.t('runnerLexical')),
    subtitle: Text(L.t('runnerLexicalDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => LexicalRunnerEntry(state: state, seed: '174'),
      ),
    ),
  ),
  RunnerPreviewCard(
    entry: schulteRunnerRoute,
    key: const Key('preview-schulte'),
    leading: const Icon(Icons.grid_on),
    title: Text(L.t('runnerSchulte')),
    subtitle: Text(L.t('runnerSchulteDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            RunnerPilotScreen.schulte(sharedState: state, seed: 174),
      ),
    ),
  ),
  RunnerPreviewCard(
    entry: stroopRunnerRoute,
    key: const Key('preview-stroop'),
    leading: const Icon(Icons.palette_outlined),
    title: Text(L.t('runnerStroop')),
    subtitle: Text(L.t('runnerStroopDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => RunnerPilotScreen.stroop(sharedState: state, seed: 174),
      ),
    ),
  ),
  RunnerPreviewCard(
    entry: sokobanRunnerRoute,
    key: const Key('preview-sokoban'),
    leading: const Icon(Icons.inventory_2_outlined),
    title: Text(L.t('runnerSokoban')),
    subtitle: Text(L.t('runnerSokobanDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => SokobanRunnerEntry(state: state)),
    ),
  ),
  RunnerPreviewCard(
    entry: semanticRunnerRoute,
    key: const Key('preview-semantic'),
    leading: const Icon(Icons.category_outlined),
    title: Text(L.t('runnerSemantic')),
    subtitle: Text(L.t('runnerSemanticDesc')),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => SemanticRunnerEntry(state: state, seed: '174'),
      ),
    ),
  ),
  for (final kind in NativeBoardKind.values)
    RunnerPreviewCard(
      entry: kind.route,
      key: ValueKey('preview-${kind.slug}'),
      leading: const Icon(Icons.grid_on),
      title: Text(L.t(kind.titleKey)),
      subtitle: Text(L.t(kind.descriptionKey)),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => NativeBoardRunnerEntry(kind: kind, state: state),
        ),
      ),
    ),
  for (final kind in CognitiveRunnerKind.values)
    RunnerPreviewCard(
      entry: kind.route,
      key: ValueKey('preview-${kind.slug}'),
      leading: const Icon(Icons.psychology_outlined),
      title: Text(L.t(kind.titleKey)),
      subtitle: Text(L.t(kind.descriptionKey)),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              CognitiveRunnerEntry(kind: kind, state: state, seed: 174),
        ),
      ),
    ),
  for (final kind in <RunnerScenario>[
    ...FollowupRunnerKind.values,
    ...LabRunnerKind.values,
  ])
    RunnerPreviewCard(
      entry: kind.route,
      key: ValueKey('preview-${kind.slug}'),
      leading: const Icon(Icons.explore_outlined),
      title: Text(L.t(kind.titleKey)),
      subtitle: Text(L.t(kind.descriptionKey)),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              FollowupRunnerEntry(kind: kind, state: state, seed: 174),
        ),
      ),
    ),
];
