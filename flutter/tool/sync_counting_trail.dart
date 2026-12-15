// ignore: avoid_relative_lib_imports
import '../lib/games/counting_trail/plan.dart';
import 'sync_trail_manifest.dart';

void main(List<String> args) => syncTrailManifest(
  args,
  asset: trailAsset,
  render: (published) => generateTrail(published: published),
);
