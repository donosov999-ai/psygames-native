import 'dart:convert';
import 'dart:io';

// ignore: avoid_relative_lib_imports
import '../lib/games/sorting_hub/trail_source_credit.dart';
// ignore: avoid_relative_lib_imports
import '../lib/shell/trail/generator.dart';
import 'sync_trail_manifest.dart';

TrailRow _read(String file) => jsonDecode(
  File.fromUri(Platform.script.resolve('../assets/$file')).readAsStringSync(),
) as TrailRow;

void main(List<String> args) => syncTrailManifest(
  args,
  asset: 'assets/levels/sorting-trail-siblings.json',
  render: (published) {
    final modes = _read('puzzles/modes.json');
    final stock = [
      ('nut-sort', _read('levels/sort_tubes.json')['levels'] as List),
      ('pizza-sort', _read('levels/cake_sort_trail.json')['levels'] as List),
    ];
    final sources = <List<TrailRow>>[
      for (final (slug, levels) in stock)
        [
          for (final (index, row) in levels.indexed)
            _task(slug, index + 1, boardHash: sortingBoardFingerprint(row)),
        ],
      for (final (slug, count) in [
        ('hanoi', 13),
        ('animal-queue', 20),
        ('kids-sort', 20),
        ('card-solitaire', 20),
      ])
        [for (var level = 1; level <= count; level++) _task(slug, level)],
      for (final (mode, bias) in [('Flood', 56000), ('Same Game', 56100)])
        [
          for (final (index, row)
              in ((modes[mode] as Map)['steps'] as List).indexed)
            _puzzle(
              mode,
              row['params'] as String,
              index + 1,
              index == 0 ? 20261011 : bias + index,
            ),
        ],
      // «Расстановка» (24.12.2026): последним источником — прежние места не двигаются.
      [for (var level = 1; level <= 20; level++) _task('cake-place', level)],
    ];
    final rows = TrailGenerator<TrailRow>(
      idOf: (row) => row['id'] as String,
      identityOf: (row) => canonicalSortingBoard(row)!,
      blockSize: 1,
      allocation: TrailAllocation.roundRobin,
    ).generate(sources, published: published);
    // One task per line makes catalogue additions reviewable.
    final entries = rows.map((row) => '    ${jsonEncode(row)}').join(',\n');
    return '{\n  "version": 1,\n  "steps": [\n$entries\n  ]\n}\n';
  },
);

TrailRow _task(String slug, int level, {String? boardHash}) => {
  'id': 'sorting-native/v1/$slug/$level',
  'slug': slug,
  'level': level,
  'boardSha256': ?boardHash,
};

TrailRow _puzzle(String mode, String params, int level, int seed) => {
  'id': 'sorting-native/v1/$mode/$params#$seed',
  'mode': mode,
  'level': level,
  'params': params,
  'seed': seed,
};
