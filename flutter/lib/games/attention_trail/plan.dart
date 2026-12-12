import 'dart:convert';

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
  final List<AttentionStep> steps;

  factory AttentionPlan.fromSources(List<AttentionSource> sources) {
    if (sources.isEmpty || sources.first.route != '/games/stroop') {
      throw StateError('The trail must start with classic Stroop');
    }
    final seen = <String>{};
    final inventories = <List<int>>[];
    for (final s in sources) {
      if (!seen.add(s.route)) throw StateError('Duplicate source ${s.route}');
      inventories.add(s.levels);
    }
    if (inventories.first.length < 3 ||
        inventories.first.take(3).join(',') != '1,2,3') {
      throw StateError('The first three Stroop levels must exist');
    }
    final result = <AttentionStep>[];
    for (
      var start = 0;
      inventories.any((levels) => start < levels.length);
      start += 3
    ) {
      for (var i = 0; i < sources.length; i++) {
        final levels = inventories[i];
        for (var j = start; j < start + 3 && j < levels.length; j++) {
          result.add(AttentionStep(sources[i].route, levels[j]));
        }
      }
    }
    return AttentionPlan(List.unmodifiable(result));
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
    if (steps.length < 3 ||
        steps[0].key != '/games/stroop|regular|1' ||
        steps[1].key != '/games/stroop|regular|2' ||
        steps[2].key != '/games/stroop|regular|3') {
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

  /// Refuse to overwrite a previously published map after a source disappears.
  void requireExisting(AttentionPlan previous) {
    final keys = steps.map((step) => step.key).toSet();
    final missing = previous.steps
        .where((step) => !keys.contains(step.key))
        .map((s) => s.key)
        .toList();
    if (missing.isNotEmpty) {
      throw StateError('Source levels disappeared: ${missing.join(', ')}');
    }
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
