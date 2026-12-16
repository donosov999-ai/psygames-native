import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/counter/screen.dart';
import 'package:psygames_flutter/games/search_counting_credit/sources.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/js_compat.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/game_clock_fake.dart';

List<Map<String, Object?>> rows(String hub) =>
    (jsonDecode(
              File('test/fixtures/search_counting_credit/$hub.json')
                  .readAsStringSync(),
            )['steps']
            as List)
        .cast<Map<String, Object?>>();

void main() {
  test('all 156 published IDs resolve exactly once without changing order', () {
    final countRows = rows('counting').take(89).toList();
    final searchRows = rows('search').take(67).toList();
    final all = [...countRows, ...searchRows];
    final mapped = all.map(resolveHubCredit).toList();
    expect(countRows, hasLength(89));
    expect(searchRows, hasLength(67));
    expect(mapped.map((s) => s.trailTaskId), all.map((r) => r['taskId']));
    expect(mapped.map((s) => s.trailTaskId).toSet(), hasLength(156));
    final shared = mapped.where((row) => row.sharedIdentity != null).toList();
    expect(shared, hasLength(99));
    expect(shared.map((row) => row.sharedIdentity).toSet(), hasLength(99));
    expect(
      mapped.where((row) => row.reason == CreditReason.shorterIntroduction),
      hasLength(12),
    );
    expect(
      mapped.where((row) => row.reason == CreditReason.distinctBoardGeometry),
      hasLength(45),
    );
  });

  test('shortened rounds, differing geometry, and changed timer never share credit', () {
    final all = [...rows('counting'), ...rows('search')];
    final intro = resolveHubCredit(all.first);
    expect(intro.rules, containsPair('rounds', 2));
    expect(intro.rules, containsPair('passNeed', 2));
    expect(intro.sharedIdentity, isNull);
    final difference = resolveHubCredit(
      all.firstWhere((r) => r['taskId'] == '/games/find-differences/level/1'),
    );
    expect(difference.rules, containsPair('roundMs', 40000));
    expect(
      difference.rules,
      containsPair('authoredGeometry', 'logical-scene-320x240'),
    );
    expect(difference.sharedIdentity, isNull);
    final slider = resolveHubCredit(
      all.firstWhere((r) => r['taskId'] == 'math-slider/addition-1'),
    );
    expect(slider.seed, 'math-slider-1');
    expect(slider.rules, containsPair('rounds', 8));
    final set = all.firstWhere(
      (r) => r['taskId'] == '/games/set-game/level/11',
    );
    expect(resolveHubCredit(set).rules, containsPair('roundMs', 26000));
    expect(
      () => resolveHubCredit({...set, 'rules': '15|0.0'}),
      throwsFormatException,
    );
    expect(
      () => resolveHubCredit({...set, 'seed': 'special'}),
      throwsFormatException,
    );
    expect(
      () => resolveHubCredit({...set, 'gameLevel': 12}),
      throwsFormatException,
    );
    expect(
      stockIdentityForNormalLaunch(slider.route, 1, {'trials': '1'}),
      isNull,
    );
    expect(
      stockIdentityForNormalLaunch(difference.route, 1, {'calm': '1'}),
      isNull,
    );
    expect(
      stockIdentityForNormalLaunch('/games/set-game', 11, {'wu': '1'}),
      isNull,
    );
  });

  test('distant credit touches one exact level and keeps higher stars', () {
    final stock12 = resolveHubCredit(
      rows('counting').firstWhere(
        (r) => r['route'] == '/games/counter' && r['gameLevel'] == 12,
      ),
    );
    final source = stock12.sharedIdentity!;
    final old = {1: 3, 2: 2, 3: 3, 4: 2};
    final delta = mergeExactSourceStars(
      row: stock12,
      observed: source,
      earned: 2,
      existing: old,
    );
    expect(delta, {...old, 12: 2});
    expect(
      mergeExactSourceStars(
        row: stock12,
        observed: source,
        earned: 1,
        existing: delta,
      ),
      same(delta),
    );
    expect(
      () => mergeExactSourceStars(
        row: stock12,
        observed: stockIdentityForNormalLaunch(stock12.route, 11, const {})!,
        earned: 3,
        existing: old,
      ),
      throwsArgumentError,
    );
    expect(old.keys, [1, 2, 3, 4]);
  });

  testWidgets(
    'real ordinary Counter win yields an exact source; guest outcome has no saved star receipt',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      await L.load('ru');
      useFakeGameClock(tester);
      addTearDown(GamePreset.clear);
      const route = '/games/counter';
      final stock = resolveHubCredit(
        rows('counting').firstWhere(
          (r) =>
              r['route'] == route && r['gameLevel'] == 1 && r['rounds'] == null,
        ),
      );
      var roundPair = 0;

      Future<void> play({bool guest = false}) async {
        LevelLadder.newScreen();
        const guestLaunch = {
          'auto': '1',
          'lvl': '1',
          'ladderGame': 'counting_hub_trail',
          'trailTask': 'test-guest',
        };
        GamePreset.set(guest ? guestLaunch : {});
        await tester.pumpWidget(
          MaterialApp(
            home: CounterScreen(
              key: ValueKey(roundPair++),
              state: state,
              rnd: createRng('source-credit'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (!guest) {
          await tester.tap(find.byKey(const Key('game-start')));
          await tester.pump();
        }
        for (var round = 0; round < 10; round++) {
          final goal = int.parse(
            tester.widget<Text>(find.byKey(const Key('target'))).data!,
          );
          final cells = [
            for (var i = 0; i < 9; i++)
              int.parse(
                tester
                    .widget<Text>(
                      find.descendant(
                        of: find.byKey(Key('cell$i')),
                        matching: find.byType(Text),
                      ),
                    )
                    .data!,
              ),
          ];
          final pairs = [
            for (var i = 0; i < cells.length; i++)
              for (var j = i + 1; j < cells.length; j++)
                if (cells[i] + cells[j] == goal) [i, j],
          ];
          for (final index in pairs.first) {
            await tester.tap(find.byKey(Key('cell$index')));
            await tester.pump();
          }
          await tester.pump(const Duration(milliseconds: 810));
        }
      }

      await play();
      final ordinary = LevelLadder.current!.lastSavedWin!;
      final identity = stockIdentityForNormalLaunch(
        route,
        ordinary.level,
        GamePreset.params,
      )!;
      expect(exactCreditTarget(stock, identity), stock.sharedIdentity);
      expect(
        (await SharedLevelStore(state).readStars('counter'))[ordinary.level],
        ordinary.stars,
      );
      final before = state.get(
        SharedState.levelKey('counter', state.activeProfile),
      );
      final save = await SharedLevelStore(state).readStars('counter');
      bool? observedWin;
      LevelLadder.onOutcome = (won, lesson) => observedWin = won && !lesson;
      addTearDown(() => LevelLadder.onOutcome = null);
      await play(guest: true);
      expect(observedWin, isTrue);
      expect(LevelLadder.current!.lastSavedWin, isNull);
      expect(
        state.get(SharedState.levelKey('counter', state.activeProfile)),
        before,
      );
      expect(await SharedLevelStore(state).readStars('counter'), save);
    },
  );
}
