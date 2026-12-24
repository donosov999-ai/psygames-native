import 'dart:convert';
import 'dart:io';

// ignore: avoid_relative_lib_imports
import '../lib/games/sorting_hub/trail_source_credit.dart';
// ignore: avoid_relative_lib_imports
import '../lib/shell/trail/generator.dart';
import 'sync_trail_manifest.dart';

const sortingTrailAsset = 'assets/levels/sorting-trail-candidate.json';

const _tracks = [
  // Доски тропы опубликованы и не меняются; личная лестница живёт в goods_sort.json.
  ('goods-sort', 'goods_sort_trail.json', {'set': 'mix', 'layout': 'narrow'}),
  ('water-sort', 'sort_tubes.json', {'skin': 'water'}),
  ('ball-sort', 'sort_tubes.json', {'skin': 'balls'}),
  ('cake-sort', 'cake_sort_trail.json', {'skin': 'cake'}),
  ('tower-london', 'tower_london.json', {'rounds': 'stock'}),
];
const _intro = [
  'goods-sort/1',
  'water-sort/1',
  'ball-sort/1',
  'goods-sort/2',
  'water-sort/2',
  'ball-sort/2',
  'cake-sort/1',
  'tower-london/1',
];

Set<String> get sortingCatalogFiles => {
  for (final (_, file, _) in _tracks) file,
};

bool _nonEmpty(Object? value) => value is List && value.isNotEmpty;

void _validateBoard(String slug, TrailRow row) {
  final field = row['field'];
  final valid = switch (slug) {
    'goods-sort' =>
      _nonEmpty(row['cells']) &&
          _nonEmpty(row['caps']) &&
          _nonEmpty(row['mask']),
    'cake-sort' => _nonEmpty(row['plates']),
    'tower-london' => _nonEmpty(row['puzzles']),
    _ =>
      field is Map &&
          _nonEmpty(field['tubes']) &&
          field['cap'] is int &&
          (field['cap'] as int) > 0,
  };
  if (!valid) {
    throw StateError('Unsupported board parameters: $slug/${row['level']}');
  }
}

List<TrailRow> sortingTrailRows(
  TrailRow hubs,
  Map<String, TrailRow> catalogs, {
  List<TrailRow> published = const [],
}) {
  final hub = (hubs['hubs'] as Map?)?['/games/sorting-hub'];
  if (hub is! List) throw StateError('Missing sorting hub');
  final routes = <String>{};
  for (final card in hub.cast<TrailRow>()) {
    final route = card['route'] as String;
    if (!routes.add(route)) throw StateError('Duplicate route: $route');
  }

  final sources = <List<TrailRow>>[];
  for (final (slug, file, params) in _tracks) {
    final route = '/games/$slug';
    if (!routes.contains(route)) throw StateError('Unsupported route: $route');
    final catalog = catalogs[file];
    final width = catalog?['narrowWidth'];
    if (slug == 'goods-sort' &&
        (catalog?['set'] != 'mix' || width is! num || width <= 390)) {
      throw StateError('Unsupported goods palette or narrow layout');
    }
    final rounds = catalog?['rounds'];
    if (slug == 'tower-london' && (rounds is! int || rounds < 1)) {
      throw StateError('Unsupported Tower of London round count');
    }
    final levels = catalog?['levels'];
    if (levels is! List || levels.isEmpty) {
      throw StateError('Missing levels: $file');
    }
    final queue = <TrailRow>[];
    final seen = <int>{};
    for (final (index, row) in levels.cast<TrailRow>().indexed) {
      final level = row['level'];
      if (level is! int || level < 1) throw StateError('Invalid level: $file');
      final taskId = '$slug/$level';
      if (!seen.add(level)) throw StateError('Duplicate taskId: $taskId');
      if (level != index + 1) {
        throw StateError('Unsupported level position: $taskId');
      }
      _validateBoard(slug, row);
      final board = slug == 'tower-london'
          ? {'row': row, 'rounds': rounds}
          : row;
      queue.add({
        'taskId': taskId,
        'route': route,
        'gameLevel': level,
        'params': params,
        'boardSha256': sortingBoardFingerprint(board),
      });
    }
    sources.add(queue);
  }
  if (published.isNotEmpty && published.length < _intro.length) {
    throw StateError('The introductory block changed');
  }
  return TrailGenerator<TrailRow>(
    idOf: (row) => row['taskId'] as String,
    identityOf: (row) => canonicalSortingBoard(row)!,
    blockSize: 1,
    allocation: TrailAllocation.roundRobinBySourcePosition,
  ).generate(sources, published: published, opening: _intro);
}

void main(List<String> args) => syncTrailManifest(
  args,
  asset: sortingTrailAsset,
  render: (published) {
    TrailRow read(String path) => jsonDecode(
      File.fromUri(Platform.script.resolve('../assets/$path'))
          .readAsStringSync(),
    ) as TrailRow;
    final rows = sortingTrailRows(read('hubs.json'), {
      for (final file in sortingCatalogFiles) file: read('levels/$file'),
    }, published: published);
    return '${const JsonEncoder.withIndent('  ').convert({'version': 1, 'steps': rows})}\n';
  },
);
