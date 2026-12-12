import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/setup_examples.dart';
import 'package:psygames_flutter/games/puzzles/size_ladder.dart';

// Rebuild with the canonical host bridge built by tool/build_tatham.sh:
// flutter test --dart-define=PSYGAMES_REBUILD_PUZZLE_EXAMPLES=true
//   test/puzzles_setup_preview_assets_test.dart
const _rebuild = bool.fromEnvironment('PSYGAMES_REBUILD_PUZZLE_EXAMPLES');
// Optional comma-separated names restrict regeneration to changed modes.
const _rebuildMode = String.fromEnvironment('PSYGAMES_REBUILD_PUZZLE_MODE');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('every Tatham ladder step has an unsolved native example frame', () async {
    final engine = TathamEngine.open(
      'build/tatham/${TathamEngine.libraryName}',
    );
    // Load the checked-in mode file even when regenerating before Flutter
    // has packaged the new preview directory.
    await PuzzleModes.load(bundle: _DiskBundle());
    final rebuildModes = _rebuildMode.split(',')
        .map((mode) => mode.trim())
        .where((mode) => mode.isNotEmpty)
        .toSet();
    var steps = 0;
    var size = 0;
    if (_rebuild) {
      expect(rebuildModes.difference(PuzzleModes.all.keys.toSet()), isEmpty);
      Directory(PuzzleSetupExamples.directory).createSync(recursive: true);
    }
    for (final entry in PuzzleModes.all.entries) {
      final mode = entry.value;
      final index = engine.indexOf(mode.engineName);
      expect(index, greaterThanOrEqualTo(0), reason: entry.key);
      final ladder = [
        ...resolveSteps(mode, engine, index),
        ...puzzleSizeLadder(mode.engineName),
      ];
      final path = PuzzleSetupExamples.asset(entry.key);
      if (_rebuild && (rebuildModes.isEmpty || rebuildModes.contains(entry.key))) {
        final boards = <String, List<Object>>{};
        List<List<int>>? palette;
        var seed = 0x134e3400 + index * 64;
        for (final step in ladder) {
          if (boards.containsKey(step.previewKey)) continue;
          expect(engine.start(index, step.params, step.seed ?? ++seed), isTrue);
          expect(engine.status, 0, reason: '${entry.key}: ${step.params}');
          final lines = engine.draw();
          expect(PuzzleFrame.parse(lines).unknown, isEmpty);
          final p = engine.colours;
          if (palette != null) expect(p, palette, reason: entry.key);
          palette = p;
          boards[step.previewKey] = [
            engine.size.w,
            engine.size.h,
            lines.join('\n'),
          ];
        }
        File(path).writeAsBytesSync(
          gzip.encode(
            utf8.encode(
              jsonEncode({'version': 1, 'palette': palette!, 'boards': boards}),
            ),
          ),
        );
      }
      final bytes = File(path).readAsBytesSync();
      final examples = PuzzleSetupExamples.decode(bytes);
      expect(examples.palette, isNotEmpty, reason: entry.key);
      for (final step in ladder) {
        final board = examples.forParams(step.previewKey);
        final label = '${entry.key}: ${step.previewKey}';
        expect(board, isNotNull, reason: label);
        expect(board!.frame.ops, isNotEmpty, reason: label);
        expect(board.frame.unknown, isEmpty, reason: label);
        expect(board.size.w, greaterThan(0), reason: label);
        expect(board.size.h, greaterThan(0), reason: label);
        steps++;
      }
      size += bytes.length;
    }
    expect(PuzzleModes.all.length, 42);
    expect(
      size,
      lessThan(1500000),
      reason: 'setup examples are bundled offline',
    );
    // Useful when regenerating the catalogue; no assets or receipts are sent.
    // ignore: avoid_print
    print(
      'Tatham examples: ${PuzzleModes.all.length} modes, $steps steps, $size compressed bytes',
    );
  }, timeout: const Timeout(Duration(minutes: 5)));
}

class _DiskBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(await File(key).readAsBytes());
}
