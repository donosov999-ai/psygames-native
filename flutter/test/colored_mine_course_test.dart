import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/bank.dart';
import 'package:psygames_flutter/games/diogen/colored_mines/board.dart';
import 'package:psygames_flutter/games/diogen/colored_mines/deals.dart';
import 'package:psygames_flutter/games/diogen/game.dart';
import 'package:psygames_flutter/games/diogen/screen.dart';
import 'package:psygames_flutter/games/matchstick_math/model.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const answers = [
  '0000000002100021',
  '0000000200210001',
  '0000001002200001',
  '0000002210000010',
  '0010020000002001',
  '1000000012200002002010000',
  '0002000002100022000100010',
  '1002000000000012100000022',
  '1010000000000012220020000',
  '0122000000020100001000020',
  '2200000102020101000000000',
  '020211001001000000001000002000200002',
  '000000000200002110220000010100210000',
  '000100000000100200002220010010002010',
  '000000000200102210200000000000201011',
  '000020210010000120102000000020000001',
  '202210000000000000000101100100220000',
  '000000202020112010201000000000001000',
  '120000020200010000001010002200010000',
  '000000120001000020201100002000001200',
];
List<int> answer(int level) =>
    answers[level - 1].split('').map(int.parse).toList();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the fixed 22-match rule has one canonical four-digit answer', () {
    final matches = [
      for (var value = 1000; value <= 3999; value++)
        if (solvesTwentyTwo(value)) value,
    ];
    expect(matches, [2003]);
    expect(solvesTwentyTwo(999), isFalse);
    expect(solvesTwentyTwo(2390), isFalse);
  });

  test(
    'all 20 actual boards accept their witness and reject invalid marks',
    () {
      expect(identical(coloredMineDeals.first, coloredMines), isTrue);
      expect(coloredMineDeals.length, 20);
      for (final (index, deal) in coloredMineDeals.indexed) {
        final values = answer(index + 1);
        final a = values.indexOf(1);
        expect(deal.won(values), isTrue, reason: 'Level ${index + 1}');
        expect(deal.won([...values]..[a] = 2), isFalse);
        expect(deal.won([...values]..[a] = 0), isFalse);
        expect(deal.won([...values]..[deal.clues.keys.first] = 1), isFalse);
      }
    },
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await L.load('ru');
    GamePreset.clear();
    LevelLadder.newScreen();
  });

  tearDown(() {
    LevelLadder.onOutcome = null;
    GamePreset.clear();
    LevelLadder.newScreen();
  });

  Future<void> pickAndPlace(WidgetTester t, int index, int kind) async {
    await t.tap(find.byKey(ValueKey('diogen-mark-$kind')).hitTestable().first);
    await t.pump();
    await t.tap(find.byKey(ValueKey('diogen-cell-$index')).hitTestable().first);
    await t.pump();
  }

  for (final level in [1, 10, 20]) {
    testWidgets('trail plays exact level $level and reports victory once', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      await store.writeStars(DiogenGame.coloredMines.gameId, {1: 1});
      final resume = ResumeStore(state, DiogenGame.coloredMines.gameId, 1);
      await resume.save({'level': 1, 'keep': true});
      final before = resume.peek();
      GamePreset.set({'lvl': '$level', 'ladderGame': 'counting'});
      final results = <bool>[];
      LevelLadder.onOutcome = (won, lesson) => results.add(won);
      final route = HybridApp.native['/games/colored-mines']!;
      await t.pumpWidget(MaterialApp(home: route(state)));
      await t.pumpAndSettle();
      expect(
        t.widget<ColoredMineBoard>(find.byType(ColoredMineBoard)).deal,
        same(coloredMineDeals[level - 1]),
      );
      for (final (cell, kind) in answer(level).indexed) {
        if (kind != 0) await pickAndPlace(t, cell, kind);
      }
      await t.pumpAndSettle();
      expect(find.byKey(const Key('diogen-check')), findsNothing);
      expect(results, [true]);
      expect(await store.readStars(DiogenGame.coloredMines.gameId), {1: 1});
      expect(resume.peek(), before);
    });
  }

  testWidgets(
    'old level-one draft resumes and a personal win opens level two',
    (t) async {
      final state = await SharedState.open();
      final resume = ResumeStore(state, DiogenGame.coloredMines.gameId, 1);
      final legacy = List<int>.filled(16, 0)..[9] = 2;
      await resume.save({
        'level': 1,
        'values': legacy,
        'mates': [],
        'marks': [],
        'checked': false,
      });
      await t.pumpWidget(
        MaterialApp(
          home: DiogenScreen(state: state, game: DiogenGame.coloredMines),
        ),
      );
      await t.pumpAndSettle();
      // Игра открывается своим входом: там образец уровня, а черновик ждёт за «Начать».
      await t.tap(find.byKey(const Key('game-start')).hitTestable());
      await t.pumpAndSettle();
      expect(
        t.widget<ColoredMineBoard>(find.byType(ColoredMineBoard)).values,
        legacy,
      );
      for (final (cell, kind) in answer(1).indexed) {
        if (kind != 0 && cell != 9) await pickAndPlace(t, cell, kind);
      }
      await t.pumpAndSettle();
      expect(find.byKey(const Key('diogen-check')), findsNothing);
      expect(
        await SharedLevelStore(state).readStars(DiogenGame.coloredMines.gameId),
        {1: 3},
      );
      final next = find.byKey(const Key('diogen-next')).hitTestable();
      if (next.evaluate().isNotEmpty) {
        await t.tap(next.first);
        await t.pumpAndSettle();
      }
      expect(
        t.widget<ColoredMineBoard>(find.byType(ColoredMineBoard)).deal,
        same(coloredMineDeals[1]),
      );
    },
  );
}
