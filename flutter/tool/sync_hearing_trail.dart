import 'dart:convert';

// ignore: avoid_relative_lib_imports
import '../lib/games/chinese_tones/model.dart';
// ignore: avoid_relative_lib_imports
import '../lib/games/dictation/levels.dart';
// ignore: avoid_relative_lib_imports
import '../lib/games/phoneme_pairs/model.dart';
// ignore: avoid_relative_lib_imports
import '../lib/games/pseudoword_echo/model.dart';
// ignore: avoid_relative_lib_imports
import '../lib/games/rhythm_pitch/core.dart';
import 'sync_trail_manifest.dart';

const sources = {
  'phoneme-pairs': phonemePairsLevels,
  'rhythm-pitch': rhythmPitchLevels,
  'chinese-tones': chineseTonesLevels,
  'pseudoword-echo': pseudowordEchoLevels,
  'dictation': dictationLevels,
};

const hub = 'hearing';

Map<String, Object> buildTrail(
  Map<String, int> levels,
  List<Map<String, Object?>> published,
) => numberedTrail(
  levels: levels,
  routes: const {
    'phoneme-pairs': '/games/phoneme-pairs?targetLang=en',
    'rhythm-pitch': '/games/rhythm-pitch',
    'chinese-tones': '/games/chinese-tones',
    'pseudoword-echo': '/games/pseudoword-echo?targetLang=en',
    'dictation': '/games/dictation?targetLang=en',
  },
  published: published,
);

void main(List<String> args) => syncTrailManifest(
  args,
  asset: 'lib/games/hearing_trail/catalog.json',
  render: (published) =>
      '${const JsonEncoder.withIndent('  ').convert(buildTrail(sources, published))}\n',
);
