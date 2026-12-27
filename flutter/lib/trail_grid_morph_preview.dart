// Local-only launch target. Uses the stock games, with preferences isolated
// from the installed app and no changes to the catalogue or workout selector.
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'games/corsi/screen.dart';
import 'games/memory_matrix/screen.dart';
import 'games/picture_pairs/screen.dart';
import 'games/schulte/screen.dart';
import 'games/schulte/trail_table.dart';
import 'games/span_hub/trail_sources.dart';
import 'games/targets/screen.dart';
import 'shell/app_theme.dart';
import 'shell/arcade_announcer.dart';
import 'shell/authored_hub_trail.dart';
import 'shell/design_template.dart';
import 'shell/game_clock.dart';
import 'shell/game_rules.dart';
import 'shell/l10n.dart';
import 'shell/level_transition.dart';
import 'shell/shared_state.dart';
import 'shell/trail_board_morph.dart';
import 'shell/trail_step_preview.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The preview is an isolated test harness even when run on a device.
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({});
  final state = await SharedState.open();
  await L.load('ru');
  await GameRules.load();
  installGameClockLifecycle();
  runApp(
    ArcadeAnnouncerHost(
      state: state,
      child: TrailGridMorphPreview(state: state),
    ),
  );
}

class TrailGridMorphPreview extends StatefulWidget {
  const TrailGridMorphPreview({super.key, required this.state});

  final SharedState state;

  @override
  State<TrailGridMorphPreview> createState() => _TrailGridMorphPreviewState();
}

class _TrailGridMorphPreviewState extends State<TrailGridMorphPreview> {
  static const _host = 'trail_grid_morph_pilot';
  final _morph = TrailBoardMorph();

  @override
  void dispose() {
    _morph.cancel();
    super.dispose();
  }

  Future<List<AuthoredTrailStep>> _load() async {
    final memoryTasks = {
      for (final group in spanTrailSources().values)
        for (final task in group) task.id: task,
    };
    _Round memory(String id, String label, Widget Function(SharedState) build) {
      final task = memoryTasks[id]!;
      final uri = Uri.parse(task.route);
      return _Round(
        id,
        label,
        uri
            .replace(
              queryParameters: {...uri.queryParameters, 'spanTrailTask': id},
            )
            .toString(),
        task.level,
        build,
      );
    }

    final schulte = SchulteTrailTable.byId['schulte/intro-3']!;
    final rounds = [
      memory('corsi/grid/1', 'Корси', (state) => CorsiScreen(state: state)),
      memory(
        'matrix/static/1',
        'Матрица памяти',
        (state) => MemoryMatrixScreen(state: state),
      ),
      memory(
        'picture-pairs/pictures/3/2',
        'Парные картинки',
        (state) => PicturePairsScreen(state: state),
      ),
      _Round(
        schulte.id,
        'Шульте',
        SchulteTrailTable.route,
        schulte.level,
        (state) => SchulteScreen(state: state, trailTable: schulte),
      ),
      _Round(
        'targets/field/16',
        'Мишени',
        '/games/targets?mode=field&spanTrail=1&spanTrailTask=targets%2Ffield%2F16',
        16,
        (state) => TargetsScreen(
          state: state,
          showFirstStimulusImmediately: _morph.awaits('/games/targets'),
        ),
      ),
    ];
    return [
      for (final round in rounds)
        AuthoredTrailStep(
          round.id,
          round.label,
          (context, state, host, {skipAction}) {
            final stars = AuthoredTrailProgress.read(
              state,
              state.activeProfile,
              _host,
            );
            final remaining = rounds.where(
              (item) => !stars.containsKey(item.id),
            );
            final canContinue =
                !stars.containsKey(round.id) && remaining.length > 1;
            final next = canContinue ? remaining.skip(1).first : null;
            return LevelTransition.play(
              context,
              state: state,
              host: host,
              step: LadderTransit(
                game: round.url,
                gameLevel: round.level,
                taskId: round.id,
              ),
              buildGuest: round.build,
              boardMorph: _morph,
              morphSuccessor: next == null ? null : Uri.parse(next.url).path,
            );
          },
          level: round.level,
          preview: TrailStepPreview(taskId: round.id, route: round.url),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: appShellTheme(state, templateOverride: UiTemplate.aurora),
      darkTheme: appShellTheme(
        state,
        brightness: Brightness.dark,
        templateOverride: UiTemplate.aurora,
      ),
      home: AuthoredHubTrail(
        state: state,
        host: _host,
        title: 'Зарядка на одном поле',
        load: _load,
      ),
    );
  }
}

class _Round {
  const _Round(this.id, this.label, this.url, this.level, this.build);

  final String id;
  final String label;
  final String url;
  final int level;
  final Widget Function(SharedState) build;
}
