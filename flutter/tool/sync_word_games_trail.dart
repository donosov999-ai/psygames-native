// ignore: avoid_relative_lib_imports
import '../lib/games/languages/trail/word_game_playlists.dart';
import 'sync_trail_playlist_bundle.dart';

void main(List<String> args) => syncTrailPlaylistBundle(
  args,
  asset: 'assets/levels/word-games-trail.json',
  collect: collectWordGamePlaylists,
  assemble: (playlists, published) =>
      assembleWordGameTrail(playlists, published: published),
);
