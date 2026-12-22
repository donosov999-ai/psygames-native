// ignore: avoid_relative_lib_imports
import '../lib/games/search_trail/plan.dart';
import 'sync_trail_playlist_bundle.dart';

void main(List<String> args) => syncTrailPlaylistBundle(
  args,
  asset: trailAsset,
  collect: collectSearchPlaylists,
  assemble: (playlists, published) =>
      assembleSearchTrail(playlists, published: published),
);
