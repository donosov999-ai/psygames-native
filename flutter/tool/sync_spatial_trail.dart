import 'dart:convert';
import 'dart:io';

// ignore: avoid_relative_lib_imports
import '../lib/shell/trail/generator.dart';
import 'sync_trail_manifest.dart';

const spatialTrailAsset = 'assets/levels/spatial-trail.json';

TrailRow loadSpatialTrailInventory() {
  final collector = File.fromUri(
    Platform.script.resolve('../tools/spatial-trail-inventory.mjs'),
  );
  final result = Process.runSync('node', [collector.path]);
  if (result.exitCode != 0) throw StateError('${result.stderr}'.trim());
  return jsonDecode(result.stdout as String) as TrailRow;
}

List<TrailRow> spatialTrailRows(
  TrailRow inventory, {
  List<TrailRow> published = const [],
}) {
  final families = (inventory['families'] as List)
      .map((values) => (values as List).cast<String>())
      .toList(growable: false);
  final queues = [
    for (final items in inventory['queues'] as List)
      (items as List).cast<TrailRow>(),
  ];
  // Bank rows can move to another level number without changing the board;
  // rotation levels include that number in their actual rules.
  Object identity(TrailRow task) => [
    for (final field in [
      'route',
      'kind',
      'params',
      'seed',
      'rules',
      'fingerprint',
    ])
      task[field],
    if (task['kind'] != null) task['level'],
  ];
  final placed =
      TrailGenerator<TrailRow>(
        idOf: (task) => task['id'] as String,
        identityOf: identity,
        blockSize: 1,
      ).generateBanded(
        queues,
        familyOf: (task) {
          final track = (task['track'] as String).split('/').first;
          return families.indexWhere((group) => group.contains(track));
        },
        familyCount: families.length,
        bandCount: 4,
        roundSize: 8,
        opening: (inventory['opening'] as List).cast<String>(),
        published: published,
      );
  final rows = [
    for (final step in placed)
      if (step.band == null)
        step.task
      else
        {...step.task, 'round': step.round, 'band': step.band},
  ];
  if (published.isEmpty) return rows;
  final byId = {for (final row in rows) row['id']: row};
  final known = published.map((row) => row['id']).toSet();
  final lastRound = published.fold<int>(0, (last, row) {
    final round = row['round'];
    return round is int && round > last ? round : last;
  });
  final added = rows.where((row) => !known.contains(row['id'])).toList();
  // Difficulty bands arrange the unplayed additions, never move a task that
  // already has a player-visible position. Pin the old headings as well.
  return [
    for (final old in published)
      {
        ...byId[old['id']]!,
        if (old.containsKey('round')) 'round': old['round'],
        if (old.containsKey('band')) 'band': old['band'],
      },
    for (final (i, row) in added.indexed)
      {...row, 'round': lastRound + 1 + i ~/ 8, 'band': 4},
  ];
}

void main(List<String> args) => syncTrailManifest(
  args,
  asset: spatialTrailAsset,
  listKey: null,
  render: (published) =>
      '${const JsonEncoder.withIndent('  ').convert(spatialTrailRows(loadSpatialTrailInventory(), published: published))}\n',
);
