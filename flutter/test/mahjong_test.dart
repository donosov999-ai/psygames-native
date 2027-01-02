import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/mahjong/board.dart';
import 'package:psygames_flutter/games/mahjong/model.dart';
import 'package:psygames_flutter/games/mahjong/resume.dart';

/// СВЕРКА ПРАВИЛ МАДЖОНГА С ЭТАЛОНАМИ ИЗ ЖИВОГО TS.
///
/// `test/fixtures/mahjong-reference.json` выгружен прогоном веб-кода: лестница
/// 30 уровней, раскладка у 13 уровней, ужатие, свобода плиток на ручной доске,
/// три раздачи вместе с брошенными числами и выходы из тупика.
///
/// ⚠️ Раздача тянет случайность по ходу разбора. Проверяется не «похоже», а
/// побайтно: тот же список бросков обязан дать те же плитки и тот же порядок снятия.
void main() {
  late Map<String, dynamic> ref;
  late MahjongLayouts layouts;

  setUpAll(() {
    ref = jsonDecode(File('test/fixtures/mahjong-reference.json').readAsStringSync())
        as Map<String, dynamic>;
    layouts = MahjongLayouts.fromJson(File('assets/levels/mahjong_layouts.json').readAsStringSync());
  });

  test('🔴 библиотека раскладок доехала целиком: 84 штуки по 144 плитки', () {
    expect(layouts.all.length, ref['catalogueSize']);
    expect(layouts.all.map((l) => l.places.length).toList(), ref['catalogueTiles']);
  });

  test('🔴 лестница кончается там же и прячет лица на тех же уровнях', () {
    expect(mahjongLevels, ref['levelsTop']);
    expect(mahjongHiddenFrom, ref['hiddenFrom']);
    expect(maxLayoutHalfX, ref['maxHalfX']);
    for (final raw in ref['levels'] as List) {
      final e = raw as Map<String, dynamic>;
      final cfg = mahjongLevel(e['level'] as int);
      final at = 'L${e['level']}';
      expect(cfg.layers, e['layers'], reason: '$at слоёв');
      expect(cfg.pairs, e['pairs'], reason: '$at пар');
      expect(cfg.cols, e['cols'], reason: '$at колонок');
      expect(cfg.shuffles, e['shuffles'], reason: '$at перетасовок');
      expect(mahjongHidden(e['level'] as int), e['hidden'], reason: '$at скрытые лица');
    }
  });

  test('🔴 уровень берёт ту же раскладку и то же число плиток', () {
    for (final raw in ref['levelLayouts'] as List) {
      final e = raw as Map<String, dynamic>;
      final got = layouts.formerLevel(e['level'] as int);
      final at = 'L${e['level']}';
      expect(got?.layout.id, e['layoutId'], reason: '$at раскладка');
      expect(got?.places.length ?? 0, e['tiles'], reason: '$at плиток');
      if (got == null) continue;
      final head = got.places.take(6).map((p) => [p.layer, p.x, p.y]).toList();
      final tail = got.places.skip(got.places.length - 6).map((p) => [p.layer, p.x, p.y]).toList();
      expect(head, e['head'], reason: '$at первые места');
      expect(tail, e['tail'], reason: '$at последние места');
      var w = 0;
      var h = 0;
      for (final p in got.places) {
        if (p.x + 2 > w) w = p.x + 2;
        if (p.y + 2 > h) h = p.y + 2;
      }
      expect(w, e['width'], reason: '$at ширина');
      expect(h, e['height'], reason: '$at высота');
    }
  });

  test('🔴 ужатие раскладки снимает те же плитки', () {
    for (final raw in ref['reductions'] as List) {
      final e = raw as Map<String, dynamic>;
      final layout = layouts.all.firstWhere((l) => l.id == e['layoutId']);
      final kept = reduceLayout(layout.places, e['layers'] as int, e['need'] as int);
      final at = '${e['layoutId']} слоёв ${e['layers']} до ${e['need']}';
      expect(kept?.length ?? 0, e['got'], reason: '$at осталось плиток');
      if (kept == null) continue;
      expect(normalize(kept).take(8).map((p) => [p.layer, p.x, p.y]).toList(), e['places'],
          reason: '$at первые места');
    }
  });

  test('🔴 свобода плитки и счёт ходов совпадают на ручной доске', () {
    final b = ref['board'] as Map<String, dynamic>;
    final tiles = (b['tiles'] as List)
        .map((t) => (t as List).cast<int>())
        .map((t) => Tile(id: t[0], x: t[1], y: t[2], layer: t[3], symbol: t[4]))
        .toList();
    final alive = List<bool>.filled(tiles.length, true);

    for (final raw in b['overlaps'] as List) {
      final e = (raw as List);
      final a = tiles[e[0] as int];
      final c = tiles[e[1] as int];
      expect(overlaps(a.x, a.y, c.x, c.y), e[2], reason: 'перекрытие ${e[0]}–${e[1]}');
    }
    expect(freeFlags(tiles, alive), b['free']);
    expect([for (var i = 0; i < tiles.length; i += 1) isFree(tiles, alive, i)], b['isFree']);
    expect([for (var i = 0; i < tiles.length; i += 1) coveredFromAbove(tiles, alive, i)], b['covered']);
    expect([for (var i = 0; i < tiles.length; i += 1) blockersOf(tiles, alive, i)], b['blockersOf']);
    expect(availablePairs(tiles, alive), b['pairs']);

    final after = b['afterPeel'] as Map<String, dynamic>;
    final alive2 = List<bool>.filled(tiles.length, true);
    alive2[3] = false;
    expect(freeFlags(tiles, alive2), after['free'], reason: 'сняли накрывающую — низ ожил');
    expect(availablePairs(tiles, alive2), after['pairs']);
  });

  test('🔴 раздача на тех же бросках даёт те же плитки и тот же порядок снятия', () {
    for (final raw in ref['deals'] as List) {
      final e = raw as Map<String, dynamic>;
      final picked = layouts.formerLevel(e['level'] as int)!;
      final draws = (e['draws'] as List).cast<num>().map((n) => n.toDouble()).toList();
      var i = 0;
      final deal = dealSolvable(picked.places, 36, rnd: () => draws[i++]);
      final at = 'L${e['level']}';
      expect(i, e['drawsUsed'], reason: '$at столько же бросков');
      expect(
        deal.tiles.map((t) => [t.id, t.x, t.y, t.layer, t.symbol]).toList(),
        e['tiles'],
        reason: '$at плитки',
      );
      expect(deal.peelOrder, e['peelOrder'], reason: '$at порядок снятия');
    }
  });

  test('🔴 раздача решаема по построению — порядок снятия проигрывается вперёд', () {
    // Независимая проверка: берём peelOrder и разбираем доску, каждый раз требуя,
    // чтобы обе плитки были СВОБОДНЫ и одинаковы. Это вопрос доске, а не генератору.
    final picked = layouts.forLevel(6)!;
    final deal = dealSolvable(picked.places, 36);
    expect(deal.isEmpty, isFalse);
    final alive = List<bool>.filled(deal.tiles.length, true);
    for (final pair in deal.peelOrder) {
      final flags = freeFlags(deal.tiles, alive);
      expect(flags[pair[0]], isTrue, reason: 'плитка ${pair[0]} обязана быть свободной');
      expect(flags[pair[1]], isTrue, reason: 'плитка ${pair[1]} обязана быть свободной');
      expect(deal.tiles[pair[0]].symbol, deal.tiles[pair[1]].symbol, reason: 'снимается пара одинаковых');
      alive[pair[0]] = false;
      alive[pair[1]] = false;
    }
    expect(alive.any((a) => a), isFalse, reason: 'доска разобрана до конца');
  });

  test('🔴 выходы из вставшей доски те же', () {
    for (final raw in ref['stuck'] as List) {
      final e = raw as Map<String, dynamic>;
      final s = StuckInput(
        openPairs: e['openPairs'] as int,
        shufflesLeft: e['shufflesLeft'] as int,
        shuffleDeals: e['shuffleDeals'] as bool,
        canUndo: e['canUndo'] as bool,
      );
      final got = mahjongExits(s).map((x) => x.name).toList();
      expect(got, e['exits'], reason: 'ходов ${e['openPairs']}, перетасовок ${e['shufflesLeft']}');
      expect(mahjongStuckKey(s), e['key']);
    }
  });

  test('🔴 с 9-го уровня доски ясные: не шире 10 плиток и без невидимых боковых помех', () {
    for (var n = 1; n <= 60; n += 1) {
      final got = layouts.forLevel(n)!, was = layouts.formerLevel(n)!;
      expect(got.places.length, was.places.length, reason: 'L$n: плиток столько же');
      if (n < MahjongLayouts.clearFrom) {
        expect(got.layout.id, was.layout.id, reason: 'L$n: первые уровни не тронуты');
        continue;
      }
      expect(got.places.map((q) => q.x + 2).reduce(max), lessThanOrEqualTo(20), reason: 'L$n ширина');
      expect(hiddenSidelocks(got.places), 0, reason: 'L$n: плитка заперта соседом со сдвигом на полряда');
    }
  });

  test('🔴 плитка крупная, и рисунок свободной плитки стопка не загораживает', () {
    for (var n = 1; n <= 60; n += 1) {
      final tiles = [
        for (final (i, q) in layouts.forLevel(n)!.places.indexed)
          Tile(id: i, x: q.x, y: q.y, layer: q.layer, symbol: 0),
      ];
      final g = MahjongGeometry.fit(mahjongExtent(tiles), width: 402, height: 560);
      expect(g.tile, greaterThanOrEqualTo(37), reason: 'L$n: размер плитки');
      expect(g.boardW, lessThanOrEqualTo(402));
      expect(g.boardH, lessThanOrEqualTo(560));
      final free = freeFlags(tiles, List.filled(tiles.length, true));
      for (final (i, t) in tiles.indexed) {
        if (!free[i]) continue;
        final side = g.tile * MahjongGeometry.picture;
        final pic = Rect.fromCenter(center: g.face(t).center, width: side, height: side);
        final over = [
          for (final u in tiles)
            if (u.layer > t.layer)
              Rect.fromLTRB(g.face(u).left - g.sideX, g.face(u).top, g.face(u).right, g.face(u).bottom + g.sideY),
        ];
        var seen = 0;
        for (var k = 0; k < 144; k += 1) {
          final at = pic.topLeft + Offset((k % 12 + .5) * side / 12, (k ~/ 12 + .5) * side / 12);
          if (!over.any((r) => r.contains(at))) seen += 1;
        }
        expect(seen / 144, greaterThanOrEqualTo(.6), reason: 'L$n плитка $i');
      }
    }
  });

  test('🔴 подсказка ведёт к победе, а не к любой паре', () {
    for (final level in [6, 14, 20]) {
      for (var seed = 0; seed < 3; seed += 1) {
        final tiles = dealSolvable(layouts.forLevel(level)!.places, 36, rnd: Random(seed).nextDouble).tiles;
        final alive = List<bool>.filled(tiles.length, true);
        for (var pair = mahjongHint(tiles, alive); pair != null; pair = mahjongHint(tiles, alive)) {
          final free = freeFlags(tiles, alive);
          expect(pair.every((i) => free[i]), isTrue);
          expect(tiles[pair[0]].symbol, tiles[pair[1]].symbol);
          for (final i in pair) {
            alive[i] = false;
          }
        }
        expect(alive, everyElement(isFalse), reason: 'L$level раздача $seed: по подсказкам доска разбирается');
      }
    }
    final two = [
      Tile(id: 0, x: 0, y: 0, layer: 0, symbol: 1),
      Tile(id: 1, x: 2, y: 0, layer: 0, symbol: 2),
    ];
    expect(mahjongHint(two, [true, true]), isNull, reason: 'пар нет — подсказать нечего');
  });

  test('звёзды — за помощь', () => expect([for (var h = 0; h < 5; h += 1) mahjongStars(h)], [3, 2, 2, 1, 1]));

  test('перетасовки и нечётные места считаются как в вебе', () {
    for (final raw in ref['shuffleBudget'] as List) {
      final e = raw as Map<String, dynamic>;
      expect(shufflesLeft(e['budget'] as int, e['used'] as int), e['left']);
      expect(canShuffle(e['budget'] as int, e['used'] as int), e['can']);
    }
    for (final raw in ref['pairedPlaces'] as List) {
      final e = raw as Map<String, dynamic>;
      final given = [
        for (var i = 0; i < (e['given'] as int); i += 1) Place(x: i, y: 0, layer: 0),
      ];
      expect(pairedPlaces(given).length, e['got']);
    }
  });

  test('🔴 ПОТОЛКА НЕТ: с 29-го уровня время на доску, с каждым уровнем на 4 % меньше', () {
    // Правило Дениса 06.09.2026. К 28-му у доски на верху всё, что растёт раскладкой
    // (mahjongLevels = 28), — дальше растёт ось 2, скорость.
    for (var l = 1; l < mahjongTimeLimitFrom; l += 1) {
      expect(mahjongTimeLimitSec(l), isNull, reason: 'L$l: лимита нет — уровни до 29-го не тронуты');
    }
    expect(mahjongTimeLimitSec(29), 900);
    expect(mahjongTimeLimitSec(40), closeTo(574.4, 0.05), reason: 'то же число, что в примере карточки (9:34)');
    expect(mahjongTimeLimitSec(50), closeTo(381.9, 0.05), reason: 'то же число, что в примере карточки (6:22)');
    var prev = mahjongTimeLimitSec(29)!;
    for (var l = 30; l <= 400; l += 1) {
      final t = mahjongTimeLimitSec(l)!;
      expect(t, lessThan(prev), reason: 'L$l времени меньше, чем на L${l - 1}');
      prev = t;
    }
    expect(mahjongLevel(60).signature, mahjongLevel(mahjongLevels).signature,
        reason: 'раскладка на верху лестницы — растёт только время');
    expect(mahjongWithinLimit(null, 1 << 30), isTrue);
    expect(mahjongWithinLimit(900, 900000), isTrue, reason: 'ровно в лимит — уложился');
    expect(mahjongWithinLimit(900, 900001), isFalse);
  });

  test('🔴 карточка «Время на доску» встаёт на тот же уровень, что и лимит', () {
    final rules = jsonDecode(File('assets/level_rules.json').readAsStringSync()) as Map<String, dynamic>;
    final ranges = ((rules['games'] as Map)['mahjong'] as List).cast<List>();
    expect(ranges.last, [mahjongTimeLimitFrom, null, 'timelimit']);
  });
}
