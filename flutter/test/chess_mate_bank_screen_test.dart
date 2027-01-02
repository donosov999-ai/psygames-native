import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/chess_mate_bank/mate_attempt.dart';
import 'package:psygames_flutter/games/chess_mate_bank/positions.dart';
import 'package:psygames_flutter/games/chess_mate_bank/screen.dart';
import 'package:psygames_flutter/games/find_move/corpus.dart';
import 'package:psygames_flutter/games/find_move/screen.dart';
import 'package:psygames_flutter/games/scholars_mate/deck.dart';
import 'package:psygames_flutter/games/scholars_mate/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String id) => find.byKey(Key(id));

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.tap(target.hitTestable());
  await tester.pump();
}

Future<void> move(WidgetTester tester, String uci) async {
  for (final square in [uci.substring(0, 2), uci.substring(2, 4)]) {
    final index = scholarsSquareIndex(square, whiteBottom: true);
    await tap(tester, key('mate-bank-square-$index'));
  }
}

Future<void> solvePosition(WidgetTester tester, MatePosition position) async {
  final attempt = MateAttempt(position);
  var tree = position.tree;
  for (var i = 0; i < position.moves; i++) {
    final uci = tree.keys.first;
    final next = tree[uci]! as MateTree;
    final result = attempt.play(uci);
    await move(tester, uci);
    if (result == MateMove.solved) {
      expect(key('mate-bank-next'), findsOneWidget);
      return;
    }
    expect(result, MateMove.continued);
    expect(key('mate-bank-next'), findsNothing);
    tree = next[attempt.lastMove]! as MateTree;
  }
  fail('Position did not reach checkmate');
}

void main() {
  setUp(() async {
    await L.load('ru');
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Детский мат: открыть практику, ошибиться, поставить мат', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(624, 1360);
    addTearDown(tester.view.reset);
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    final corpus = ScholarsCorpus.fromJson(
      jsonDecode(File('assets/scholars_mate/puzzles.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ScholarsMateScreen(state: state, corpus: corpus),
      ),
    );
    await tester.pumpAndSettle();
    final before = await store.readInt('scholars_mate.level');
    await tap(tester, key('sm-mate-bank'));
    await tester.pumpAndSettle();
    expect(find.byType(MateBankScreen), findsOneWidget);
    final board = key('mate-bank-square-0');
    final beforeMove = tester.getRect(board);
    await move(tester, 'b4b5');
    expect(key('mate-bank-next'), findsNothing);
    await tester.pump(const Duration(milliseconds: 700));
    await move(tester, 'b4b8');
    expect(key('mate-bank-next'), findsOneWidget);
    expect(tester.getRect(board), beforeMove);
    await tap(tester, key('mate-bank-next'));
    expect(key('mate-bank-next'), findsNothing);
    for (final position in beginnerMates.skip(1)) {
      await solvePosition(tester, position);
      await tap(tester, key('mate-bank-next'));
    }
    await tester.pumpAndSettle();
    expect(find.byType(MateBankScreen), findsNothing);
    expect(key('sm-mate-bank'), findsOneWidget);
    expect(await store.readInt('scholars_mate.level'), before);
    expect(await store.readStars('scholars_mate'), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Найди ход: весь банк в тёмной Авроре с зачётом только за мат', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(804, 1748);
    tester.view.padding = const FakeViewPadding(top: 60, bottom: 34);
    addTearDown(tester.view.reset);
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    final corpus = FindMoveCorpus.parse(
      File('assets/find_move/puzzles.json').readAsStringSync(),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: appShellTheme(
          state,
          brightness: Brightness.dark,
          templateOverride: UiTemplate.aurora,
        ),
        home: FindMoveScreen(state: state, corpus: corpus),
      ),
    );
    await tester.pumpAndSettle();
    final before = await store.readInt('find_move.level');
    await tap(tester, key('fm-mate-bank'));
    await tester.pumpAndSettle();
    final picked = tester.widget<MateBankScreen>(find.byType(MateBankScreen));
    expect(picked.bank, MateBank.advanced);

    expect(key('game-bar-aurora'), findsOneWidget);
    for (final position in advancedMates) {
      await solvePosition(tester, position);
      await tap(tester, key('mate-bank-next'));
    }
    await tester.pumpAndSettle();
    expect(find.byType(MateBankScreen), findsNothing);
    expect(key('fm-mate-bank'), findsOneWidget);
    expect(await store.readInt('find_move.level'), before);
    expect(await store.readStars('find_move'), isEmpty);
    expect(tester.takeException(), isNull);
  });
}
