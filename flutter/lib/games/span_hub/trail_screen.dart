import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/hub_trail_setup.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail_step_preview.dart';
import '../memory_matrix/screen.dart' show MatrixSetupPreview;
import 'trail_credit.dart';
import 'trail_map.g.dart';
import 'trail_sources.dart';

final spanTrailSteps = <SpanTrailStep>[
  for (final id in spanTrailMap) _stepsById[id]!,
];
final _stepsById = {
  for (final group in spanTrailSources().values)
    for (final step in group) step.id: step,
};

class SpanTrailScreen extends StatefulWidget {
  const SpanTrailScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<SpanTrailScreen> createState() => _SpanTrailScreenState();
}

class _SpanTrailScreenState extends State<SpanTrailScreen> {
  late final _profile = widget.state.activeProfile;
  late final LevelLadder _ladder = LevelLadder(
    gameId: 'span_grid_trail',
    store: SharedLevelStore(widget.state, profile: _profile),
    maxLevel: spanTrailSteps.length + 1,
    lastLevel: spanTrailSteps.length,
  );
  Map<int, int> _stars = const {};
  bool _ready = false;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await _ladder.load();
    try {
      await recoverSpanTrailCredits(widget.state, _profile);
    } catch (error) {
      debugPrint('[SpanTrail] Could not recover source credit: ${error.runtimeType}');
    }
    final stars = await _readStars();
    if (!mounted) return;
    setState(() {
      _stars = stars;
      _ready = true;
    });
  }

  int get _next => (spanCreditProjection(
    widget.state,
    _profile,
    fromIndex: _ladder.level - 1,
  ).nextIndex ?? spanTrailSteps.length) + 1;

  Future<Map<int, int>> _readStars() async {
    final saved = Map<int, int>.of(await _ladder.stars());
    final credit = spanCreditedTrailStars(widget.state, _profile);
    for (final (index, step) in spanTrailSteps.indexed) {
      final stars = credit[step.id] ?? 0;
      if (stars > (saved[index + 1] ?? 0)) saved[index + 1] = stars;
    }
    return saved;
  }

  Future<void> _open(int position) async {
    if (_opening || widget.state.activeProfile != _profile) return;
    final replay = position < _ladder.level;
    setState(() => _opening = true);
    try {
      if (position > _ladder.level && position == _next) {
        await _ladder.setLevel(position);
      } else {
        _ladder.selectForSetup(position);
      }
      var played = position;
      while (mounted &&
          widget.state.activeProfile == _profile &&
          ModalRoute.of(context)?.isCurrent != false &&
          played <= spanTrailSteps.length) {
        if (!mounted) return;
        final step = spanTrailSteps[played - 1];
        final result = await LevelTransition.play(
          context,
          state: widget.state,
          host: _ladder,
          step: LadderTransit(
            game:
                '${step.route}&spanTrailTask=${Uri.encodeQueryComponent(step.id)}',
            gameLevel: step.level,
            taskId: step.id,
          ),
          credit: spanGuestCredit(widget.state, step.id),
        );
        if (!mounted || widget.state.activeProfile != _profile) return;
        if (result == TransitOutcome.unavailable) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(L.t('retry'))));
        }
        if (replay ||
            result != TransitOutcome.passed ||
            _ladder.level != played + 1) {
          break;
        }
        played = _next;
        if (played <= spanTrailSteps.length && played > _ladder.level) {
          await _ladder.setLevel(played);
        }
      }
      final stars = await _readStars();
      if (mounted) setState(() => _stars = stars);
    } finally {
      _ladder.activateForCurrentScreen();
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = L.t('spanGroup');
    if (!_ready) {
      return GameShell(
        title: title,
        allowPause: false,
        field: (_, _) => const Center(child: CircularProgressIndicator()),
      );
    }
    final next = _next;
    return HubTrailSetup(
      title: title,
      startKey: const Key('span-trail-start'),
      last: spanTrailSteps.length,
      current: next <= spanTrailSteps.length ? next : null,
      stars: _stars,
      busy: _opening,
      canReplayAt: (step) => step <= _ladder.best,
      onStart: _open,
      previewAt: (number) {
        final step = spanTrailSteps[number - 1];
        final route = Uri.parse(step.route);
        return TrailStepPreview(
          taskId: step.id,
          route: step.route,
          example: route.path == '/games/memory-matrix'
              ? MatrixSetupPreview.trail(
                  level: step.level,
                  mode: route.queryParameters['mode'] ?? 'static',
                  size: int.tryParse(route.queryParameters['size'] ?? '') ?? 3,
                )
              : null,
        );
      },
    );
  }
}
