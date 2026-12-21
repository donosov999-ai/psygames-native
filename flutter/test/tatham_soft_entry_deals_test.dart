import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/soft_entry.dart';

import 'support/soft_entry_players.dart';

/// ДВИЖКОВАЯ ПРОВЕРКА РАЗДАЧ МЯГКОГО ВХОДА (вторая партия).
///
/// Каждая закреплённая раздача practice/scored проходится игроком на
/// связанной библиотеке: игрок сам выводит ходы из кадров и доводит партию
/// до победы настоящим вводом движка. Упавшее зерно меняется здесь, а не в
/// прода — каталог и матрица (`tatham_soft_entry_matrix_test`) правятся парой.
void main() {
  final library = File('build/tatham/${TathamEngine.libraryName}').absolute;
  final enabled = const bool.fromEnvironment('PSYGAMES_RUN_TATHAM_SOFT_ENTRY');
  const modes = [
    'Pegs', 'Signpost', 'Inertia', 'Mines', 'Mosaic', 'Pattern', 'Range',
    'Magnets', 'Palisade', 'Light Up', 'Tents', 'Rectangles', 'Guess',
    'Dominosa', 'Map', 'Flood', 'Same Game',
  ];

  late TathamEngine oracle;
  setUpAll(() {
    if (!enabled) return;
    expect(
      library.existsSync(),
      isTrue,
      reason: 'run flutter/tool/build_tatham.sh first',
    );
    oracle = TathamEngine.open(library.path);
  });

  for (final mode in modes) {
    test('$mode: practice and scored deals are winnable by real moves', () {
      if (!enabled) markTestSkipped('engine probe disabled');
      final plan = tathamSoftEntry(mode)!;
      final player = softEntryPlayer(mode);
      final index = oracle.indexOf(mode);
      for (final phase in plan.phases.skip(1)) {
        final script = player.moves(oracle, phase.params, phase.seed!);
        expect(
          script.taps.length + script.arrows.length,
          isNonZero,
          reason: '$mode ${phase.params}: player found no moves',
        );
        // Повтор на движке: каждый ход — тот же ввод, что на экране.
        expect(oracle.start(index, phase.params, phase.seed!), isTrue);
        for (final tap in script.taps) {
          if (oracle.status == 1) break;
          for (var i = 0; i < tap.taps; i++) {
            if (tap.to case final to?) {
              // «Прямоугольники» принимают рамку только при ДВУХ событиях
              // протяжки (ui->dragged): жест идёт через середину.
              final mid = (tap.at + to) / 2;
              oracle.pointer(tap.at.dx.round(), tap.at.dy.round(), 0);
              oracle.pointer(mid.dx.round(), mid.dy.round(), 1);
              oracle.pointer(to.dx.round(), to.dy.round(), 1);
              oracle.pointer(to.dx.round(), to.dy.round(), 2);
            } else {
              oracle.tap(
                tap.at.dx.round(),
                tap.at.dy.round(),
                right: tap.secondary,
              );
            }
            if (tap.digit case final digit?) {
              oracle.key('0'.codeUnitAt(0) + digit);
            }
          }
        }
        for (final arrow in script.arrows) {
          if (oracle.status == 1) break;
          switch (arrow) {
            case 'cursor-up':
              oracle.cursor(0);
            case 'cursor-down':
              oracle.cursor(1);
            case 'cursor-left':
              oracle.cursor(2);
            case 'cursor-right':
              oracle.cursor(3);
            case 'cursor-up-left':
              oracle.diagonal('7');
            case 'cursor-up-right':
              oracle.diagonal('9');
            case 'cursor-down-left':
              oracle.diagonal('1');
            case 'cursor-down-right':
              oracle.diagonal('3');
          }
        }
        expect(
          oracle.status,
          1,
          reason: '$mode ${phase.params}#${phase.seed}: moves must win',
        );
      }
    }, skip: !enabled);
  }
}
