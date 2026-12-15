import 'dart:convert';

// ignore: avoid_relative_lib_imports
import '../lib/games/memory_palace/model.dart';
// ignore: avoid_relative_lib_imports
import '../lib/games/faces_names/model.dart';
import 'sync_trail_manifest.dart';

const sources = {
  'faces-names': facesNamesLevels,
  'memory-palace': memoryPalaceLevels,
};

const hub = 'mnemonics';

Map<String, Object> buildTrail(
  Map<String, int> levels,
  List<Map<String, Object?>> published,
) => numberedTrail(
  levels: levels,
  routes: const {
    'faces-names': '/games/faces-names',
    'memory-palace': '/games/memory-palace',
  },
  published: published,
);

void main(List<String> args) => syncTrailManifest(
  args,
  asset: 'lib/games/mnemonics_trail/catalog.json',
  render: (published) =>
      '${const JsonEncoder.withIndent('  ').convert(buildTrail(sources, published))}\n',
);
