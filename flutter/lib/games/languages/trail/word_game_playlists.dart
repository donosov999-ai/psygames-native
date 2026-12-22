import 'dart:convert';

import '../../../shell/trail/generator.dart';
import '../../../shell/trail/playlists.dart';
import '../../phonemic_fluency/model.dart' show phonemicDurations;
import '../../story_recall/model.dart' show storyMaxLevel;

/// Authored companion games of the Words hub. Language-specific lessons have
/// their own content bank and are not changed by this migration.
TrailPlaylists collectWordGamePlaylists() => TrailPlaylists(
  idField: 'id',
  sources: {
    'phonemic-fluency': [
      for (final (index, duration) in phonemicDurations.indexed)
        {
          'id': 'phonemic-fluency/letter/${duration}s',
          'route': '/games/phonemic-fluency?pfMode=letter&duration=$duration',
          'gameLevel': index + 1,
        },
    ],
    'story-recall': [
      for (var level = 1; level <= storyMaxLevel; level++)
        {
          'id': 'story-recall/standard/l$level',
          'route': '/games/story-recall',
          'gameLevel': level,
        },
    ],
  },
);

String assembleWordGameTrail(
  TrailPlaylists playlists, {
  List<PlaylistRow> published = const [],
}) {
  if (playlists.idField != 'id' || playlists.opening.isNotEmpty) {
    throw const FormatException('Not a Words companion playlist bundle');
  }
  final steps = generateRoundRobinTrailRows(
    published: published,
    sources: playlists.sources.values.toList(),
    idField: playlists.idField,
  );
  return '${const JsonEncoder.withIndent('  ').convert({'version': 1, 'steps': steps})}\n';
}
