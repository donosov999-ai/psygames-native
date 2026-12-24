import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/goods_sort/model.dart';
import 'package:psygames_flutter/games/goods_sort/screen.dart';
import 'package:psygames_flutter/games/goods_sort/solver.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ПОМЕХИ «СОРТИРОВКИ ТОВАРОВ» (24.12.2026): липкий товар и полка со стрелкой.
void main() {
  setUpAll(() => L.load('ru'));

  GoodsPlay play(List<List<int>> cells, {List<int>? caps, Set<int> stuck = const {}, int? belt, int cols = 3,
      List<Object?>? obstacles}) =>
      GoodsPlay.start(GoodsLevel.fromJson({
        'level': 1, 'cols': cols, 'rows': cells.length ~/ cols, 'mask': List.filled(cells.length, true),
        'slots': cells.length, 'types': 3, 'moveLimit': 0, 'strict': false, 'cells': cells,
        'caps': caps ?? List.filled(cells.length, 3), 'obstacles': obstacles ?? List.filled(cells.length, null),
        'covered': <String>[], 'goal': {'kind': 'all'}, 'reference': 5, 'stuck': stuck.toList(), 'scrollRow': ?belt,
      }));

  test('липкий товар не берётся, пока его тройка не собрана', () {
    var p = play([[1, 2], [1, 1], [2, 2]], stuck: {0});
    expect(p.move(0, 0, 1), isNull, reason: 'приклеенный товар ушёл с места');
    p = p.move(0, 1, 2)!; // чужой сверху уходит свободно и собирает свою тройку
    expect(p.board.stuck, {0}, reason: 'чужая тройка отклеила товар');
    p = p.move(1, 1, 0)!.move(1, 0, 0)!;
    expect(p.won, isTrue);
    expect(p.board.stuck, isEmpty);
  });

  test('чужая тройка в нише на четыре липкий товар не снимает', () {
    final p = play([[1, 2, 2], [2, 1, 1], []], caps: [4, 3, 3], stuck: {0}).move(1, 0, 0)!;
    expect(p.board.cells[0], [1]);
    expect(p.move(0, 0, 2), isNull);
  });

  test('один липкий товар на доске — ходов нет', () {
    expect(hasAnyMove(play([[1], [], []], stuck: {0})), isFalse);
  });

  test('полка со стрелкой едет вправо на нишу после каждого хода', () {
    final rep = CollapseReport();
    final p = play([[1], [2], [], [3], [3], []], belt: 0).move(3, 0, 5, rep)!;
    expect(p.board.cells, [[], [1], [2], [], [3], [3]]);
    expect(rep.shift, {0: 1, 1: 2, 2: 0});
  });

  test('под замком и другой вместимости — стоят, остальные едут мимо', () {
    final p = play([[1], [2], [3], [], [3], []], caps: [3, 2, 3, 3, 3, 3], belt: 0).move(4, 0, 5)!;
    expect(p.board.cells.take(3), [[3], [2], [1]]);
    final q = play([[1], [2], [3], [], [3], []], belt: 0,
        obstacles: [null, {'kind': 'blocked'}, null, null, null, null]).move(4, 0, 5)!;
    expect(q.board.cells.take(3), [[3], [2], [1]]);
  });

  test('на взятом уровне полка не едет', () {
    final p = play([[1, 1], [], [], [1], [], []], belt: 0).move(3, 0, 0)!;
    expect(p.won, isTrue);
  });

  test('🔴 обещанное правилом есть на досках всех наборов', () {
    final rules = File('assets/level_rules.json').readAsStringSync();
    expect(rules, allOf(contains('sticky'), contains('moving')));
    final files = [
      for (final s in (jsonDecode(File('assets/levels/goods_sets.json').readAsStringSync()) as Map)['sets'] as List)
        (s as Map)['file'] as String,
    ];
    expect(files, hasLength(6));
    for (final f in files) {
      for (final w in [390.0, 1200.0]) {
        final set = GoodsLevelSet.fromJsonString(File('assets/levels/$f').readAsStringSync(), width: w);
        expect(set.byLevel(20).stuck, hasLength(1), reason: '$f $w L20');
        for (final l in [25, 29, 32, 35, 41, 47, 53, 59]) {
          final start = GoodsPlay.start(set.byLevel(l));
          expect(start.scrollShift(start.board, start.obstacles), isNotEmpty, reason: '$f $w L$l: ехать нечему');
        }
        for (final lv in set.levels) {
          expect(lv.stuck.isNotEmpty && lv.scrollRow != null, isFalse, reason: '$f $w L${lv.level}: две помехи сразу');
          if (lv.stuck.isEmpty) continue;
          expect(lv.col, isNull, reason: '$f $w L${lv.level}: липкий там, где ниши меняют номера');
          expect(lv.moveLimit, 0, reason: '$f $w L${lv.level}');
          expect({for (final i in lv.stuck) lv.cells[i].first}, hasLength(lv.stuck.length));
          for (final i in lv.stuck) {
            expect(lv.caps[i], greaterThanOrEqualTo(3), reason: '$f $w L${lv.level}: тройке не поместиться');
          }
        }
      }
    }
  });

  testWidgets('на экране: липкий не поднимается, полка едет, отмена возвращает', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    WidgetController.hitTestWarningShouldBeFatal = true;
    addTearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);
    Future<GoodsLevel> open(int level, String rule) async {
      SharedPreferences.setMockInitialValues({
        'psygames_goods_sort_level___shared__': '$level', 'psygames_goods_sort_best___shared__': '$level',
        'psygames_goods_sort_set___shared__': 'mix', 'psygames_sound_enabled': 'false',
      });
      final state = await SharedState.open();
      await t.runAsync(() async {
        await t.pumpWidget(MaterialApp(key: UniqueKey(), home: GoodsSortScreen(state: state)));
        for (var i = 0; i < 20; i++) {
          await t.pump(const Duration(milliseconds: 50));
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      // Новое правило объявляется само — именно этого уровня.
      expect(find.descendant(of: find.byType(Dialog), matching: find.text(L.t(rule))), findsOneWidget);
      Navigator.of(t.element(find.byType(Dialog))).pop();
      await t.pump(const Duration(milliseconds: 400));
      return GoodsLevelSet.fromJsonString(File('assets/levels/goods_sort.json').readAsStringSync(), width: 390).byLevel(level);
    }

    final sticky = await open(20, 'lr_goods_sort_sticky_title');
    final niche = sticky.stuck.single;
    expect(find.byKey(Key('goods-stuck-$niche')), findsOneWidget);
    await t.tap(find.byKey(ValueKey('item-$niche-0')));
    await t.pump(const Duration(seconds: 2));
    // Не выбран: касание пустой ниши никуда его не несёт.
    final empty = sticky.cells.indexWhere((c) => c.isEmpty);
    await t.tap(find.byKey(ValueKey('niche-$empty')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(ValueKey('item-$empty-0')), findsNothing);

    // С товаром в руке касание липкого — «положить к нему».
    Future<void> tap(Key key) async {
      await t.tap(find.byKey(key));
      await t.pump(const Duration(seconds: 1));
    }
    final top = sticky.cells[niche].length - 1;
    await tap(ValueKey('item-$niche-$top'));
    await tap(ValueKey('niche-$empty'));
    expect(find.byKey(ValueKey('item-$niche-$top')), findsNothing);
    await tap(ValueKey('item-$empty-0'));
    await tap(ValueKey('item-$niche-0'));
    expect(find.byKey(ValueKey('item-$niche-$top')), findsOneWidget);

    final level = await open(25, 'lr_goods_sort_moving_title');
    expect(find.byKey(Key('goods-belt-${level.cells.indexed.firstWhere((e) => level.rowOfNiche(e.$1) == level.scrollRow && level.obstacles[e.$1] == null).$1}')), findsOneWidget);
    final start = GoodsPlay.start(level);
    final m = hintMove(start)!;
    final after = start.moveTopOf(m.from, m.to)!;
    int shown(int i) => find.byWidgetPredicate((w) => w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith('item-$i-')).evaluate().length;
    await t.tap(find.byKey(ValueKey('item-${m.from}-${level.cells[m.from].length - 1}')));
    await t.pump();
    await t.tap(find.byKey(ValueKey('niche-${m.to}')));
    await t.pump(const Duration(seconds: 2));
    expect([for (var i = 0; i < level.cells.length; i++) shown(i)], [for (final c in after.board.cells) c.length]);
    await t.tap(find.byIcon(Icons.undo).first);
    await t.pump(const Duration(seconds: 1));
    expect([for (var i = 0; i < level.cells.length; i++) shown(i)], [for (final c in level.cells) c.length]);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  });
}
