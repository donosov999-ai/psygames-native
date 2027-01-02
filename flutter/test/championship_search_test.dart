import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/championship_search/model.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/games/championship_search/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => L.load('en'));

  test('boards vary by level with several targets and true distractors', () {
    for (final mode in ChampionshipSearchMode.values) {
      expect(mode.route, startsWith('/games/visual-search?mode='));
      for (var level = 1; level <= championshipSearchLevels; level++) {
        final board = championshipSearchBoard(mode, level);
        expect(board.marks.length, board.width * board.rows);
        expect(board.targets.length, inInclusiveRange(3, 5));
        expect(
          board.targets.every((i) => board.marks[i].tint != board.target.tint),
          isTrue,
        );
        expect(
          board.marks.indexed.any(
            (e) => !board.matches(e.$1) && e.$2.kind == board.target.kind,
          ),
          isTrue,
        );
      }
    }
  });

  test('prime addresses preserve the prime criterion on every authored board', () {
    for (var level = 1; level <= championshipSearchLevels; level++) {
      final board = championshipSearchBoard(ChampionshipSearchMode.primes, level);
      final addresses = board.marks.map((mark) => mark.address!).toSet();
      expect(addresses, hasLength(board.width * board.rows));
      for (final (i, mark) in board.marks.indexed) {
        final n = mark.address!;
        final properDivisors = Iterable<int>.generate(n - 1, (k) => k + 1)
            .where((d) => n % d == 0);
        expect(board.matches(i), properDivisors.length == 1);
      }
    }
    for (final n in [1, 4, 9, 25, 49, 91]) {
      expect(isPrimeAddress(n), isFalse);
    }
    for (final n in [2, 3, 17, 53]) {
      expect(isPrimeAddress(n), isTrue);
    }
  });

  for (final mode in ChampionshipSearchMode.values) {
    testWidgets(
      '${mode.name}: wrong tap, draft return and one victory on a narrow screen',
      (tester) async {
        GamePreset.clear();
        LevelLadder.newScreen();
        SharedPreferences.setMockInitialValues({});
        final state = await SharedState.open();
        final store = SharedLevelStore(state);
        final resume = ResumeStore(
          state,
          mode.gameId,
          1,
          profile: state.activeProfile,
        );
        final oldEffects = LevelResult.effects;
        LevelResult.effects = false;
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(312, 680);
        addTearDown(() {
          LevelResult.effects = oldEffects;
          LevelLadder.newScreen();
          tester.view.reset();
        });

        Future<void> open() async {
          await tester.pumpWidget(
            MaterialApp(
              home: ChampionshipSearchScreen(state: state, mode: mode),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('game-start')).hitTestable());
          await tester.pump();
        }

        Future<void> tapCell(int index) async {
          final cell = find.byKey(ValueKey('champ-search-cell-$index'));
          await tester.tap(cell.hitTestable());
          await tester.pump();
        }

        await open();
        final board = championshipSearchBoard(mode, 1);
        final field = find.byKey(const Key('champ-search-board'));
        final bounds = tester.getRect(field);
        await tapCell(
          board.marks.indexed.firstWhere((e) => !board.matches(e.$1)).$1,
        );
        expect(await store.readStars(mode.gameId), isEmpty);
        expect(tester.getRect(field), bounds);
        await tapCell(board.targets.first);
        expect(resume.peek()?['found'], [board.targets.first]);
        await tester.pumpWidget(const SizedBox.shrink());
        await open();
        expect(tester.getRect(field), bounds);
        expect(
          tester
              .widget<InkWell>(
                find.byKey(
                  ValueKey('champ-search-cell-${board.targets.first}'),
                ),
              )
              .onTap,
          isNull,
        );
        for (final target in board.targets.skip(1)) {
          await tapCell(target);
        }
        await tester.pumpAndSettle();
        expect(await store.readStars(mode.gameId), {1: 2});
        expect(await store.readInt('${mode.gameId}.level'), 2);
        expect(await store.readStars('visual_search'), isEmpty);
        expect(resume.peek(), isNull);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
