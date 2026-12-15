import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'game_shell.dart';
import 'l10n.dart';
import 'level_access.dart';
import 'level_ladder.dart';
import 'level_transition.dart';
import 'shared_state.dart';
import 'trail/credit_service.dart';
import 'trail_checkpoint.dart';

typedef AuthoredTrailPlay = Future<TransitOutcome> Function(
  BuildContext context, SharedState state, LevelLadder host,
);

class AuthoredTrailStep {
  const AuthoredTrailStep(this.id, this.label, this.play);

  final String id;
  final String label;
  final AuthoredTrailPlay play;
}

/// The visible number is a projection of a generated list, not a save key.
/// Only a confirmed win writes stars; a loss or exit can't move the cursor.
class AuthoredTrailProgress implements LevelStore, StarsStore, TrailJourneyStore {
  AuthoredTrailProgress(this.state, this.profile, this.host, this.ids, this.played, {
    this.sourceStars,
    this.hasUnfinishedAttempt,
  })
      : assert(played >= 1 && played <= ids.length);

  final SharedState state;
  final String profile;
  final String host;
  final List<String> ids;
  final int played;
  final Map<String, int> Function()? sourceStars;
  final bool Function(String)? hasUnfinishedAttempt;

  static String key(String profile, String host) => 'psygames_${host}_tasks_v1_$profile';

  static Map<String, int> read(SharedState state, String profile, String host) {
    final raw = state.get(key(profile, host));
    if (raw == null) return {};
    try {
      final value = jsonDecode(raw);
      if (value is Map) {
        return {
          for (final e in value.entries)
            if (e.key is String && e.value is int &&
                (e.value as int) >= 1 && (e.value as int) <= 3)
              e.key as String: e.value as int,
        };
      }
    } on FormatException {
      // A damaged record must not prevent opening the hub.
    }
    return {};
  }

  static int firstUnfinished(List<String> ids, Map<String, int> stars) =>
      TrailStepAccess.nextIndex(ids, stars);

  static Map<String, int> combine(
    Map<String, int> own, Map<String, int> source,
  ) => {
    ...own,
    for (final entry in source.entries)
      entry.key: math.max(own[entry.key] ?? 0, entry.value),
  };

  Map<String, int> _project(Map<String, int> own) =>
      combine(own, sourceStars?.call() ?? const {});

  int _next(Map<String, int> stars) => TrailStepAccess.nextIndex(
    ids, stars, hasUnfinishedAttempt: hasUnfinishedAttempt,
  );

  @override
  int? nextJourneyPosition(int playedLevel) {
    final next = _next(_project(read(state, profile, host)));
    return next < 0 ? null : next + 1;
  }

  @override
  Future<int?> readInt(String key) async =>
      key.endsWith('.best') && read(state, profile, host).containsKey(ids[played - 1])
          ? played + 1 : played;

  @override
  Future<void> writeInt(String key, int value) async {}

  @override
  Future<Map<int, int>> readStars(String gameId) async {
    final stars = _project(read(state, profile, host));
    return {for (final (index, id) in ids.indexed) index + 1: ?stars[id]};
  }

  @override
  Future<void> writeStars(String gameId, Map<int, int> stars) async {
    if (state.activeProfile != profile) return;
    final earned = stars[played];
    if (earned == null) return;
    final id = ids[played - 1];
    final saved = read(state, profile, host);
    if (earned > (saved[id] ?? 0)) saved[id] = earned;
    await state.set(key(profile, host), jsonEncode(saved));
    if (state.activeProfile != profile) return;
    final next = _next(_project(saved));
    await state.set(SharedState.levelKey(host, profile),
        '${next < 0 ? ids.length : next + 1}');
  }
}

/// One card, one map and one continuation path for an authored trail.
/// Guests emit their normal result; LevelTransition owns reporting and effects.
class AuthoredHubTrail extends StatefulWidget {
  const AuthoredHubTrail({
    super.key, required this.state, required this.host,
    required this.title, required this.load, this.loadCredit,
  });

  final SharedState state;
  final String host;
  final String title;
  final Future<List<AuthoredTrailStep>> Function() load;
  final Future<TrailCreditService> Function(SharedState)? loadCredit;

  @override
  State<AuthoredHubTrail> createState() => _AuthoredHubTrailState();
}

class _AuthoredHubTrailState extends State<AuthoredHubTrail> {
  late final _profile = widget.state.activeProfile;
  late Future<List<AuthoredTrailStep>> _loading;
  TrailCreditService? _credit;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _loading = _readMap();
  }

  Future<List<AuthoredTrailStep>> _readMap() async {
    final steps = await widget.load();
    if (steps.isEmpty || steps.map((s) => s.id).toSet().length != steps.length) {
      throw const FormatException('Empty or duplicate authored trail');
    }
    if (widget.loadCredit case final register?) {
      try {
        _credit = await register(widget.state);
        await _credit!.recover(widget.host, _profile);
      } catch (error) {
        debugPrint('Trail credit not ready: ${error.runtimeType}');
      }
    }
    return steps;
  }

  Map<String, int> _credited() => _credit?.stars(widget.host, _profile) ?? const {};

  Map<String, int> _ownStars() =>
      AuthoredTrailProgress.read(widget.state, _profile, widget.host);

  Map<String, int> _stars() => AuthoredTrailProgress.combine(_ownStars(), _credited());

  bool _hasAttempt(String id) => _credit != null && TrailCheckpoint.forTask(
    widget.state, profile: _profile, host: widget.host, id: id,
  ).read() != null;

  int _next(List<String> ids, Map<String, int> stars) => TrailStepAccess.nextIndex(
    ids, stars, hasUnfinishedAttempt: _credit == null ? null : _hasAttempt,
  );

  bool get _ownsRoute => mounted && widget.state.activeProfile == _profile &&
      (ModalRoute.of(context)?.isCurrent ?? true);

  Future<void> _open(List<AuthoredTrailStep> steps, int position) async {
    if (_running || !_ownsRoute) return;
    final ids = steps.map((s) => s.id).toList(growable: false);
    final stars = _stars();
    final next = _next(ids, stars);
    if (!TrailStepAccess.canOpen(
      ids[position],
      nextId: next < 0 ? null : ids[next],
      stars: stars,
    )) {
      return;
    }
    setState(() => _running = true);
    final replay = stars.containsKey(ids[position]) && !_hasAttempt(ids[position]);
    try {
      var at = position;
      while (at >= 0 && _ownsRoute) {
        final host = LevelLadder(
          gameId: widget.host,
          store: AuthoredTrailProgress(
            widget.state, _profile, widget.host, ids, at + 1,
            sourceStars: _credited,
            hasUnfinishedAttempt: _hasAttempt,
          ),
          maxLevel: steps.length + 1,
          lastLevel: steps.length,
        );
        await host.load();
        if (!mounted || !_ownsRoute) return;
        final outcome = await steps[at].play(context, widget.state, host);
        if (!mounted || !_ownsRoute) return;
        if (outcome == TransitOutcome.unavailable) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(content: Text(L.t('retry'))),
          );
        }
        if (replay || outcome != TransitOutcome.passed ||
            !_ownStars().containsKey(ids[at])) {
          break;
        }
        at = _next(ids, _stars());
      }
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<AuthoredTrailStep>>(
    future: _loading,
    builder: (context, snapshot) {
      final steps = snapshot.data;
      final stars = _stars();
      final next = steps == null ? -1 :
          _next(steps.map((s) => s.id).toList(), stars);
      return GameShell(
        title: widget.title,
        allowPause: false,
        levelMap: false,
        startAction: steps != null && !_running && next >= 0
            ? GameStartAction(
                key: const Key('authored-trail-start'),
                label: '${L.t('level')} ${next + 1} · ${steps[next].label}',
                onTap: () => _open(steps, next),
              )
            : null,
        field: (_, height) => SizedBox(
          height: height,
          child: snapshot.hasError
              ? Center(child: TextButton(
                  onPressed: () => setState(() => _loading = _readMap()),
                  child: Text(L.t('retry')),
                ))
              : steps == null
              ? const Center(child: CircularProgressIndicator())
              : ListView.builder(
                  itemCount: steps.length + (next < 0 ? 1 : 0),
                  itemBuilder: (_, row) {
                    if (next < 0 && row == 0) {
                      return ListTile(
                        key: const Key('authored-trail-complete'),
                        leading: const Icon(Icons.emoji_events_outlined),
                        title: Text(L.t('outcomeAllLevelsComplete')),
                      );
                    }
                    final position = next < 0 ? row - 1 : row;
                    final step = steps[position];
                    final earned = stars[step.id];
                    final open = TrailStepAccess.canOpen(
                      step.id,
                      nextId: next < 0 ? null : steps[next].id,
                      stars: stars,
                    );
                    return ListTile(
                      key: ValueKey(step.id),
                      leading: Text('${position + 1}'),
                      title: Text(step.label),
                      trailing: earned != null
                          ? Text('★' * earned)
                          : Icon(open ? Icons.play_arrow : Icons.lock_outline),
                      onTap: !_running && open ? () => _open(steps, position) : null,
                    );
                  },
                ),
        ),
      );
    },
  );
}
