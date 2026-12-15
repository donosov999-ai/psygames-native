import 'dart:io';

// ignore: avoid_relative_lib_imports
import '../lib/games/counting_trail/plan.dart';

void main(List<String> args) {
  if (args.length != 1 || !['--write', '--check'].contains(args.single)) {
    stderr.writeln('Usage: dart tool/sync_counting_trail.dart --write|--check');
    exitCode = 64;
    return;
  }
  final output = File.fromUri(Platform.script.resolve('../$trailAsset'));
  try {
    final previous = output.existsSync() ? output.readAsStringSync() : null;
    final rows = previous == null
        ? const <Map<String, Object?>>[]
        : decodeTrailRows(previous);
    final next = generateTrail(published: rows);
    if (next == previous) return;
    if (args.single == '--check') {
      throw StateError('Stale trail: run with --write');
    }
    final temporary = File('${output.path}.tmp');
    temporary.writeAsStringSync(next);
    temporary.renameSync(output.path);
  } catch (error) {
    stderr.writeln(error);
    exitCode = 1;
  }
}
