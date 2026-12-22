import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/languages/trail/word_game_playlists.dart';
import 'package:psygames_flutter/games/search_trail/plan.dart';
import 'package:psygames_flutter/shell/trail/playlists.dart';

List<PlaylistRow> _rows(String raw) =>
    (jsonDecode(raw)['steps'] as List).cast<PlaylistRow>();

void main() {
  test(
    'Search assembler accepts the exported playlist without touching the map',
    () {
      final map = File(trailAsset).readAsStringSync();
      final artefact = collectSearchPlaylists().encode();
      final received = TrailPlaylists.decode(artefact);
      expect(received.encode(), artefact);
      expect(received.sources['/games/schulte'], hasLength(20));
      expect(assembleSearchTrail(received, published: _rows(map)), map);
    },
  );

  test('Words: one added game task changes only the future map, once', () {
    final map = File('assets/levels/word-games-trail.json').readAsStringSync();
    final published = _rows(map);
    final source = collectWordGamePlaylists();
    expect(
      assembleWordGameTrail(
        TrailPlaylists.decode(source.encode()),
        published: published,
      ),
      map,
    );
    final story = source.sources['story-recall']!;
    final level = (story.last['gameLevel'] as int) + 1;
    final newTask = <String, Object?>{
      'id': 'story-recall/standard/l$level',
      'route': '/games/story-recall',
      'gameLevel': level,
    };
    final expanded = TrailPlaylists(
      idField: source.idField,
      sources: {
        ...source.sources,
        'story-recall': [...story, newTask],
      },
    );
    final fromCollector = TrailPlaylists.decode(expanded.encode());
    final next = _rows(
      assembleWordGameTrail(fromCollector, published: published),
    );
    expect(next, [...published, newTask]);
    expect(_rows(assembleWordGameTrail(fromCollector, published: next)), next);
    expect(collectSearchPlaylists().encode(), isNot(contains(newTask['id'])));
  });

  test('collector rejects duplicate IDs before a map is built', () {
    final source = collectWordGamePlaylists();
    final rows = source.sources['story-recall']!;
    expect(
      () => TrailPlaylists(
        idField: 'id',
        sources: {
          ...source.sources,
          'story-recall': [...rows, rows.first],
        },
      ),
      throwsStateError,
    );
  });
}
