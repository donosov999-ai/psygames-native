import 'dart:convert';
import 'dart:io';

// ignore: avoid_relative_lib_imports
import '../lib/shell/trail/generator.dart';

typedef TrailRow = Map<String, Object?>;

void syncTrailManifest(
  List<String> args, {
  required String asset,
  required String Function(List<TrailRow>) render,
  String? listKey = 'steps',
}) {
  if (args.length != 1 || !['--write', '--check'].contains(args.single)) {
    stderr.writeln(
      'Usage: dart tool/${Platform.script.pathSegments.last} --write|--check',
    );
    exitCode = 64;
    return;
  }
  try {
    final file = File.fromUri(Platform.script.resolve('../$asset'));
    final previous = file.existsSync() ? file.readAsStringSync() : null;
    final List<TrailRow> published;
    if (previous == null) {
      published = const [];
    } else {
      final manifest = jsonDecode(previous);
      if (listKey == null && manifest is List) {
        published = manifest.cast<TrailRow>();
      } else if (manifest is! Map ||
          manifest['version'] != 1 ||
          manifest[listKey] is! List) {
        throw const FormatException('Unknown trail manifest version');
      } else {
        published = (manifest[listKey] as List).cast<TrailRow>();
      }
    }
    final next = render(published);
    if (next == previous) return;
    if (args.single == '--check') {
      throw StateError('Stale $asset: run with --write');
    }
    final temporary = File('${file.path}.tmp');
    temporary.writeAsStringSync(next, flush: true);
    temporary.renameSync(file.path);
  } catch (error) {
    stderr.writeln(error);
    exitCode = 1;
  }
}

/// Adapter for model-defined levels with no custom opening or fixed deal.
Map<String, Object> numberedTrail({
  required Map<String, int> levels,
  required Map<String, String> routes,
  required List<TrailRow> published,
}) {
  if (routes.length != levels.length ||
      !routes.keys.every(levels.containsKey)) {
    throw StateError('Unsupported route set');
  }
  final sources = [
    for (final entry in routes.entries)
      [
        for (var level = 1; level <= levels[entry.key]!; level++)
          {
            'id': '${entry.key}/regular/l$level',
            'route': entry.value,
            'gameLevel': level,
          },
      ],
  ];
  if (sources.any((queue) => queue.isEmpty)) {
    throw StateError('Empty trail source');
  }
  return {
    'version': 1,
    'steps': generateRoundRobinTrailRows(
      sources: sources,
      published: published,
    ),
  };
}
