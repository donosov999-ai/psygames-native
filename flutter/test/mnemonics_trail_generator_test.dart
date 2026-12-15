import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/sync_mnemonics_trail.dart' as generator;

void main() {
  final file = File('lib/games/mnemonics_trail/catalog.json');
  final published = (jsonDecode(file.readAsStringSync())['steps'] as List)
      .cast<Map<String, Object?>>();

  test('checked map is deterministic and keeps its published prefix', () {
    final result = generator.buildTrail(generator.sources, published);
    expect(result, jsonDecode(file.readAsStringSync()));
    expect(generator.buildTrail(generator.sources, published), result);
  });

  test('a new ordinary level appears exactly once at the end', () {
    final game = generator.sources.keys.first;
    final level = generator.sources[game]! + 1;
    final updated = {...generator.sources, game: level};
    final steps = generator.buildTrail(updated, published)['steps'] as List;
    expect(steps.take(published.length), published);
    expect(steps.skip(published.length).map((step) => step['id']), [
      '$game/regular/l$level',
    ]);
  });

  test('rejects duplicates, removed tasks and changed routes', () {
    final game = generator.sources.keys.first;
    expect(
      () => generator.buildTrail(generator.sources, [
        ...published,
        published.first,
      ]),
      throwsStateError,
    );
    expect(
      () => generator.buildTrail({...generator.sources, game: 1}, published),
      throwsStateError,
    );
    expect(
      () => generator.buildTrail(generator.sources, [
        {...published.first, 'route': '/games/unknown'},
        ...published.skip(1),
      ]),
      throwsStateError,
    );
  });
}
