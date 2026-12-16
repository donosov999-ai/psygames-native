// ignore: avoid_relative_lib_imports
import '../lib/games/chess_trail/puzzles.dart';
import 'sync_trail_manifest.dart';

void main(List<String> args) => syncTrailManifest(
  args,
  asset: chessPuzzleTrailAsset,
  render: (published) => generateChessPuzzleTrail(published: published),
);
