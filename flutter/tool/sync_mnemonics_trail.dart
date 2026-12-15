import 'dart:convert';
import 'dart:io';

// ignore: avoid_relative_lib_imports
import '../lib/games/memory_palace/model.dart';
// ignore: avoid_relative_lib_imports
import '../lib/games/faces_names/model.dart';

const sources = {
  'faces-names': facesNamesLevels,
  'memory-palace': memoryPalaceLevels,
};

const hub = 'mnemonics';

Map<String, Object> buildTrail(
  Map<String, int> levels,
  List<Map<String, Object?>> published,
) {
  final steps = <String, Map<String, Object>>{};
  if (levels.keys.toSet().difference(sources.keys.toSet()).isNotEmpty ||
      !levels.keys.toSet().containsAll(sources.keys)) {
    throw StateError('Unsupported route set');
  }
  final max = levels.values.reduce((a, b) => a > b ? a : b);
  for (var level = 1; level <= max; level++) {
    for (final entry in levels.entries) {
      final game = entry.key;
      if (entry.value < 1) throw StateError('Empty source: $game');
      if (level > entry.value) continue;
      final id = '$game/regular/l$level';
      steps[id] = {
        'id': id,
        'route':
            '/games/$game${game == 'phoneme-pairs' ? '?targetLang=en' : ''}',
        'gameLevel': level,
      };
    }
  }
  final ordered = <Map<String, Object>>[];
  for (final old in published) {
    final id = old['id'];
    final next = steps.remove(id);
    if (next == null ||
        old.length != next.length ||
        next.entries.any((field) => old[field.key] != field.value)) {
      throw StateError('Missing, duplicated or changed published task: $id');
    }
    ordered.add(next);
  }
  return {
    'version': 1,
    'steps': [...ordered, ...steps.values],
  };
}

void main(List<String> args) {
  try {
    if (args.length != 1 || !['--write', '--check'].contains(args.single)) {
      throw ArgumentError('Expected --write or --check');
    }
    final file = File.fromUri(
      Platform.script.resolve('../lib/games/mnemonics_trail/catalog.json'),
    );
    final current = file.existsSync() ? file.readAsStringSync() : null;
    final previous = current == null
        ? const <Map<String, Object?>>[]
        : (jsonDecode(current)['steps'] as List).cast<Map<String, Object?>>();
    final rendered =
        '${const JsonEncoder.withIndent('  ').convert(buildTrail(sources, previous))}\n';
    if (rendered == current) return;
    if (args.single == '--check') throw StateError('Run with --write');
    File('${file.path}.tmp').writeAsStringSync(rendered, flush: true);
    File('${file.path}.tmp').renameSync(file.path);
  } catch (error) {
    stderr.writeln(error);
    exitCode = 1;
  }
}
