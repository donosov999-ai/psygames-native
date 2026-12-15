import 'dart:convert';

import '../../shell/trail/generator.dart';
import 'inventory.dart';

class AttentionStep {
  const AttentionStep(this.route, this.level, {this.track = 'regular'});
  final String route;
  final int level;
  final String track;
  String get key => '$route|$track|$level';
  Map<String, Object> toJson() => {
    'route': route,
    'track': track,
    'level': level,
  };
  static AttentionStep fromJson(Map<String, dynamic> json) => AttentionStep(
    json['route'] as String,
    json['level'] as int,
    track: json['track'] as String,
  );
}

class AttentionPlan {
  const AttentionPlan(this.steps);
  static const asset = 'assets/levels/attention-trail.json';
  static const _opening = [
    '/games/stroop|regular|1',
    '/games/stroop|regular|2',
    '/games/stroop|regular|3',
  ];
  final List<AttentionStep> steps;

  factory AttentionPlan.fromSources(
    List<AttentionSource> sources, {
    AttentionPlan? previous,
  }) {
    if (sources.isEmpty || sources.first.route != '/games/stroop') {
      throw StateError('The trail must start with classic Stroop');
    }
    final seen = <String>{};
    final inventories = <List<AttentionStep>>[];
    for (final s in sources) {
      if (!seen.add(s.route)) throw StateError('Duplicate source ${s.route}');
      inventories.add([
        for (final level in s.levels) AttentionStep(s.route, level),
      ]);
    }
    if (inventories.first.length < 3 ||
        inventories.first.take(3).map((s) => s.level).join(',') != '1,2,3') {
      throw StateError('The first three Stroop levels must exist');
    }
    return AttentionPlan(
      TrailGenerator<AttentionStep>(
        idOf: (step) => step.key,
        identityOf: (step) => step.toJson(),
        blockSize: 3,
        allocation: TrailAllocation.roundRobinBySourcePosition,
      ).generate(
        inventories,
        published: previous?.steps ?? const [],
        opening: _opening,
        publishedOrder: TrailPublishedOrder.reflowAfterOpening,
      ),
    );
  }

  factory AttentionPlan.decode(String raw) {
    final data = jsonDecode(raw) as Map<String, dynamic>;
    if (data['version'] != 1) {
      throw const FormatException('Unknown attention trail version');
    }
    final steps = [
      for (final row in data['steps'] as List)
        AttentionStep.fromJson((row as Map).cast<String, dynamic>()),
    ];
    if (steps.length < _opening.length ||
        _opening.indexed.any((row) => steps[row.$1].key != row.$2)) {
      throw const FormatException('First three Stroop steps are fixed');
    }
    final keys = <String>{};
    for (final step in steps) {
      if (!step.route.startsWith('/games/') ||
          step.level < 1 ||
          step.track != 'regular' ||
          !keys.add(step.key)) {
        throw FormatException('Invalid or duplicate step ${step.key}');
      }
    }
    return AttentionPlan(List.unmodifiable(steps));
  }

  /// Preserve the reached prefix including the current step on an upgrade.
  List<AttentionStep> orderForProfile(
    List<AttentionStep> previous,
    int reached,
  ) {
    if (reached < 1 || reached > previous.length + 1) {
      throw const FormatException('Invalid reached level');
    }
    final identities = steps.map((s) => s.key).toSet();
    if (previous.map((s) => s.key).toSet().length != previous.length) {
      throw const FormatException('Duplicate saved trail identity');
    }
    if (previous.any((s) => !identities.contains(s.key))) {
      throw StateError('Saved source level disappeared');
    }
    final count = reached.clamp(0, previous.length);
    final pinned = previous.take(count).toList();
    final used = pinned.map((step) => step.key).toSet();
    if (used.length != pinned.length) {
      throw const FormatException('Duplicate pinned level');
    }
    return List.unmodifiable([
      ...pinned,
      for (final step in steps)
        if (used.add(step.key)) step,
    ]);
  }

  String encode() =>
      '${const JsonEncoder.withIndent('  ').convert({
        'version': 1,
        'steps': [for (final step in steps) step.toJson()],
      })}\n';
}
