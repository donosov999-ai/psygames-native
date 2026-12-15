import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shell/hub_trail_setup.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail_step_preview.dart';
import '../stroop/screen.dart' show StroopSetupPreview;
import 'plan.dart';

String attentionTrailOrderKey(String profile) =>
    '${SharedState.prefix}attention_trail_order_$profile';

/// The host is separate from all personal mode ladders.
class AttentionTrailScreen extends StatefulWidget {
  const AttentionTrailScreen({super.key, required this.state, this.plan});
  final SharedState state;
  final AttentionPlan? plan;
  @override
  State<AttentionTrailScreen> createState() => _AttentionTrailScreenState();
}

class _AttentionTrailScreenState extends State<AttentionTrailScreen> {
  LevelLadder? _ladder;
  List<AttentionStep>? _order;
  String? _saved;
  String? _profile;
  Object? _error;
  bool _busy = false;
  bool _advanceCompletedTail = false;
  bool _completedLegacyTail = false;
  Map<int, int> _stars = const {};

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    try {
      final state = widget.state;
      final profile = state.activeProfile;
      final plan =
          widget.plan ??
          AttentionPlan.decode(
            await rootBundle.loadString(AttentionPlan.asset),
          );
      final ladder = LevelLadder(
        gameId: 'attention_trail',
        store: SharedLevelStore(state, profile: profile),
        maxLevel: plan.steps.length + 1,
        lastLevel: plan.steps.length,
      );
      await ladder.load();
      final raw = state.get(attentionTrailOrderKey(profile));
      final previous = raw == null
          ? plan.steps
          : [
              for (final row in jsonDecode(raw) as List)
                AttentionStep.fromJson((row as Map).cast<String, dynamic>()),
            ];
      final order = plan.orderForProfile(
        previous,
        ladder.best > ladder.level ? ladder.best : ladder.level,
      );
      final stars = await ladder.stars();
      final advanceCompletedTail =
          raw != null &&
          previous.length < order.length &&
          ladder.level == previous.length &&
          (stars[ladder.level] ?? 0) > 0;
      final completedLegacyTail =
          raw != null &&
          previous.length == order.length &&
          ladder.level == previous.length &&
          (stars[ladder.level] ?? 0) > 0;
      if (!mounted || state.activeProfile != profile) return;
      setState(() {
        _ladder = ladder;
        _order = order;
        _saved = raw;
        _profile = profile;
        _advanceCompletedTail = advanceCompletedTail;
        _completedLegacyTail = completedLegacyTail;
        _stars = stars;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _play() async {
    final ladder = _ladder;
    final order = _order;
    final profile = _profile;
    if (_busy ||
        ladder == null ||
        order == null ||
        profile == null ||
        _completedLegacyTail ||
        ladder.level > order.length ||
        widget.state.activeProfile != profile) {
      return;
    }
    setState(() => _busy = true);
    try {
      final key = attentionTrailOrderKey(profile);
      if (widget.state.get(key) != _saved) {
        setState(() => _error = StateError('Trail changed'));
        return;
      }
      final saved = jsonEncode([for (final step in order) step.toJson()]);
      await widget.state.set(key, saved);
      if (!mounted || widget.state.activeProfile != profile) return;
      _saved = saved;
      if (_advanceCompletedTail) {
        final store = SharedLevelStore(widget.state, profile: profile);
        final next = ladder.level + 1;
        await store.writeInt('attention_trail.level', next);
        await store.writeInt('attention_trail.best', next);
        await ladder.load();
        if (!mounted || widget.state.activeProfile != profile) return;
        _advanceCompletedTail = false;
      }
      while (mounted &&
          widget.state.activeProfile == profile &&
          ModalRoute.of(context)?.isCurrent != false &&
          ladder.level <= order.length) {
        final played = ladder.level;
        final step = order[played - 1];
        final outcome = await LevelTransition.play(
          context,
          state: widget.state,
          host: ladder,
          step: LadderTransit(
            game: step.route,
            gameLevel: step.level,
            taskId: step.key,
          ),
        );
        if (outcome != TransitOutcome.passed || ladder.level != played + 1) {
          break;
        }
      }
      final stars = await ladder.stars();
      if (mounted && widget.state.activeProfile == profile) {
        setState(() => _stars = stars);
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ladder = _ladder;
    final order = _order;
    if (_error != null) {
      return Scaffold(body: Center(child: Text(L.t('sliderError'))));
    }
    if (ladder == null || order == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final complete = _completedLegacyTail || ladder.level > order.length;
    return HubTrailSetup(
      title: L.t('attentionConflict'),
      startKey: const Key('attention-trail-start'),
      last: order.length,
      current: complete ? null : ladder.level + (_advanceCompletedTail ? 1 : 0),
      stars: _stars,
      allowReplay: false,
      busy: _busy,
      onStart: (_) => _play(),
      previewAt: (number) {
        final step = order[number - 1];
        return TrailStepPreview(
          taskId: step.key,
          route: step.route,
          example: Uri.parse(step.route).path == '/games/stroop'
              ? const StroopSetupPreview() : null,
        );
      },
    );
  }
}
