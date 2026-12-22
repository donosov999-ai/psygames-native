import 'dart:io';

// ignore: avoid_relative_lib_imports
import '../lib/games/languages/trail/word_game_playlists.dart';
// ignore: avoid_relative_lib_imports
import '../lib/games/search_trail/plan.dart';

void main(List<String> args) {
  if (args.length != 1 || !const {'search', 'words'}.contains(args.single)) {
    stderr.writeln(
      'Usage: dart tool/collect_trail_playlists.dart search|words',
    );
    exitCode = 64;
    return;
  }
  final playlists = args.single == 'search'
      ? collectSearchPlaylists()
      : collectWordGamePlaylists();
  stdout.write(playlists.encode());
}
