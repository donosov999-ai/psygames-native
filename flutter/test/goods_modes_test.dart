import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/goods_sort/board.dart';
import 'package:psygames_flutter/games/goods_sort/challenges.dart';
import 'package:psygames_flutter/games/goods_sort/model.dart';
import 'package:psygames_flutter/games/goods_sort/player_search.dart';
import 'package:psygames_flutter/games/goods_sort/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String name) => find.byKey(ValueKey(name));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final raw = File('assets/levels/goods_daily_v1.json').readAsStringSync();
  final bank = GoodsDailyBank.fromJson(raw);

  test('56 daily boards solve under the current move rules', () {
    final decoded = jsonDecode(raw) as Map;
    final layouts = [
      ...decoded['boards'] as List,
      ...decoded['rotations'] as List,
    ];
    expect(layouts, hasLength(56));
    for (final (index, row) in layouts.indexed) {
      final date = DateTime(2026, 12, index + 1);
      final challenge = bank.on(date)!;
      var play = GoodsPlay.start(challenge.level);
      final steps = row['witness'] as List;
      expect(play.won, isFalse, reason: challenge.id);
      for (final pair in steps.cast<List>()) {
        final next = play.move(pair[0] as int, pair[1] as int, pair[2] as int);
        expect(next, isNotNull, reason: '${challenge.id}: $pair');
        play = next!;
      }
      expect(play.won, isTrue, reason: challenge.id);
      expect(starsForMoves(steps.length, play.level.reference), 3);
    }
  });

  test('schedule continues with stable date IDs across months and cycles', () {
    expect(bank.on(DateTime(2026, 11, 30)), isNull);
    expect(bank.on(DateTime(2026, 12, 28))?.id, 'daily-v1-28');
    expect(bank.on(DateTime(2026, 12, 29))?.id, 'daily-2026-12-29');
    expect(
      bank.on(DateTime(2027, 1, 26, 22))?.level,
      same(bank.original.first),
    );
    expect(bank.on(DateTime(2027, 1, 26, 22))?.id, 'daily-2027-01-26');
    expect(
      bank.indexOf(DateTime(2027, 3, 15)),
      bank.indexOf(DateTime(2027, 3, 14)) + 1,
    );
    expect(bank.onPreviousDay(DateTime(2027, 1, 1))?.id, 'daily-2026-12-31');
  });

  test('each Workshop exercise is winnable by indexed player moves', () {
    final tasks = goodsWorkshop();
    expect(
      tasks.map((task) => task.level.level),
      List.generate(12, (i) => i + 1),
    );
    expect(tasks.map((t) => t.id).toSet(), hasLength(12));
    for (final task in tasks) {
      final start = GoodsPlay.start(task.level);
      expect(start.won, isFalse);
      final result = searchGoodsPlayerMoves(
        start,
        maxMoves: 12,
        nodeBudget: 30000,
      );
      expect(result.status, GoodsSearchStatus.won, reason: task.id);
      if (task.skill == 3) {
        var play = start;
        var cascade = false;
        for (final m in result.path) {
          final report = CollapseReport();
          play = play.move(m.from, m.index, m.to, report)!;
          cascade |= report.clearedTypes.length > 1;
        }
        expect(cascade, isTrue, reason: task.id);
      }
    }
  });

  test(
    'today and yesterday have independent drafts shared between profiles',
    () async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final today = bank.on(DateTime(2027, 1, 1))!;
      final yesterday = bank.onPreviousDay(today.day!)!;
      final progress = GoodsChallengeProgress(state);
      await progress.draft(yesterday).save({'moves': 3});
      await state.set('psygames_active_profile', 'kids');
      final shared = GoodsChallengeProgress(state);
      expect(shared.draft(yesterday).peek(), {'moves': 3});
      await shared.draft(today).save({'moves': 1});
      await shared.win(today, 10, assisted: false);
      await shared.draft(today).clear();
      expect(shared.draft(yesterday).peek(), {'moves': 3});
      expect(progress.read(today).solo, 10);
    },
  );

  testWidgets(
    'Workshop resumes an accepted move and keeps ordinary progress separate',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      final challenge = goodsWorkshop().first;
      final progress = GoodsChallengeProgress(state);
      await store.writeInt('goods_sort.level', 7);
      await L.load('ru');

      Future<void> open() async {
        await t.pumpWidget(
          MaterialApp(home: GoodsSortScreen(state: state, workshop: true)),
        );
        await t.pumpAndSettle();
      }

      await open();
      final initial = t.widget<GoodsField>(find.byType(GoodsField)).board.cells;
      await t.tap(key('item-0-1'));
      await t.pump();
      await t.tap(key('niche-1'));
      await t.pumpAndSettle();
      final moved = t.widget<GoodsField>(find.byType(GoodsField)).board.cells;
      expect(moved, isNot(initial));
      expect(progress.draft(challenge).peek(), isNotNull);

      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
      await state.set('psygames_active_profile', 'kids');
      expect(state.activeProfile, 'kids');
      await open();
      expect(t.widget<GoodsField>(find.byType(GoodsField)).board.cells, moved);
      await t.tap(key('item-0-0'));
      await t.pump();
      await t.tap(key('niche-2'));
      await t.pumpAndSettle();
      await t.pump(const Duration(milliseconds: 1500));
      await t.pumpAndSettle();
      expect(await store.readInt('$goodsWorkshopId.level'), 2);
      expect((await store.readStars(goodsWorkshopId))[1], 3);
      await state.set('psygames_active_profile', 'nzt48');
      expect(await store.readInt('$goodsWorkshopId.level'), 2);
      expect(progress.draft(challenge).peek(), isNull);
      expect(await store.readInt('goods_sort.level'), 7);
      expect(await store.readStars('goods_sort'), isEmpty);
    },
  );
}
