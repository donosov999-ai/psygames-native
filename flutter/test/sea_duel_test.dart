import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/submarines/duel_model.dart';
import 'package:psygames_flutter/games/submarines/model.dart';
import 'package:psygames_flutter/games/submarines/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_mode_home.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => L.load('ru'));
  tearDown(GamePreset.clear);

  test(
    'placement rejects overlaps and board bounds without changing a ship',
    () {
      final game = SeaDuel(SeaDuelOpponent.bot, Random(7));
      final carrier = game.own.ships['Carrier']!;
      final occupied = game.own.ships['Destroyer']!.first;
      expect(game.position('Carrier', occupied, horizontal: true), isFalse);
      expect(game.position('Carrier', (9, 9), horizontal: false), isFalse);
      expect(game.own.ships['Carrier'], carrier);
      game.randomize();
      expect(
        game.own.ships.values.expand((ship) => ship).toSet(),
        hasLength(17),
      );
    },
  );

  test('a hit keeps the turn; a miss hands over; victory stops input', () {
    final game = SeaDuel(SeaDuelOpponent.friend, Random(8));
    game.ready();
    expect(game.handoff, isTrue);
    game.resume();
    game.ready();
    expect(game.handoff, isTrue);
    game.resume();
    expect(game.turn, 0);
    final cells = game.target.ships.values.expand((ship) => ship).toList();
    expect(game.fire(cells.first), ShotResult.hit);
    expect(game.turn, 0);
    expect(game.fire(cells.first), isNull);
    expect(game.fire((10, 10)), isNull);
    for (final cell in cells.skip(1)) {
      game.fire(cell);
    }
    expect(game.winner, 0);
    expect(game.fire((0, 0)), isNull);
  });

  for (final difficulty in SeaDuelDifficulty.values) {
    test('the ${difficulty.name} bot does not repeat shots', () {
      final random = Random(3);
      final game = SeaDuel(SeaDuelOpponent.bot, random);
      game.ready();
      final taken = game.target.ships.values.expand((ship) => ship).toSet();
      final miss = allCells.firstWhere((cell) => !taken.contains(cell));
      expect(game.fire(miss), ShotResult.miss);
      expect(game.botTurn, isTrue);
      final log = <Cell>{};
      while (game.winner == null) {
        if (game.botTurn) {
          final cell = game.botChoice(difficulty);
          expect(log.add(cell), isTrue);
          expect(game.fire(cell), isNotNull);
        } else {
          game.fire(
            allCells.firstWhere((cell) => !game.target.shots.containsKey(cell)),
          );
        }
      }
      expect(game.winner, isIn([0, 1]));
      expect(log, isNotEmpty);
    });
  }

  testWidgets('existing entry picks and launches a distinct duel mode', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    HubModeHomeChoice? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return TextButton(
              key: const Key('open-sea'),
              onPressed: () async {
                selected = await Navigator.of(context).push(
                  MaterialPageRoute<HubModeHomeChoice>(
                    builder: (_) => HubModeHome(
                      state: state,
                      mode: (
                        route: SeaDuelOpponent.bot.route,
                        name: 'Морской бой',
                        description: 'Охота',
                        art: null,
                        icon: Icons.sailing,
                        level: null,
                        levelKey: SeaDuelOpponent.bot.gameId,
                      ),
                    ),
                  ),
                );
              },
              child: const Text('open'),
            );
          },
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-sea')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hub-mode-home-start')), findsOneWidget);
    await tester.tap(find.byKey(const Key('hub-mode-home-start')));
    await tester.pumpAndSettle();
    expect(selected?.params['auto'], '1');
    GamePreset.set(selected!.params);
    expect(HybridApp.native[SeaDuelOpponent.bot.route]!(state), isA<SeaDuelScreen>());
    GamePreset.clear();
    expect(
      HybridApp.native['/games/submarines']!(state),
      isA<SubmarinesScreen>(),
    );
  });

  testWidgets('hot-seat hides both fleets during handoff at 312 px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(312, 730);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const launch = Key('sea-duel-launch');
    const resume = Key('sea-duel-take-turn');
    const board = Key('sub-board');
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    await tester.pumpWidget(
      MaterialApp(
        home: SeaDuelScreen(state: state, opponent: SeaDuelOpponent.friend, seed: 8),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(board), findsOneWidget);
    await tester.tap(find.byKey(launch));
    await tester.pumpAndSettle();
    expect(find.byKey(board), findsNothing);
    await tester.tap(find.byKey(resume));
    await tester.pumpAndSettle();
    expect(find.byKey(board), findsOneWidget);
    await tester.tap(find.byKey(launch));
    await tester.pumpAndSettle();
    expect(find.byKey(board), findsNothing);
    await tester.tap(find.byKey(resume));
    await tester.pumpAndSettle();

    final firstMove = SeaDuel(SeaDuelOpponent.friend, Random(8));
    final target = firstMove.target;
    final occupied = target.ships.values.expand((ship) => ship).toSet();
    final upper = find.byKey(const Key('sea-duel-fleet-1'));
    final lower = find.byKey(const Key('sea-duel-fleet-0'));
    expect(tester.getCenter(upper).dy, lessThan(tester.getCenter(lower).dy));
    Finder inUpper(String key) =>
        find.descendant(of: upper, matching: find.byKey(ValueKey(key)));
    expect(inUpper('sub-ship-Carrier'), findsNothing);
    expect(
      find.descendant(
        of: lower,
        matching: find.byKey(const Key('sub-ship-Carrier')),
      ),
      findsOneWidget,
    );
    final (hitRow, hitCol) = occupied.first;
    await tester.tap(inUpper('sub-cell-$hitRow-$hitCol'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 290));
    expect(find.byKey(const Key('sea-duel-shot-0')), findsOneWidget);
    expect(inUpper('sub-hit-$hitRow-$hitCol'), findsNothing);
    await tester.tap(inUpper('sub-cell-$hitRow-$hitCol'));
    await tester.pumpAndSettle();
    expect(inUpper('sub-hit-$hitRow-$hitCol'), findsOneWidget);
    final (missRow, missCol) = allCells.firstWhere(
      (cell) => !occupied.contains(cell),
    );
    await tester.tap(inUpper('sub-cell-$missRow-$missCol'));
    await tester.pumpAndSettle();
    expect(find.byKey(board), findsNothing);
    expect(find.byKey(resume), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(resume));
    await tester.pumpAndSettle();
    expect(inUpper('sub-ship-Carrier'), findsOneWidget);
    final (replyRow, replyCol) = firstMove.own.ships.values.first.first;
    await tester.tap(
      find.descendant(
        of: lower,
        matching: find.byKey(ValueKey('sub-cell-$replyRow-$replyCol')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 290));
    expect(find.byKey(const Key('sea-duel-shot-1')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('sub-hit-$replyRow-$replyCol')), findsOneWidget);
  });
}

final allCells = [
  for (var r = 0; r < duelRules.size; r++)
    for (var c = 0; c < duelRules.size; c++) (r, c),
];
