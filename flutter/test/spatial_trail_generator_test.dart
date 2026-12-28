import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/sync_spatial_trail.dart';
import '../tool/sync_trail_manifest.dart';

void main() {
  final text = File(spatialTrailAsset).readAsStringSync();
  final published = (jsonDecode(text) as List).cast<TrailRow>();
  late TrailRow inventory;

  setUpAll(() {
    final result = Process.runSync('node', [
      'tools/spatial-trail-inventory.mjs',
    ]);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    inventory = jsonDecode(result.stdout as String) as TrailRow;
  });

  TrailRow edit(String track, void Function(List<TrailRow>) change) {
    List<TrailRow> edited(List<TrailRow> queue) {
      if (queue.first['track'] != track) return queue;
      final copy = [
        for (final row in queue) {...row},
      ];
      change(copy);
      return copy;
    }

    return {
      ...inventory,
      'queues': [
        for (final rawQueue in inventory['queues'] as List)
          edited((rawQueue as List).cast<TrailRow>()),
      ],
    };
  }

  test('all published IDs, boards, bands and opening positions reproduce byte for byte', () {
    final fresh = spatialTrailRows(inventory, published: published);
    expect(fresh, hasLength(912));
    expect(fresh.map((row) => row['id']).toSet(), hasLength(912));
    expect(sha256.convert(utf8.encode(jsonEncode(fresh.take(812).toList()))).toString(),
        '02cbfc7beec25767566bb4a98daf3d21659d08aa75623ef356ba8fdbb805967a',
        reason: 'All 812 previously published tasks retain order, boards and bands');
    expect(fresh.take(12).map((row) => row['id']), inventory['opening']);
    expect('${const JsonEncoder.withIndent('  ').convert(fresh)}\n', text);
    expect(spatialTrailRows(inventory).map((row) => row['id']).toSet(),
        fresh.map((row) => row['id']).toSet());
    final rounds = <int, List<TrailRow>>{};
    for (final step in fresh.skip(12)) {
      rounds.putIfAbsent(step['round'] as int, () => []).add(step);
    }
    expect(rounds[1], hasLength(8));
    expect(
      rounds.values.every(
        (rows) =>
            rows.length <= 8 && rows.map((r) => r['band']).toSet().length == 1,
      ),
      isTrue,
    );
    final families = (inventory['families'] as List).cast<List>();
    int family(TrailRow row) => families.indexWhere(
      (group) => group.contains((row['track'] as String).split('/').first),
    );
    for (var index = 13; index < 812; index++) {
      expect(
        family(fresh[index]),
        isNot(family(fresh[index - 1])),
        reason: 'adjacent at $index',
      );
    }
  });

  test('an added fixed puzzle enters once and its ID survives reranking', () {
    const extra = {
      'id': 'tatham/Slide/8x6u#99701',
      'track': 'Slide',
      'route': '/games/puzzles?mode=Slide',
      'level': 28,
      'params': '8x6u',
      'seed': 99701,
      'titleKey': 'puzzlesSlide',
    };
    const id = 'tatham/Slide/8x6u#99701';
    final next = edit('Slide', (rows) => rows.add(extra));
    final generated = spatialTrailRows(next, published: published);
    expect(generated, hasLength(913));
    expect(generated.take(published.length), published);
    expect(generated.where((row) => row['id'] == id), hasLength(1));
    expect(generated.take(12), published.take(12));
    final shifted = edit(
      'Slide',
      (rows) => rows.insert(0, {...extra, 'level': 1}),
    );
    final reranked = spatialTrailRows(shifted, published: generated);
    expect(reranked.singleWhere((row) => row['id'] == id)['level'], 1);
    expect(
      () => spatialTrailRows(inventory, published: generated),
      throwsStateError,
    );
  });

  test('the shared generator rejects changed boards and rotation levels under an old ID', () {
    final changedBoard = edit('Slide', (rows) => rows.first['seed'] = 999);
    final changedRules = edit(
      'mental-rotation/rotation',
      (rows) => rows.first['level'] = 2,
    );
    for (final changed in [changedBoard, changedRules]) {
      expect(
        () => spatialTrailRows(changed, published: published),
        throwsStateError,
      );
    }
  });
}
