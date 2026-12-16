import 'dart:convert';

// ignore: avoid_relative_lib_imports
import '../lib/games/phonemic_fluency/model.dart' show phonemicDurations;
// ignore: avoid_relative_lib_imports
import '../lib/games/story_recall/model.dart' show storyMaxLevel;
// ignore: avoid_relative_lib_imports
import '../lib/shell/trail/generator.dart' show generateRoundRobinTrailRows;
import 'sync_trail_manifest.dart';

void main(List<String> args) => syncTrailManifest(
  args,
  asset: 'assets/levels/word-games-trail.json',
  render: (published) {
    final steps = generateRoundRobinTrailRows(
      published: published,
      sources: [
        [
          for (final (index, duration) in phonemicDurations.indexed)
            {
              'id': 'phonemic-fluency/letter/${duration}s',
              'route':
                  '/games/phonemic-fluency?pfMode=letter&duration=$duration',
              'gameLevel': index + 1,
            },
        ],
        [
          for (var level = 1; level <= storyMaxLevel; level++)
            {
              'id': 'story-recall/standard/l$level',
              'route': '/games/story-recall',
              'gameLevel': level,
            },
        ],
      ],
    );
    return '${const JsonEncoder.withIndent('  ').convert({'version': 1, 'steps': steps})}\n';
  },
);
