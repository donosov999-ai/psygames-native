// ЯПОНСКИЙ КРОССВОРД: ОТКЛИК НА ХОД — стандартный шаг каркаса (решение Дениса 07.12.2026).
// Верная клетка → зелёная галочка (`answer-feedback-center-good`), неверная → красный крестик (`answer-feedback-center-bad`).
// До правки любой принятый движком ход давал зелёную, в том числе неверная клетка.
// Мутация: `_moveRight` возвращает `accepted` → краснеет «неверный ход даёт красную».
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/mistakes.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/restart_scope.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final library = 'build/tatham/${TathamEngine.libraryName}';
  if (!File(library).existsSync()) {
    test('needs the host Tatham engine (tool/build_tatham.sh)', () {}, skip: 'native test library was not built');
    return;
  }
  setUpAll(() async {
    await L.load('ru');
    await PuzzleModes.load();
  });

  testWidgets('верный ход — зелёная отметка, неверный — красная', (t) async {
    SharedPreferences.setMockInitialValues({'psygames_active_profile': 'p'});
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    GamePreset.clear();
    final state = await SharedState.open();
    LevelLadder.newScreen();
    await t.pumpWidget(MaterialApp(
      home: RestartScope(builder: (_) => PuzzlesScreen(state: state, mode: 'Pattern', seed: 20261207, libraryPath: library)),
    ));
    await t.runAsync(() async {
      for (var i = 0; i < 80 && find.byKey(const Key('board')).evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 35));
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    final engine = PuzzlesScreen.debugEngine!;
    final solution = patternCells(solvedFrame(engine)!);
    final rect = t.getRect(find.byKey(const Key('board')));
    var good = 0, bad = 0;
    for (var yi = 0; yi < 10 && (good == 0 || bad == 0); yi++) {
      for (var xi = 0; xi < 10 && (good == 0 || bad == 0); xi++) {
        final before = mistakeCount(engine.draw(), solution);
        final pos = engine.statePos;
        await t.tapAt(rect.topLeft + Offset(rect.width * (.45 + .05 * xi), rect.height * (.45 + .05 * yi)));
        await t.pump();
        if (engine.statePos == pos) continue;
        final wrong = mistakeCount(engine.draw(), solution) > before;
        if (wrong) {
          expect(find.byKey(const Key('answer-feedback-center-bad')), findsOneWidget, reason: 'неверный ход даёт красный крестик');
          expect(find.byKey(const Key('answer-feedback-center-good')), findsNothing);
          bad++;
        } else {
          expect(find.byKey(const Key('answer-feedback-center-bad')), findsNothing, reason: 'верный ход без крестика');
          expect(find.byKey(const Key('answer-feedback-center-good')), findsOneWidget, reason: 'верный ход даёт зелёную галочку');
          good++;
        }
        await t.pump(const Duration(seconds: 2));
      }
    }
    expect(good, greaterThan(0), reason: 'нашёлся хотя бы один верный ход');
    expect(bad, greaterThan(0), reason: 'нашёлся хотя бы один неверный ход');
    await t.pumpWidget(const SizedBox());
  });
}
