import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/logic_game.dart';
import 'package:psygames_flutter/games/darts/deals.dart';
import 'package:psygames_flutter/games/products/deals.dart';
import 'package:psygames_flutter/games/kakuro/deals.dart';
import 'package:psygames_flutter/games/largest_number/deals.dart';
import 'package:psygames_flutter/games/summon/deals.dart';
import 'package:psygames_flutter/games/tomtom/deals.dart';
import 'package:psygames_flutter/games/invisible_mathrax/board.dart';
import 'package:psygames_flutter/games/invisible_mathrax/deals.dart';
import 'package:psygames_flutter/games/invisible_mathrax/screen.dart';
import 'package:psygames_flutter/games/poker_divider/board.dart';
import 'package:psygames_flutter/games/poker_divider/screen.dart';
import 'package:psygames_flutter/games/long_division/board.dart';
import 'package:psygames_flutter/games/long_division/deals.dart';
import 'package:psygames_flutter/games/long_division/screen.dart';
import 'package:psygames_flutter/games/diogen/logic_model.dart';
import 'package:psygames_flutter/games/diogen/screen.dart';
import 'package:psygames_flutter/games/mine_field/screen.dart';
import 'package:psygames_flutter/games/linesweeper/screen.dart';
import 'package:psygames_flutter/games/linesweeper_pair/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../long_division_test.dart' show longDivisionSolutions;
import '../invisible_mathrax_test.dart' show mathraxDigits, mathraxInvisible;

import 'package:psygames_flutter/games/suguru_dice/board.dart';
import 'package:psygames_flutter/games/suguru_dice/deals.dart';
import 'package:psygames_flutter/games/suguru_dice/screen.dart';

import '../poker_divider_test.dart' show pokerDividerSolutions;
import '../suguru_dice_test.dart' show suguruDigits, suguruRegions;

const output = String.fromEnvironment('WORLD_CAPTURE_DIR');
const captureMode = String.fromEnvironment('WORLD_CAPTURE_MODE');
const classic = bool.fromEnvironment('WORLD_TEST_CLASSIC');

void main() {
  testWidgets('start each mode and render its field in both themes', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final fonts = {
        'MaterialIcons': await rootBundle.load(
          'fonts/MaterialIcons-Regular.otf',
        ),
      };
      final systemFont = File('/System/Library/Fonts/Supplemental/Arial.ttf');
      if (systemFont.existsSync()) {
        final data = systemFont.readAsBytesSync().buffer.asByteData();
        for (final name in [
          'Ahem',
          'Roboto',
          '.SF Pro Text',
          '.SF Pro Display',
        ]) {
          fonts[name] = data;
        }
      }
      for (final font in fonts.entries) {
        await (FontLoader(font.key)..addFont(Future.value(font.value))).load();
      }
      await L.load('ru');
    });
    tester.view
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(top: 44, bottom: 26);
    addTearDown(tester.view.reset);
    final frame = GlobalKey();

    Future<void> capture(String tag) async {
      expect(tester.takeException(), isNull, reason: tag);
      if (output.isEmpty) return;
      await tester.runAsync(() async {
        final boundary =
            frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final pixels = await boundary.toImage(pixelRatio: 2);
        try {
          final bytes = (await pixels.toByteData(
            format: ui.ImageByteFormat.png,
          ))!;
          Directory(output).createSync(recursive: true);
          await File('$output/$tag.png')
              .writeAsBytes(bytes.buffer.asUint8List());
        } finally {
          pixels.dispose();
        }
      });
    }

    for (final size in [const Size(402, 874), const Size(312, 730)]) {
      tester.view.physicalSize = size;
      for (final brightness in Brightness.values) {
        for (final mode in [
          'kakurasu',
          'arithmetic-square',
          'darts',
          'products',
          'kakuro',
          'largest-number',
          'summon',
          'tomtom',
          'long-division',
          'dice-poker',
          'number-pyramid',
          'balanced-parity',
          'suguru-dice',
          'poker-divider',
          'invisible-mathrax',
          'mine-field',
          'linesweeper',
          'linesweeper-pair',
        ]) {
          if (captureMode.isNotEmpty && !captureMode.split(',').contains(mode)) {
            continue;
          }
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          SharedPreferences.setMockInitialValues({});
          final state = await SharedState.open();
          final route = '/games/$mode';
          final tag = '${size.width.toInt()}-${brightness.name}-$mode';
          Future<void> mount() async {
            await tester.pumpWidget(
              RepaintBoundary(
                key: frame,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: appShellTheme(
                    state,
                    brightness: brightness,
                    templateOverride: classic
                        ? UiTemplate.classic
                        : UiTemplate.aurora,
                  ),
                  home: AuroraGameScope(
                    route: route,
                    child: mode == 'mine-field'
                        ? MineFieldScreen(state: state)
                        : mode == 'linesweeper'
                        ? LinesweeperScreen(state: state)
                        : mode == 'linesweeper-pair'
                        ? LinesweeperPairScreen(state: state)
                        : mode == 'long-division'
                        ? LongDivisionScreen(state: state)
                        : mode == 'poker-divider'
                        ? PokerDividerScreen(state: state)
                        : mode == 'suguru-dice'
                        ? SuguruDiceScreen(state: state)
                        : mode == 'invisible-mathrax'
                        ? InvisibleMathraxScreen(state: state)
                        : DiogenScreen.logic(
                            state: state,
                            game: switch (mode) {
                              'kakurasu' => kakurasuGame,
                              'darts' => dartsGame,
                              'dice-poker' => dicePokerGame,
                              'number-pyramid' => numericPyramidGame,
                              'balanced-parity' => balancedParityGame,
                              'products' => productsGame,
                              'kakuro' => kakuroGame,
                              'largest-number' => largestNumberGame,
                              'summon' => summonGame,
                              'tomtom' => tomTomGame,
                              _ => arithmeticSquareGame,
                            },
                          ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
          }

          await mount();
          await capture('$tag-setup');
          await tester.tap(find.text(L.t('start')).hitTestable().last);
          await tester.pumpAndSettle();
          if (mode == 'long-division') {
            Future<void> enter(int digit) async {
              final key = find
                  .byKey(ValueKey('long-division-key-digit-$digit'))
                  .hitTestable();
              expect(key, findsOneWidget);
              await tester.tap(key);
              await tester.pumpAndSettle();
            }

            final deal = longDivisionCourse.first;
            final solution = longDivisionSolutions.first;
            final store = SharedLevelStore(state);
            await enter(0);
            expect(
              find.text('Многозначное число не начинается с нуля.'),
              findsOneWidget,
            );
            final symbols = deal.letters.toList();
            final first = solution[symbols.first]!;
            await enter(first);
            await capture('$tag-game');
            await enter(first);
            expect(
              find.text('Эта цифра уже назначена другой букве.'),
              findsOneWidget,
            );
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            await mount();
            await tester.tap(find.text(L.t('start')).hitTestable().last);
            await tester.pumpAndSettle();
            final field = tester.widget<LongDivisionBoard>(
              find.byType(LongDivisionBoard).last,
            );
            expect(field.values, {symbols.first: first});
            for (final letter in symbols.skip(1).take(symbols.length - 2)) {
              await enter(solution[letter]!);
            }
            final unused = List.generate(
              10,
              (i) => i,
            ).firstWhere((digit) => !solution.containsValue(digit));
            await enter(unused);
            expect(
              find.text('Цифры заполнены, но вычисление не сходится.'),
              findsOneWidget,
            );
            expect(await store.readStars(longDivisionGameId), isEmpty);
            await capture('$tag-error');
            await enter(solution[symbols.last]!);
            expect(await store.readStars(longDivisionGameId), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (mode == 'invisible-mathrax') {
            final levels = SharedLevelStore(state);
            final puzzle = invisibleMathraxCourse.first;
            final values = mathraxDigits.first;
            final marks = mathraxInvisible.first;
            Future<void> press(String suffix) async {
              final target = find
                  .byKey(ValueKey('invisible-mathrax-$suffix'))
                  .hitTestable();
              expect(target, findsOneWidget);
              await tester.tap(target);
              await tester.pumpAndSettle();
            }

            final fake = List<int>.generate(
              values.length,
              (i) => i,
            ).firstWhere((i) => !marks.contains(i));
            await press('cell-0');
            await press('digit-${values.first}');
            await press('cell-$fake');
            await press('toggle');
            await capture('$tag-game');
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            await mount();
            await tester.tap(find.text(L.t('start')).hitTestable().last);
            await tester.pumpAndSettle();
            final field = tester.widget<InvisibleMathraxBoard>(
              find.byType(InvisibleMathraxBoard).last,
            );
            expect(field.values.first, values.first);
            expect(field.invisible, {fake});
            for (final (i, value) in values.indexed.skip(1)) {
              if (puzzle.givens.containsKey(i)) continue;
              await press('cell-$i');
              await press('digit-$value');
            }
            for (final cell in marks.skip(1)) {
              await press('cell-$cell');
              await press('toggle');
            }
            expect(
              find.text('Проверь подсказки и отметки в выделенных клетках.'),
              findsOneWidget,
            );
            expect(await levels.readStars(invisibleMathraxGameId), isEmpty);
            await capture('$tag-error');
            await press('cell-$fake');
            await press('toggle');
            await press('cell-${marks.first}');
            await press('toggle');
            expect(await levels.readStars(invisibleMathraxGameId), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (mode == 'suguru-dice') {
            final levels = SharedLevelStore(state);
            final deal = suguruDiceCourse.first;
            Future<void> press(String suffix) async {
              final key = find
                  .byKey(ValueKey('suguru-dice-$suffix'))
                  .hitTestable();
              expect(key, findsOneWidget);
              await tester.tap(key);
              await tester.pumpAndSettle();
            }

            await press('cell-6');
            await press('digit-6');
            expect(
              find.text('Одинаковые числа не касаются сторонами или углами.'),
              findsOneWidget,
            );
            expect(await levels.readStars(suguruDiceGameId), isEmpty);
            await capture('$tag-error');
            await press('digit-2');
            await press('outline');
            await press('cell-0');
            await press('cell-4');
            await capture('$tag-game');
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            await mount();
            await tester.tap(find.text(L.t('start')).hitTestable().last);
            await tester.pumpAndSettle();
            final board = tester.widget<SuguruDiceBoard>(
              find.byType(SuguruDiceBoard).last,
            );
            expect(board.digits[6], 2);
            expect(board.pending, {0, 4});
            for (final (i, region) in suguruRegions.first.indexed) {
              for (final cell in region.skip(i == 0 ? 2 : 0)) {
                await press('cell-$cell');
              }
            }
            expect(await levels.readStars(suguruDiceGameId), isEmpty);
            await press('outline');
            for (final cell in deal.active.where(
              (i) => i != 6 && !deal.givens.containsKey(i),
            )) {
              await press('cell-$cell');
              await press('digit-${suguruDigits.first[cell]}');
            }
            expect(await levels.readStars(suguruDiceGameId), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (mode == 'poker-divider') {
            final store = SharedLevelStore(state);
            Future<void> tapCell(int i) async {
              final target = find
                  .byKey(ValueKey('poker-divider-cell-$i'))
                  .hitTestable();
              expect(target, findsOneWidget);
              await tester.tap(target);
              await tester.pumpAndSettle();
            }

            await tapCell(0);
            await tapCell(1);
            await capture('$tag-game');
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            await mount();
            await tester.tap(find.text(L.t('start')).hitTestable().last);
            await tester.pumpAndSettle();
            final board = tester.widget<PokerDividerBoard>(
              find.byType(PokerDividerBoard).last,
            );
            expect(board.selection, {0, 1});
            for (final bad in [2, 3, 4]) {
              await tapCell(bad);
            }
            expect(
              find.textContaining('Такой комбинации больше нет'),
              findsOneWidget,
            );
            expect(await store.readStars(pokerDividerGameId), isEmpty);
            await capture('$tag-error');
            for (final fix in [4, 3, 2, 5, 6, 10]) {
              await tapCell(fix);
            }
            for (final group in pokerDividerSolutions.first.skip(1)) {
              for (final i in group) {
                await tapCell(i);
              }
            }
            expect(await store.readStars(pokerDividerGameId), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (mode == 'dice-poker' ||
              mode == 'number-pyramid' ||
              mode == 'balanced-parity') {
            final game = switch (mode) {
              'number-pyramid' => numericPyramidGame,
              'balanced-parity' => balancedParityGame,
              _ => dicePokerGame,
            };
            final puzzle = game.puzzle;
            final store = SharedLevelStore(state);
            Future<void> enter(int index, int digit) async {
              final tile = find
                  .byKey(ValueKey('diogen-logic-cell-$index'))
                  .hitTestable();
              final value = find
                  .byKey(ValueKey('diogen-logic-value-$digit'))
                  .hitTestable();
              expect(tile, findsOneWidget);
              await tester.tap(tile);
              await tester.pump();
              expect(value, findsOneWidget);
              await tester.tap(value);
              await tester.pumpAndSettle();
            }

            final digits = puzzle.solution.indexed
                .where((entry) => puzzle.givens[entry.$1] == unentered)
                .toList();
            final badAt = digits.lastIndexWhere(
              (entry) => puzzle.domain.any(
                (v) =>
                    v != entry.$2 &&
                    puzzle.localConflict(
                      entry.$1,
                      [...puzzle.solution]..[entry.$1] = v,
                    ),
              ),
            );
            digits.add(digits.removeAt(badAt));
            final (tile, digit) = digits.first;
            await enter(tile, digit);
            await capture('$tag-game');
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            await mount();
            await tester.tap(find.text(L.t('start')).hitTestable().last);
            await tester.pumpAndSettle();
            for (final (index, value)
                in digits.skip(1).take(digits.length - 2)) {
              await enter(index, value);
            }
            final (last, lastDigit) = digits.last;
            final wrong = puzzle.domain.firstWhere(
              (v) =>
                  v != lastDigit &&
                  puzzle.localConflict(last, [...puzzle.solution]..[last] = v),
            );
            await enter(last, wrong);
            expect(find.text(L.t('a11yWrong')), findsOneWidget);
            expect(await store.readStars(game.gameId), isEmpty);
            await capture('$tag-error');
            await enter(last, lastDigit);
            expect(await store.readStars(game.gameId), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (mode == 'linesweeper-pair') {
            Future<void> tap(String key) async {
              await tester.tap(find.byKey(ValueKey(key)).hitTestable());
              await tester.pumpAndSettle();
            }

            final levels = SharedLevelStore(state);
            for (final cell in [2, 3, 7, 11, 10, 9, 5, 6, 2]) {
              await tap('linesweeper-cell-$cell');
            }
            expect(await levels.readStars(linesweeperPairGameId), isEmpty);
            await tap('linesweeper-pair-mines');
            await tap('linesweeper-pair-place');
            await tap('linesweeper-cell-3');
            expect(
              find.text(L.t('worldLinesweeperPairInvalidOverlay')),
              findsOneWidget,
            );
            await capture('$tag-error');
            await tap('linesweeper-cell-6');
            await tap('linesweeper-cell-0');
            await capture('$tag-game');
            for (final cell in [2, 5, 11, 13, 14]) {
              await tap('linesweeper-cell-$cell');
            }
            expect(await levels.readStars(linesweeperPairGameId), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (mode == 'linesweeper') {
            Future<void> tap(int cell) async {
              await tester.tap(
                find.byKey(ValueKey('linesweeper-cell-$cell')).hitTestable(),
              );
              await tester.pumpAndSettle();
            }

            final levels = SharedLevelStore(state);
            for (final cell in [0, 1, 5]) {
              await tap(cell);
            }
            await capture('$tag-game');
            for (final cell in [4, 0]) {
              await tap(cell);
            }
            expect(find.text(L.t('worldLinesweeperWrong')), findsOneWidget);
            expect(await levels.readStars(linesweeperGameId), isEmpty);
            await capture('$tag-error');
            for (final cell in [5, 1, 2, 6, 5, 4, 0]) {
              await tap(cell);
            }
            expect(await levels.readStars(linesweeperGameId), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (mode == 'mine-field') {
            Future<void> tap(String key) async {
              await tester.tap(find.byKey(ValueKey(key)).hitTestable());
              await tester.pumpAndSettle();
            }

            final levels = SharedLevelStore(state);
            await tap('mine-field-3');
            await tap('mine-field-4');
            await tap('mine-field-tool-path');
            await tap('mine-field-1');
            await capture('$tag-game');
            await tap('mine-field-5');
            expect(find.text(L.t('worldMineFieldInvalid')), findsOneWidget);
            await capture('$tag-error');
            await tap('mine-field-undo');
            for (final cell in [1, 2, 6]) {
              await tap('mine-field-$cell');
            }
            expect(
              find.text(L.t('worldMineFieldCluesIncomplete')),
              findsOneWidget,
            );
            expect(await levels.readStars(mineFieldGameId), isEmpty);
            await tap('mine-field-tool-mine');
            await tap('mine-field-10');
            expect(await levels.readStars(mineFieldGameId), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (mode == 'darts') {
            final puzzle = dartsCourse.first;
            final levels = SharedLevelStore(state);
            final hits = [
              for (final (index, mark) in puzzle.solution.indexed)
                if (mark == 1) index,
            ];
            Future<void> throwAt(int i) async {
              final point = tester.getCenter(
                find.byKey(ValueKey('darts-spot-$i')),
              );
              await tester.tapAt(point);
              await tester.pumpAndSettle();
            }

            final wrong = [
              for (var i = 0; i < puzzle.spots.length; i++)
                if (!hits.contains(i)) i,
            ].take(puzzle.throws).toList();
            for (final i in wrong) {
              await throwAt(i);
            }
            expect(find.text(L.t('a11yWrong')), findsOneWidget);
            expect(await levels.readStars('darts'), isEmpty);
            await capture('$tag-error');
            for (final i in wrong) {
              await throwAt(i);
            }
            for (final (step, i) in hits.indexed) {
              await throwAt(i);
              if (step == 0) await capture('$tag-game');
            }
            expect(await levels.readStars('darts'), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (mode == 'largest-number' ||
              mode == 'summon' ||
              mode == 'tomtom') {
            final puzzle = switch (mode) {
              'summon' => summonCourse.first,
              'tomtom' => tomTomCourse.first,
              _ => largestNumberCourse.first,
            };
            final levelKey = mode.replaceAll('-', '_');
            final levels = SharedLevelStore(state);
            final moves = [
              for (final (index, digit) in puzzle.solution.indexed)
                if (digit > 0 && puzzle.givens[index] == unentered)
                  (index, digit),
            ];
            Future<void> enter(int index, int digit) async {
              await tester.tap(
                find.byKey(ValueKey('diogen-logic-cell-$index')).hitTestable(),
              );
              await tester.pump();
              await tester.tap(
                find.byKey(ValueKey('diogen-logic-value-$digit')).hitTestable(),
              );
              await tester.pumpAndSettle();
            }

            final (first, digit) = moves.first;
            final attempt = [...puzzle.givens]..[first] = digit;
            await enter(first, digit);
            await capture('$tag-game');
            final (wrongCell, wrongDigit) = [
              for (final (index, correct) in moves.skip(1))
                for (final value in puzzle.domain)
                  if (value > 0 &&
                      value != correct &&
                      puzzle.localConflict(
                        index,
                        [...attempt]..[index] = value,
                      ))
                    (index, value),
            ].first;
            await enter(wrongCell, wrongDigit);
            expect(find.text(L.t('a11yWrong')), findsOneWidget);
            expect(await levels.readStars(levelKey), isEmpty);
            await capture('$tag-error');
            await tester.tap(
              (classic
                      ? find.byTooltip(L.t('btn_undo'))
                      : find.text(L.t('btn_undo')))
                  .hitTestable()
                  .last,
            );
            await tester.pumpAndSettle();
            for (final (index, digit) in moves.skip(1)) {
              await enter(index, digit);
            }
            expect(await levels.readStars(levelKey), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (mode == 'kakuro') {
            final puzzle = kakuroCourse.first;
            final levels = SharedLevelStore(state);
            final moves = [
              for (final (index, digit) in puzzle.solution.indexed)
                if (!puzzle.fixed.contains(index)) (index, digit),
            ];
            Future<void> enter(int index, int digit) async {
              await tester.tap(
                find.byKey(ValueKey('kakuro-cell-$index')).hitTestable(),
              );
              await tester.pump();
              await tester.tap(
                find.byKey(ValueKey('diogen-logic-value-$digit')).hitTestable(),
              );
              await tester.pumpAndSettle();
            }

            await enter(moves[0].$1, moves[0].$2);
            await capture('$tag-game');
            await enter(moves[1].$1, moves[0].$2);
            expect(find.text(L.t('a11yWrong')), findsOneWidget);
            expect(await levels.readStars('kakuro'), isEmpty);
            await capture('$tag-error');
            await tester.tap(
              (classic
                      ? find.byTooltip(L.t('btn_undo'))
                      : find.text(L.t('btn_undo')))
                  .hitTestable()
                  .last,
            );
            await tester.pumpAndSettle();
            for (final (index, digit) in moves.skip(1)) {
              await enter(index, digit);
            }
            expect(await levels.readStars('kakuro'), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (mode == 'products') {
            final puzzle = productsCourse.first;
            final levels = SharedLevelStore(state);
            final moves = [
              for (final (index, digit) in puzzle.solution.indexed)
                if (digit > 0) (index, digit),
            ];
            Future<void> enter(int index, int digit) async {
              await tester.tap(
                find.byKey(ValueKey('diogen-logic-cell-$index')).hitTestable(),
              );
              await tester.pump();
              await tester.tap(
                find.byKey(ValueKey('diogen-logic-value-$digit')).hitTestable(),
              );
              await tester.pumpAndSettle();
            }

            await enter(moves[0].$1, moves[0].$2);
            await capture('$tag-game');
            await enter(moves[1].$1, moves[0].$2);
            expect(find.text(L.t('a11yWrong')), findsOneWidget);
            expect(await levels.readStars('products'), isEmpty);
            await capture('$tag-error');
            await tester.tap(
              (classic
                      ? find.byTooltip(L.t('btn_undo'))
                      : find.text(L.t('btn_undo')))
                  .hitTestable()
                  .last,
            );
            await tester.pumpAndSettle();
            for (final (index, digit) in moves.skip(1)) {
              await enter(index, digit);
            }
            expect(await levels.readStars('products'), {1: 3});
            await capture('$tag-win');
            continue;
          }
          final game = mode == 'kakurasu' ? kakurasuGame : arithmeticSquareGame;
          final puzzle = game.puzzle;
          final moves = [
            for (final (index, digit) in puzzle.solution.indexed)
              if (puzzle.givens[index] == unentered &&
                  (mode != 'kakurasu' || digit == 1))
                (index, digit),
          ];
          final levels = SharedLevelStore(state);
          final (index, digit) = moves.first;
          if (mode == 'kakurasu') {
            // Cells 0 and 1 already prevent either valid completion of row 1.
            for (final cell in [0, 1]) {
              await tester.tap(
                find.byKey(ValueKey('diogen-logic-cell-$cell')).hitTestable(),
              );
              await tester.pumpAndSettle();
            }
          } else {
            await tester.tap(
              find.byKey(ValueKey('diogen-logic-cell-$index')).hitTestable(),
            );
            await tester.pump();
            final wrong = digit == 9 ? 1 : digit + 1;
            await tester.tap(
              find.byKey(ValueKey('diogen-logic-value-$wrong')).hitTestable(),
            );
            await tester.pumpAndSettle();
          }
          expect(find.text(L.t('a11yWrong')), findsOneWidget);
          expect(await levels.readStars(game.gameId), isEmpty);
          await capture('$tag-error');
          for (var i = 0; i < (mode == 'kakurasu' ? 2 : 1); i++) {
            await tester.tap(
              (classic
                      ? find.byTooltip(L.t('btn_undo'))
                      : find.text(L.t('btn_undo')))
                  .hitTestable()
                  .last,
            );
            await tester.pumpAndSettle();
          }
          for (final (step, (index, digit)) in moves.indexed) {
            await tester.tap(
              find.byKey(ValueKey('diogen-logic-cell-$index')).hitTestable(),
            );
            await tester.pump();
            if (mode != 'kakurasu') {
              await tester.tap(
                find.byKey(ValueKey('diogen-logic-value-$digit')).hitTestable(),
              );
            }
            await tester.pumpAndSettle();
            if (step == 0) await capture('$tag-game');
          }
          expect(await levels.readStars(game.gameId), {1: 3});
          await capture('$tag-win');
        }
      }
    }
  });
}
