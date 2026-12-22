import 'dart:io';

// ignore: avoid_relative_lib_imports
import '../lib/shell/trail/playlists.dart';
import 'sync_trail_manifest.dart';

/// Keep --check/--write for CI, and allow running the map assembler alone
/// against the exported output of the separate game playlist collector.
void syncTrailPlaylistBundle(
  List<String> args, {
  required String asset,
  required TrailPlaylists Function() collect,
  required String Function(TrailPlaylists, List<TrailRow>) assemble,
}) {
  if (args.length != 1 && (args.length != 3 || args[1] != '--from-playlists')) {
    stderr.writeln(
      'Usage: dart tool/${Platform.script.pathSegments.last} '
      '--write|--check [--from-playlists FILE]',
    );
    exitCode = 64;
    return;
  }
  if (args.length == 3 && args.first != '--check') {
    stderr.writeln(
      'Exported playlists can only be used with --check. '
      'Use --write with the trusted game sources to update the bundled map.',
    );
    exitCode = 64;
    return;
  }
  syncTrailManifest(
    [args.first],
    asset: asset,
    render: (published) => assemble(
      args.length == 1
          ? collect()
          : TrailPlaylists.decode(File(args[2]).readAsStringSync()),
      published,
    ),
  );
}
