import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/slide_fixed_boards.dart';
import 'package:psygames_flutter/games/puzzles/solution_playback.dart';

/// «Показать решение» обязано показать РЕШЁННУЮ доску: до 25.12.2026 «Клоцки», «Инерция»
/// и «Заливка» останавливались на подсветке первого хода.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final lib = '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}';

  setUpAll(() async {
    if (!File(lib).existsSync()) {
      final built = Process.runSync('bash', ['tool/build_tatham.sh']);
      if (!File(lib).existsSync()) fail('движок не собран\n${built.stdout}\n${built.stderr}');
    }
    await PuzzleModes.load();
  });

  for (final name in solutionPathModes) {
    test('$name: путь решения доходит до победы на ступенях лестницы', () {
      final engine = TathamEngine.open(lib);
      final game = engine.indexOf(name);
      final mode = PuzzleModes.all.values.firstWhere((m) => m.engineName == name);
      final steps = resolveSteps(mode, engine, game);
      expect(steps, isNotEmpty);
      for (final (i, step) in steps.indexed) {
        final seed = step.seed ?? 20261225;
        final baked = name == 'Slide' ? authoredSlideSnapshot(step.params, seed) : null;
        expect(baked != null ? engine.restoreGame(game, baked) : engine.start(game, step.params, seed),
            isTrue, reason: '$name ${i + 1}');
        final before = engine.draw();
        expect(engine.solve(), isTrue, reason: '$name ${i + 1}');
        final frames = playSolutionPath(engine, name);
        expect(engine.status, 1, reason: '$name ${i + 1}: доска не решена');
        expect(frames.last, isNot(before));
        if (name == 'Slide') {
          final size = engine.size;
          for (final frame in frames) {
            expect(SlideArt.parse(PuzzleFrame.parse(frame), size), isNotNull,
                reason: 'ящики пропали с рисунка: ступень ${i + 1}');
          }
        }
      }
    });
  }

  test('остальные игры ходами не доигрываются', () {
    final engine = TathamEngine.open(lib);
    expect(engine.start(engine.indexOf('Unruly'), '6x6dt', 7), isTrue);
    expect(engine.solve(), isTrue);
    final solved = engine.draw();
    expect(playSolutionPath(engine, 'Unruly'), isEmpty);
    expect(engine.draw(), solved);
  });

  test('показ занимает секунды при любой длине', () {
    expect(solutionStepPause(8).inMilliseconds, 400);
    expect(solutionStepPause(158).inMilliseconds * 158, lessThan(16000));
  });
}
