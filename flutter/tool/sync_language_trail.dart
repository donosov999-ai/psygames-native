import 'dart:convert';
import 'dart:io';

// ignore: avoid_relative_lib_imports
import '../lib/shell/trail/generator.dart';
import 'sync_trail_manifest.dart';

const languageTrailAsset = 'assets/levels/language-trail.json';

List<TrailRow> languageTrailRows(
  List<TrailRow> inventory, {
  List<TrailRow> published = const [],
}) {
  // Rows published before fingerprints existed match by position only; once
  // written, the fingerprint and rank guard the level content by task ID.
  final guarded = published.isNotEmpty &&
      published.every((row) => row['fingerprint'] != null);
  Object identityOf(TrailRow row) => [
        if (guarded) row['fingerprint'],
        row['block'],
        row['order'],
      ];
  return TrailGenerator<TrailRow>(
    idOf: (row) => row['key'] as String,
    identityOf: identityOf,
    blockSize: 1,
  ).generateRanked(
    [inventory],
    published: published,
    compare: (a, b) {
      final block = (a['block'] as int).compareTo(b['block'] as int);
      if (block != 0) return block;
      final order = (a['order'] as int).compareTo(b['order'] as int);
      return order != 0
          ? order
          : (a['key'] as String).compareTo(b['key'] as String);
    },
  );
}

void main(List<String> args) => syncTrailManifest(
  args,
  asset: languageTrailAsset,
  listKey: 'stages',
  render: (published) {
    final collector = File.fromUri(
      Platform.script.resolve('language_trail_inventory.mjs'),
    );
    final result = Process.runSync('node', [collector.path]);
    if (result.exitCode != 0) throw StateError('${result.stderr}'.trim());
    final rows = languageTrailRows(
      (jsonDecode(result.stdout as String) as List).cast<TrailRow>(),
      published: published,
    );
    return '${const JsonEncoder.withIndent('  ').convert({'version': 1, 'stages': rows})}\n';
  },
);
