import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import 'inventory.dart';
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
    final displayLevel = complete
        ? order.length
        : ladder.level + (_advanceCompletedTail ? 1 : 0);
    final current = complete ? null : order[displayLevel - 1];
    final source = current == null
        ? null
        : attentionSources.firstWhere((s) => s.route == current.route);
    return GameShell(
      title: L.t('attentionConflict'),
      allowPause: false,
      startAction: complete
          ? null
          : GameStartAction(onTap: _busy ? null : _play),
      hud: [
        HudItem(
          label: L.t('level'),
          value: '$displayLevel',
          icon: Icons.flag_outlined,
        ),
      ],
      field: (context, h) => SizedBox(
        height: h,
        child: Column(
          children: [
            Text(
              L.t('levelMap'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text('$displayLevel / ${order.length}'),
            const SizedBox(height: 12),
            Text(
              complete ? L.t('done') : L.t(source!.labelKey),
              key: const Key('attention-trail-game'),
              textAlign: TextAlign.center,
            ),
            if (current != null)
              Text(
                '${L.t('level')} ${current.level}',
                key: const Key('attention-trail-source-level'),
              ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                key: const Key('attention-trail-list'),
                itemCount: order.length,
                itemBuilder: (context, index) {
                  final step = order[index];
                  final source = attentionSources.firstWhere(
                    (s) => s.route == step.route,
                  );
                  return ListTile(
                    dense: true,
                    selected: index == displayLevel - 1,
                    title: Text('${index + 1}. ${L.t(source.labelKey)}'),
                    trailing: Text('${L.t('level')} ${step.level}'),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
