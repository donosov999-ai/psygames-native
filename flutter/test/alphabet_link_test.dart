import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/alphabet_link/bank.dart';
import 'package:psygames_flutter/games/alphabet_link/screen.dart';
import 'package:psygames_flutter/games/dots_connect/board.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:psygames_flutter/games/dots_connect/model.dart';

void main() {
  test('linking every equal pair can win with spare cells', () {
    for (final boards in alphabetLinkBanks.values) {
      for (final board in boards) {
        final open = DotsGame(board, requireFullCoverage: false);
        final classic = DotsGame(board);
        for (final entry in board.solution.entries) {
          expect(open.drawPath(entry.key, entry.value), isTrue);
          expect(classic.drawPath(entry.key, entry.value), isTrue);
        }
        expect(open.filledCells, lessThan(board.playableCells));
        expect(open.isWon, isTrue);
        expect(classic.isWon, isFalse);
      }
    }
  });

  test('foreign terminals and diagonal jumps cannot complete a path', () {
    final board = alphabetLinkBanks['en']!.first;
    final game = DotsGame(board, requireFullCoverage: false);
    expect(
      game.drawPath('0', [
        const Cell(0, 0),
        const Cell(1, 1),
        const Cell(0, 2),
      ]),
      isFalse,
    );
    expect(game.drawPath('0', board.solution['1']!), isFalse);
    expect(game.drawPath('0', board.solution['0']!), isTrue);
    final restored = DotsGame.fromCheckpoint(
      board,
      game.checkpoint(),
      requireFullCoverage: false,
    )!;
    expect(restored.drawPath('1', board.solution['1']!), isTrue);
    expect(restored.isWon, isTrue);
    expect(
      restored.canExtend('0', const Cell(1, 0), const Cell(2, 0)),
      isFalse,
    );
  });

  testWidgets('letter paths resume and win without covering the board', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({
      'language': 'en',
      SharedState.levelKey('dots_connect', 'nzt48'): '7',
    });
    await t.runAsync(() => L.load('en'));
    final state = await SharedState.open();
    final level = alphabetLinkBanks['en']!.first;
    final levelKey = SharedState.levelKey('alphabet_link', state.activeProfile);
    final oldKey = SharedState.levelKey('dots_connect', state.activeProfile);

    Future<void> open() async {
      LevelLadder.newScreen();
      await t.pumpWidget(
        MaterialApp(
          theme: appShellTheme(state),
          home: AlphabetLinkScreen(state: state),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('game-start')));
      await t.pumpAndSettle();
    }

    Future<void> draw(List<Cell> path) async {
      final rect = t.getRect(find.byType(DotsBoard));
      final cell = (math.min(rect.width, rect.height) - 8) / level.size;
      final origin =
          rect.center - Offset(cell * level.size / 2, cell * level.size / 2);
      Offset at(Cell coord) =>
          origin + Offset((coord.col + .5) * cell, (coord.row + .5) * cell);
      final gesture = await t.startGesture(at(path.first));
      for (final coord in path.skip(1)) {
        await gesture.moveTo(at(coord));
        await t.pump();
      }
      await gesture.up();
      await t.pumpAndSettle();
    }

    await open();
    expect(find.text('A'), findsNWidgets(2));
    expect(find.text('B'), findsNWidgets(2));
    await draw([const Cell(0, 0), const Cell(1, 0), const Cell(2, 0)]);
    expect(find.text('0/2'), findsOneWidget);
    await draw(level.solution['0']!);
    expect(find.text('1/2'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await open();
    expect(find.text('1/2'), findsOneWidget);
    await draw(level.solution['1']!);
    expect(state.get(levelKey), '2');
    expect(state.get(oldKey), '7');
  });
}
