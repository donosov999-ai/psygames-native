/// ИГРОКИ МЯГКОГО ВХОДА — выигрышные последовательности для живых повторов.
///
/// Каждый игрок считает ходы раздачи на связанной библиотеке движка: кадр
/// разбора (`PuzzleFrame`) — единственный источник, тычки идут тем же вводом,
/// что у человека. Последовательность статична: координаты в системе движка,
/// повтор на экране — настоящими касаниями и протяжками.
library;

import 'dart:math' as math;
import 'dart:ui';

import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';

/// Один жест повтора: касание точки [at], необязательная протяжка до [to],
/// цифровая клавиша [digit] (ряд ввода под доской), [secondary] — вторичное
/// действие режима (флажок, крестик, точка), [taps] — сколько раз коснуться.
typedef SoftTap = ({
  Offset at,
  Offset? to,
  int? digit,
  bool secondary,
  int taps,
});

SoftTap _tap(Offset at, {bool secondary = false, int taps = 1}) =>
    (at: at, to: null, digit: null, secondary: secondary, taps: taps);
SoftTap _drag(Offset from, Offset to) =>
    (at: from, to: to, digit: null, secondary: false, taps: 1);
SoftTap _key(int digit) =>
    (at: Offset.zero, to: null, digit: digit, secondary: false, taps: 1);

/// Повтор раздачи: касания/протяжки и ходы стрелочной панелью («Инерция»).
class SoftScript {
  const SoftScript({this.taps = const [], this.arrows = const []});
  final List<SoftTap> taps;

  /// Ключи виджетов стрелочной панели: 'cursor-up', 'cursor-down-left'…
  final List<String> arrows;
}

/// Игрок одной механики: считает выигрышную последовательность раздачи.
abstract class SoftEntryPlayer {
  SoftScript moves(TathamEngine oracle, String params, int seed);
}

SoftEntryPlayer softEntryPlayer(String mode) => switch (mode) {
      'Mosaic' => _MosaicPlayer(),
      'Pattern' => _PatternPlayer(),
      'Range' => _RangePlayer(),
      'Magnets' => _MagnetsPlayer(),
      'Palisade' => _PalisadePlayer(),
      'Light Up' => _LightUpPlayer(),
      'Tents' => _TentsPlayer(),
      'Signpost' => _SignpostPlayer(),
      'Dominosa' => _DominosaPlayer(),
      'Map' => _MapPlayer(),
      'Rectangles' => _RectanglesPlayer(),
      'Mines' => _MinesPlayer(),
      'Pegs' => _PegsPlayer(),
      'Same Game' => _SameGamePlayer(),
      'Flood' => _FloodPlayer(),
      'Inertia' => _InertiaPlayer(),
      'Guess' => _GuessPlayer(),
      _ => throw ArgumentError('no soft entry player: $mode'),
    };

/// Старт раздачи и кадры «до»/«после» решателя.
(PuzzleFrame, PuzzleFrame) _solved(
  TathamEngine oracle,
  String mode,
  String params,
  int seed,
) {
  final index = oracle.indexOf(mode);
  if (!oracle.start(index, params, seed)) {
    throw StateError('$mode $params: deal rejected');
  }
  final before = PuzzleFrame.parse(oracle.draw());
  if (!oracle.solve()) throw StateError('$mode $params: no solver');
  return (before, PuzzleFrame.parse(oracle.draw()));
}

// ── Закраски по разности кадров ──────────────────────────────────────────

class _MosaicPlayer extends SoftEntryPlayer {
  @override
  SoftScript moves(TathamEngine oracle, String params, int seed) {
    final (before, after) = _solved(oracle, 'Mosaic', params, seed);
    Map<Offset, int> cells(PuzzleFrame f) => {
          for (final r in f.ops.whereType<OpRect>())
            if (r.w == 31 && r.h == 31) Offset(r.x + 16.0, r.y + 16.0): r.colour,
        };
    final b = cells(before), a = cells(after);
    final taps = <SoftTap>[
      for (final e in a.entries)
        if (b[e.key] == 1 && e.value == 3) _tap(e.key),
      for (final e in a.entries)
        if (b[e.key] == 1 && e.value == 4) _tap(e.key, secondary: true),
    ];
    if (taps.isEmpty) throw StateError('Mosaic: no moves derived');
    return SoftScript(taps: taps);
  }
}

class _PatternPlayer extends SoftEntryPlayer {
  @override
  SoftScript moves(TathamEngine oracle, String params, int seed) {
    final (before, after) = _solved(oracle, 'Pattern', params, seed);
    // Внутренние клетки: 4 — нетронутая, 2 — закрашенная, 1 — крестик.
    Map<Offset, int> cells(PuzzleFrame f) => {
          for (final r in f.ops.whereType<OpRect>())
            if (r.w >= 20 && r.w <= 24 && r.h >= 20 && r.h <= 24)
              Offset(r.x + r.w / 2, r.y + r.h / 2): r.colour,
        };
    final b = cells(before), a = cells(after);
    final taps = <SoftTap>[
      for (final e in a.entries)
        if (b[e.key] == 4 && e.value == 2) _tap(e.key),
      for (final e in a.entries)
        if (b[e.key] == 4 && e.value == 1) _tap(e.key, secondary: true),
    ];
    if (taps.isEmpty) throw StateError('Pattern: no moves derived');
    return SoftScript(taps: taps);
  }
}

class _RangePlayer extends SoftEntryPlayer {
  @override
  SoftScript moves(TathamEngine oracle, String params, int seed) {
    final (before, after) = _solved(oracle, 'Range', params, seed);
    Map<Offset, int> cells(PuzzleFrame f) => {
          for (final r in f.ops.whereType<OpRect>())
            if (r.w == 31 && r.h == 31) Offset(r.x + 16.0, r.y + 16.0): r.colour,
        };
    Set<Offset> dots(PuzzleFrame f) => {
          for (final r in f.ops.whereType<OpRect>())
            if (r.w == 4 && r.h == 4 && r.colour == 1)
              Offset(r.x + 2.0, r.y + 2.0),
        };
    final b = cells(before), a = cells(after);
    final beforeDots = dots(before);
    final taps = <SoftTap>[
      for (final e in a.entries)
        if (b[e.key] == 0 && e.value == 1) _tap(e.key),
      for (final d in dots(after))
        if (!beforeDots.contains(d)) _tap(d, secondary: true),
    ];
    if (taps.isEmpty) throw StateError('Range: no moves derived');
    return SoftScript(taps: taps);
  }
}

class _MagnetsPlayer extends SoftEntryPlayer {
  @override
  SoftScript moves(TathamEngine oracle, String params, int seed) {
    final (before, after) = _solved(oracle, 'Magnets', params, seed);
    Set<Offset> pluses(PuzzleFrame f) => {
          for (final r in f.ops.whereType<OpRect>())
            if (r.w == 5 && r.h == 17 && r.colour == 0)
              Offset(r.x + 2.5, r.y + 8.5),
        };
    final beforePluses = pluses(before);
    // Вертикальная полоска «+» внутри клетки 32×32 (сетка от (36, 36)):
    // один тычок из пустого состояния делает эту половину плюсом.
    final taps = <SoftTap>[
      for (final plus in pluses(after))
        if (!beforePluses.contains(plus))
          _tap(Offset(
            36 + 32 * ((plus.dx - 36) / 32).floorToDouble() + 16,
            36 + 32 * ((plus.dy - 36) / 32).floorToDouble() + 16,
          )),
    ];
    // Нейтральные домино (кружки заливки 7): два кружка на ПОЛОВИНУ —
    // сводим к клеткам, клетки паруем в домино и помечаем одним вторым
    // тычком (иначе пара тычков прокрутит пометку обратно).
    final neutralCells = <(int, int)>{
      for (final c in after.ops.whereType<OpCircle>())
        if (c.r == 4 && c.fill == 7)
          (
            ((c.cx - 36) / 32).floor(),
            ((c.cy - 36) / 32).floor(),
          ),
    }.toList();
    while (neutralCells.isNotEmpty) {
      final first = neutralCells.removeAt(0);
      final partner = neutralCells.indexWhere(
        (c) => (c.$1 - first.$1).abs() + (c.$2 - first.$2).abs() == 1,
      );
      if (partner < 0) {
        throw StateError('Magnets: unpaired neutral half');
      }
      neutralCells.removeAt(partner);
      taps.add(_tap(
        Offset(36 + 32.0 * first.$1 + 16, 36 + 32.0 * first.$2 + 16),
        secondary: true,
      ));
    }
    if (taps.isEmpty) throw StateError('Magnets: no moves derived');
    return SoftScript(taps: taps);
  }
}

class _PalisadePlayer extends SoftEntryPlayer {
  @override
  SoftScript moves(TathamEngine oracle, String params, int seed) {
    final (before, after) = _solved(oracle, 'Palisade', params, seed);
    bool isEdge(OpRect r) => (r.w == 4 && r.h == 44) || (r.w == 44 && r.h == 4);
    Map<Offset, int> edges(PuzzleFrame f) => {
          for (final r in f.ops.whereType<OpRect>())
            if (isEdge(r)) Offset(r.x + r.w / 2, r.y + r.h / 2): r.colour,
        };
    final b = edges(before), a = edges(after);
    final taps = <SoftTap>[
      for (final e in a.entries)
        if (b[e.key] == 3 && e.value == 2) _tap(e.key),
      for (final e in a.entries)
        if (b[e.key] == 3 && e.value == 4) _tap(e.key, secondary: true),
    ];
    if (taps.isEmpty) throw StateError('Palisade: no moves derived');
    return SoftScript(taps: taps);
  }
}

class _LightUpPlayer extends SoftEntryPlayer {
  @override
  SoftScript moves(TathamEngine oracle, String params, int seed) {
    final (before, after) = _solved(oracle, 'Light Up', params, seed);
    Set<Offset> bulbs(PuzzleFrame f) => {
          for (final c in f.ops.whereType<OpCircle>())
            if (c.r >= 10 && c.fill == 3)
              Offset(c.cx.toDouble(), c.cy.toDouble()),
        };
    final taps = [
      for (final b in bulbs(after).difference(bulbs(before))) _tap(b),
    ];
    if (taps.isEmpty) throw StateError('Light Up: no moves derived');
    return SoftScript(taps: taps);
  }
}

class _TentsPlayer extends SoftEntryPlayer {
  @override
  SoftScript moves(TathamEngine oracle, String params, int seed) {
    final (before, after) = _solved(oracle, 'Tents', params, seed);
    Set<Offset> tents(PuzzleFrame f) => {
          for (final p in f.ops.whereType<OpPoly>())
            if (p.points.length == 6 && p.fill == 5)
              Offset(
                (p.points[0] + p.points[2] + p.points[4]) / 3,
                (p.points[1] + p.points[3] + p.points[5]) / 3,
              ),
        };
    final taps = [
      for (final t in tents(after).difference(tents(before))) _tap(t),
    ];
    if (taps.isEmpty) throw StateError('Tents: no moves derived');
    return SoftScript(taps: taps);
  }
}

class _SignpostPlayer extends SoftEntryPlayer {
  @override
  SoftScript moves(TathamEngine oracle, String params, int seed) {
    final (_, after) = _solved(oracle, 'Signpost', params, seed);
    final cells = <int, Offset>{};
    for (final t in after.ops.whereType<OpText>()) {
      final n = int.tryParse(t.text);
      if (n != null && n > 0) cells[n] = Offset(t.x.toDouble(), t.y.toDouble());
    }
    final max = cells.keys.fold<int>(0, math.max);
    if (max < 2) throw StateError('Signpost: no chain derived');
    // Протяжка связывает k и k+1; уже связанная пара — без эффекта.
    return SoftScript(taps: [
      for (var n = 1; n < max; n++)
        if (cells[n] != null && cells[n + 1] != null)
          _drag(cells[n]!, cells[n + 1]!),
    ]);
  }
}

class _DominosaPlayer extends SoftEntryPlayer {
  @override
  SoftScript moves(TathamEngine oracle, String params, int seed) {
    final (before, _) = _solved(oracle, 'Dominosa', params, seed);
    // Числа и центры клеток; решение — паросочетание соседних клеток, где
    // каждая неупорядоченная пара чисел встречается один раз (генератор
    // гарантирует единственность, поэтому первое найденное — оно и есть).
    final nums = <Offset, int>{};
    for (final t in before.ops.whereType<OpText>()) {
      final n = int.tryParse(t.text);
      if (n != null) nums[Offset(t.x.toDouble(), t.y.toDouble())] = n;
    }
    if (nums.isEmpty) throw StateError('Dominosa: empty grid');
    final xs = nums.keys.map((o) => o.dx).toSet().toList()..sort();
    final ys = nums.keys.map((o) => o.dy).toSet().toList()..sort();
    final w = xs.length, h = ys.length;
    int at(int c, int r) => nums[Offset(xs[c], ys[r])]!;
    final used = <String>{};
    final partner = <int, int>{};
    bool place(int idx) {
      while (idx < w * h && partner.containsKey(idx)) {
        idx++;
      }
      if (idx == w * h) return true;
      final c = idx % w, r = idx ~/ w;
      for (final (dc, dr) in const [(1, 0), (0, 1)]) {
        final c2 = c + dc, r2 = r + dr;
        if (c2 >= w || r2 >= h) continue;
        final j = r2 * w + c2;
        if (partner.containsKey(j)) continue;
        final a = at(c, r), b = at(c2, r2);
        final key = a < b ? '$a-$b' : '$b-$a';
        if (used.contains(key)) continue;
        used.add(key);
        partner[idx] = j;
        partner[j] = idx;
        if (place(idx + 1)) return true;
        partner.remove(idx);
        partner.remove(j);
        used.remove(key);
      }
      return false;
    }

    if (!place(0)) throw StateError('Dominosa: no tiling found');
    return SoftScript(taps: [
      for (final e in partner.entries)
        if (e.key < e.value)
          _tap(Offset(
            (xs[e.key % w] + xs[e.value % w]) / 2,
            (ys[e.key ~/ w] + ys[e.value ~/ w]) / 2,
          )),
    ]);
  }
}

class _MapPlayer extends SoftEntryPlayer {
  @override
  SoftScript moves(TathamEngine oracle, String params, int seed) {
    final (before, after) = _solved(oracle, 'Map', params, seed);
    Map<Offset, int> regions(PuzzleFrame f) {
      final out = <Offset, int>{};
      for (var i = 0; i < f.ops.length - 1; i++) {
        final k = f.ops[i];
        final r = f.ops[i + 1];
        if (k is OpClip && r is OpRect && k.w == r.w && k.h == r.h) {
          out[Offset(k.x + k.w / 2, k.y + k.h / 2)] = r.colour;
        }
      }
      return out;
    }

    final b = regions(before), a = regions(after);
    // Цвет берётся протяжкой из области, которая УЖЕ его несёт: сначала
    // заданные, потом окрашенные нами.
    final current = Map<Offset, int>.from(b);
    final taps = <SoftTap>[
      for (final e in a.entries)
        if (b[e.key] == 0)
          () {
            final source = current.entries
                .firstWhere(
                  (s) => s.value == e.value,
                  orElse: () => throw StateError(
                    'Map: no source region of colour ${e.value} — pick another seed',
                  ),
                )
                .key;
            current[e.key] = e.value;
            return _drag(source, e.key);
          }(),
    ];
    if (taps.isEmpty) throw StateError('Map: no moves derived');
    return SoftScript(taps: taps);
  }
}

class _RectanglesPlayer extends SoftEntryPlayer {
  @override
  SoftScript moves(TathamEngine oracle, String params, int seed) {
    final (before, _) = _solved(oracle, 'Rectangles', params, seed);
    final dims = RegExp(r'^(\d+)x(\d+)').firstMatch(params)!;
    final w = int.parse(dims[1]!), h = int.parse(dims[2]!);
    // Решатель сам не играет партию (протяжки), поэтому прямоугольники
    // выводим логически: каждый держит ровно одно число — свою площадь.
    final interiors = [
      for (final r in before.ops.whereType<OpRect>())
        if (r.w == 23 && r.h == 23) (x: r.x, y: r.y),
    ];
    if (interiors.isEmpty) throw StateError('Rectangles: no grid');
    final left0 = interiors.map((c) => c.x).reduce(math.min);
    final top0 = interiors.map((c) => c.y).reduce(math.min);
    final numbers = <(int, int), int>{};
    for (final t in before.ops.whereType<OpText>()) {
      final n = int.tryParse(t.text);
      if (n == null || n < 1) continue;
      final c = ((t.x - left0 - 11) / 24).round();
      final r = ((t.y - top0 - 11) / 24).round();
      if (c >= 0 && c < w && r >= 0 && r < h) numbers[(c, r)] = n;
    }
    if (numbers.isEmpty) throw StateError('Rectangles: no clues');
    // Кандидаты числа: все прямоугольники его площади с якорем внутри и без
    // чужих чисел.
    final clues = numbers.entries.toList();
    final candidates = <(int, int), List<(int, int, int, int)>>{};
    for (final clue in clues) {
      final (anchor, area) = (clue.key, clue.value);
      final list = <(int, int, int, int)>[];
      for (var rw = 1; rw <= area; rw++) {
        if (area % rw != 0) continue;
        final rh = area ~/ rw;
        if (rw > w || rh > h) continue;
        for (var c1 = 0; c1 + rw <= w; c1++) {
          for (var r1 = 0; r1 + rh <= h; r1++) {
            bool inside(int c, int r) =>
                c >= c1 && c < c1 + rw && r >= r1 && r < r1 + rh;
            if (!inside(anchor.$1, anchor.$2)) continue;
            if (numbers.keys.any((n) => n != anchor && inside(n.$1, n.$2))) {
              continue;
            }
            list.add((c1, r1, c1 + rw - 1, r1 + rh - 1));
          }
        }
      }
      if (list.isEmpty) throw StateError('Rectangles: clue has no candidate');
      candidates[anchor] = list;
    }
    clues.sort((a, b) => candidates[a.key]!.length
        .compareTo(candidates[b.key]!.length));
    final covered = List.generate(w * h, (_) => false);
    final answer = <(int, int, int, int)>[];
    bool assign(int idx) {
      if (idx == clues.length) {
        return covered.every((v) => v);
      }
      final anchor = clues[idx].key;
      for (final rect in candidates[anchor]!) {
        final cells = <int>[
          for (var r = rect.$2; r <= rect.$4; r++)
            for (var c = rect.$1; c <= rect.$3; c++) r * w + c,
        ];
        if (cells.any((cell) => covered[cell])) continue;
        for (final cell in cells) { covered[cell] = true; }
        answer.add(rect);
        if (assign(idx + 1)) return true;
        answer.removeLast();
        for (final cell in cells) { covered[cell] = false; }
      }
      return false;
    }

    if (!assign(0)) {
      throw StateError('Rectangles: no tiling — pick another seed');
    }
    // Вершины сетки: 18 + 24k от первой внутренности.
    double lineX(int i) => left0 - 1 + 24.0 * i;
    double lineY(int i) => top0 - 1 + 24.0 * i;
    return SoftScript(taps: [
      for (final (c1, r1, c2, r2) in answer)
        _drag(Offset(lineX(c1), lineY(r1)), Offset(lineX(c2 + 1), lineY(r2 + 1))),
    ]);
  }
}

// ── Сапёр: ограничения по числам живого кадра ────────────────────────────

class _MinesPlayer extends SoftEntryPlayer {
  @override
  SoftScript moves(TathamEngine oracle, String params, int seed) {
    final dims = RegExp(r'^(\d+)x(\d+)n(\d+)').firstMatch(params)!;
    final w = int.parse(dims[1]!), h = int.parse(dims[2]!);
    final index = oracle.indexOf('Mines');
    if (!oracle.start(index, params, seed)) {
      throw StateError('Mines: deal rejected');
    }

    // Геометрия: закрытые клетки — скошенные восьмиточечные многоугольники
    // (у окантовки поля тоже 8 точек, но она тонкая, а клетка — квадрат).
    List<(int, int)> coveredOf(PuzzleFrame f) => [
          for (final p in f.ops.whereType<OpPoly>())
            if (p.points.length == 8)
              (
                p.points[0],
                p.points[1],
                [p.points[0], p.points[2], p.points[4], p.points[6]]
                        .reduce(math.max) -
                    [p.points[0], p.points[2], p.points[4], p.points[6]]
                        .reduce(math.min),
                [p.points[1], p.points[3], p.points[5], p.points[7]]
                        .reduce(math.max) -
                    [p.points[1], p.points[3], p.points[5], p.points[7]]
                        .reduce(math.min),
              ),
        ]
            .where((c) => c.$3 > 10 && c.$4 > 10)
            .map((c) => (c.$1, c.$2))
            .toList();
    final first = PuzzleFrame.parse(oracle.draw());
    final lefts = coveredOf(first).map((c) => c.$1).toSet().toList()..sort();
    final tops = coveredOf(first).map((c) => c.$2).toSet().toList()..sort();
    if (lefts.length != w || tops.length != h) {
      throw StateError('Mines: unexpected grid ${lefts.length}x${tops.length}');
    }
    Offset center(int c, int r) => Offset(
          (lefts[c] + (c + 1 < w ? lefts[c + 1] : 2 * lefts[c] - lefts[c - 1])) /
              2,
          (tops[r] + (r + 1 < h ? tops[r + 1] : 2 * tops[r] - tops[r - 1])) / 2,
        );
    (int, int)? cellAt(Offset point) {
      for (var r = 0; r < h; r++) {
        for (var c = 0; c < w; c++) {
          if ((center(c, r) - point).distance < 6) return (c, r);
        }
      }
      return null;
    }

    // Первый тычок безопасен по устройству движка: всегда центр поля.
    final startCell = (w ~/ 2, h ~/ 2);
    oracle.tap(
      center(startCell.$1, startCell.$2).dx.round(),
      center(startCell.$1, startCell.$2).dy.round(),
    );
    final taps = <SoftTap>[_tap(center(startCell.$1, startCell.$2))];
    final flagged = <(int, int)>{};

    (Map<(int, int), int>, Set<(int, int)>) read() {
      final f = PuzzleFrame.parse(oracle.draw());
      final nums = <(int, int), int>{};
      for (final t in f.ops.whereType<OpText>()) {
        final n = int.tryParse(t.text);
        if (n == null || n < 1) continue;
        final cell = cellAt(Offset(t.x.toDouble(), t.y.toDouble()));
        if (cell != null) nums[cell] = n;
      }
      final covered = <(int, int)>{};
      for (final p in f.ops.whereType<OpPoly>()) {
        if (p.points.length != 8) continue;
        final xs = [p.points[0], p.points[2], p.points[4], p.points[6]];
        final ys = [p.points[1], p.points[3], p.points[5], p.points[7]];
        final wPoly = xs.reduce(math.max) - xs.reduce(math.min);
        final hPoly = ys.reduce(math.max) - ys.reduce(math.min);
        // Закрытая клетка — скошенный квадрат заливки 0; открытые
        // (пустые и пронумерованные) рисуются плоскими квадратами
        // заливки 1, окантовка поля тонкая.
        if (wPoly <= 10 || hPoly <= 10 || p.fill != 0) continue;
        final cx = (p.points[0] + p.points[2] + p.points[4] + p.points[6]) / 4;
        final cy = (p.points[1] + p.points[3] + p.points[5] + p.points[7]) / 4;
        final cell = cellAt(Offset(cx, cy));
        if (cell != null && !nums.containsKey(cell)) covered.add(cell);
      }
      return (nums, covered);
    }

    Iterable<(int, int)> neighbours((int, int) cell) sync* {
      for (var dr = -1; dr <= 1; dr++) {
        for (var dc = -1; dc <= 1; dc++) {
          if (dc == 0 && dr == 0) continue;
          final c = cell.$1 + dc, r = cell.$2 + dr;
          if (c >= 0 && c < w && r >= 0 && r < h) yield (c, r);
        }
      }
    }

    void flag((int, int) cell) {
      if (!flagged.add(cell)) return;
      oracle.tap(
        center(cell.$1, cell.$2).dx.round(),
        center(cell.$1, cell.$2).dy.round(),
        right: true,
      );
      taps.add(_tap(center(cell.$1, cell.$2), secondary: true));
    }

    void clear((int, int) cell) {
      oracle.tap(
        center(cell.$1, cell.$2).dx.round(),
        center(cell.$1, cell.$2).dy.round(),
      );
      taps.add(_tap(center(cell.$1, cell.$2)));
    }

    var guard = 0;
    while (guard++ < 300) {
      if (oracle.status == 1) break;
      final (nums, covered) = read();
      Set<(int, int)> unknown(Set<(int, int)> cells) =>
          cells.where(covered.contains).where((c) => !flagged.contains(c)).toSet();
      var progressed = false;
      final constraints = <(Set<(int, int)>, int)>[];
      for (final e in nums.entries) {
        final around = neighbours(e.key).toSet();
        final hidden = unknown(around);
        if (hidden.isEmpty) continue;
        final need = e.value - around.where(flagged.contains).length;
        if (need == 0) {
          hidden.forEach(clear);
          progressed = true;
        } else if (need == hidden.length) {
          hidden.forEach(flag);
          progressed = true;
        } else {
          constraints.add((hidden, need));
        }
      }
      if (progressed) continue;
      // Правило подмножеств: A ⊂ B → у B\A ровно n(B)−n(A) мин.
      var fired = false;
      for (final (a, na) in constraints) {
        for (final (b, nb) in constraints) {
          if (a.length >= b.length || !b.containsAll(a)) continue;
          final rest = b.difference(a);
          final need = nb - na;
          if (need == 0) {
            rest.forEach(clear);
            fired = true;
          } else if (need == rest.length) {
            rest.forEach(flag);
            fired = true;
          }
        }
      }
      if (!fired) throw StateError('Mines: rules stuck — pick another seed');
    }
    if (oracle.status != 1) throw StateError('Mines: not solved');
    return SoftScript(taps: taps);
  }
}

// ── Колышки: перебор прыжков ─────────────────────────────────────────────

class _PegsPlayer extends SoftEntryPlayer {
  @override
  SoftScript moves(TathamEngine oracle, String params, int seed) {
    final index = oracle.indexOf('Pegs');
    if (!oracle.start(index, params, seed)) {
      throw StateError('Pegs: deal rejected');
    }
    final frame = PuzzleFrame.parse(oracle.draw());
    // Колышки — круги r=11; дырка — маленький круг r=8 заливки 2 без круга
    // r=11. Поле «random» имеет СЛУЧАЙНУЮ форму: действующие клетки — это
    // колышки плюс дырки, а не полный прямоугольник.
    final circles = frame.ops.whereType<OpCircle>().toList();
    final pegCenters = [
      for (final c in circles)
        if (c.r == 11) Offset(c.cx.toDouble(), c.cy.toDouble()),
    ];
    final holeCenters = [
      for (final c in circles)
        if (c.r == 8 &&
            c.fill == 2 &&
            !pegCenters.any((p) => (p - Offset(c.cx.toDouble(), c.cy.toDouble())).distance < 1))
          Offset(c.cx.toDouble(), c.cy.toDouble()),
    ];
    final allCenters = [...pegCenters, ...holeCenters];
    if (allCenters.length < 4) throw StateError('Pegs: board not parsed');
    allCenters.sort((a, b) =>
        a.dy != b.dy ? a.dy.compareTo(b.dy) : a.dx.compareTo(b.dx));
    final diffs = <int>[
      for (var i = 1; i < allCenters.length; i++)
        if (allCenters[i].dy == allCenters[i - 1].dy &&
            allCenters[i].dx - allCenters[i - 1].dx > 0)
          (allCenters[i].dx - allCenters[i - 1].dx).round(),
    ];
    final spacing = diffs.reduce(math.min);
    final minX = allCenters.map((o) => o.dx).reduce(math.min);
    final minY = allCenters.map((o) => o.dy).reduce(math.min);
    (int, int) cell(Offset o) => (
          ((o.dx - minX) / spacing).round(),
          ((o.dy - minY) / spacing).round(),
        );
    Offset point((int, int) c) => Offset(
          minX + spacing * c.$1,
          minY + spacing * c.$2,
        );
    final pegs = {for (final c in pegCenters) cell(c)};
    final valid = {...pegs, for (final h in holeCenters) cell(h)};
    final seen = <Set<(int, int)>>{};
    List<((int, int), (int, int))>? solve(Set<(int, int)> board) {
      if (board.length == 1) return const [];
      if (!seen.add(board)) return null;
      for (final from in board.toList()) {
        for (final (dc, dr) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          final over = (from.$1 + dc, from.$2 + dr);
          final to = (from.$1 + 2 * dc, from.$2 + 2 * dr);
          if (!board.contains(over) ||
              board.contains(to) ||
              !valid.contains(to)) {
            continue;
          }
          final next = {...board}
            ..remove(from)
            ..remove(over)
            ..add(to);
          final rest = solve(next);
          if (rest != null) return [(from, to), ...rest];
        }
      }
      return null;
    }

    final jumps = solve(pegs);
    if (jumps == null) {
      throw StateError('Pegs: no jump sequence — pick another seed');
    }
    return SoftScript(taps: [
      for (final (from, to) in jumps) _drag(point(from), point(to)),
    ]);
  }
}

// ── Одинаковые: поиск полной очистки на самом движке ─────────────────────

class _SameGamePlayer extends SoftEntryPlayer {
  @override
  SoftScript moves(TathamEngine oracle, String params, int seed) {
    final index = oracle.indexOf('Same Game');
    if (!oracle.start(index, params, seed)) {
      throw StateError('Same Game: deal rejected');
    }
    // Модель кадра и движок на поле одинаковы: группа снимается ДВУМЯ
    // касаниями (выбор + sel_movedesc), поэтому поиск идёт по живым
    // снапшотам движка — никакой своей механики на стороне.
    Map<(int, int), int> cells(PuzzleFrame f) => {
          for (final r in f.ops.whereType<OpRect>())
            if (r.colour != 0 && r.w >= 30 && r.h >= 30)
              (
                ((r.x - 16) / 32).floor(),
                ((r.y - 16) / 32).floor(),
              ): r.colour,
        };
    List<(int, int)> groupOf(Map<(int, int), int> board, (int, int) at) {
      final colour = board[at];
      final seen = <(int, int)>{at};
      final stack = [at];
      final out = <(int, int)>[];
      while (stack.isNotEmpty) {
        final (c, r) = stack.removeLast();
        out.add((c, r));
        for (final (dc, dr) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          final n = (c + dc, r + dr);
          if (board[n] == colour && seen.add(n)) stack.add(n);
        }
      }
      return out;
    }

    Offset point((int, int) cell) =>
        Offset(16 + 32.0 * cell.$1 + 16, 16 + 32.0 * cell.$2 + 16);

    final visited = <String>{};
    List<(int, int)>? search() {
      if (oracle.status == 1) return const [];
      final board = cells(PuzzleFrame.parse(oracle.draw()));
      final signature = (board.entries.toList()
            ..sort((a, b) => a.key.$1 != b.key.$1
                ? a.key.$1.compareTo(b.key.$1)
                : a.key.$2.compareTo(b.key.$2)))
          .map((e) => '${e.key.$1},${e.key.$2}:${e.value}')
          .join(';');
      if (!visited.add(signature)) return null;
      if (visited.length > 60000) {
        throw StateError('Same Game: search budget — pick another seed');
      }
      final seen = <(int, int)>{};
      final options = <(int, int)>[];
      for (final at in board.keys) {
        if (seen.contains(at)) continue;
        final group = groupOf(board, at);
        seen.addAll(group);
        if (group.length < 2) continue;
        group.sort((a, b) => a.$1 != b.$1
            ? a.$1.compareTo(b.$1)
            : b.$2.compareTo(a.$2));
        options.add(group.first);
      }
      // Сначала крупные группы.
      options.sort(
        (a, b) => groupOf(board, b).length.compareTo(groupOf(board, a).length),
      );
      for (final at in options) {
        final snapshot = oracle.saveGame();
        final target = point(at);
        oracle.tap(target.dx.round(), target.dy.round());
        oracle.tap(target.dx.round(), target.dy.round());
        final rest = search();
        if (rest != null) return [at, ...rest];
        if (snapshot == null || !oracle.restoreGame(index, snapshot)) {
          throw StateError('Same Game: cannot roll back the search');
        }
      }
      return null;
    }

    final sequence = search();
    if (sequence == null) {
      throw StateError('Same Game: no clearing sequence — pick another seed');
    }
    // После поиска движок откатан на старт: повторяем для проверки.
    if (!oracle.start(index, params, seed)) {
      throw StateError('Same Game: deal rejected on replay');
    }
    final taps = <SoftTap>[
      for (final at in sequence) _tap(point(at), taps: 2),
    ];
    for (final tap in taps) {
      oracle.tap(tap.at.dx.round(), tap.at.dy.round());
      oracle.tap(tap.at.dx.round(), tap.at.dy.round());
    }
    if (oracle.status != 1) {
      throw StateError('Same Game: sequence failed on the engine');
    }
    return SoftScript(taps: taps);
  }
}

// ── Наводние: жадный выбор цвета, повтор по модели ───────────────────────

class _FloodPlayer extends SoftEntryPlayer {
  @override
  SoftScript moves(TathamEngine oracle, String params, int seed) {
    final index = oracle.indexOf('Flood');
    if (!oracle.start(index, params, seed)) {
      throw StateError('Flood: deal rejected');
    }
    final frame = PuzzleFrame.parse(oracle.draw());
    final xs = <int>{
      for (final r in frame.ops.whereType<OpRect>())
        if (r.w == r.h && r.w >= 24 && r.w <= 40 && r.colour != 0 && r.colour != 1)
          r.x,
    }.toList()
      ..sort();
    final ys = <int>{
      for (final r in frame.ops.whereType<OpRect>())
        if (r.w == r.h && r.w >= 24 && r.w <= 40 && r.colour != 0 && r.colour != 1)
          r.y,
    }.toList()
      ..sort();
    if (xs.isEmpty || ys.isEmpty) throw StateError('Flood: no grid');
    final spacing = xs.length > 1 ? xs[1] - xs[0] : 32;
    final grid = List.generate(
      ys.length,
      (r) => List.generate(xs.length, (c) => 0),
    );
    for (final r in frame.ops.whereType<OpRect>()) {
      if (r.w == r.h && r.w >= 24 && r.w <= 40 && r.colour != 0 && r.colour != 1) {
        final c = ((r.x - xs.first) / spacing).round();
        final row = ((r.y - ys.first) / spacing).round();
        grid[row][c] = r.colour;
      }
    }
    Set<(int, int)> areaOf(List<List<int>> g) {
      final colour = g[0][0];
      final seen = <(int, int)>{(0, 0)};
      final stack = [(0, 0)];
      while (stack.isNotEmpty) {
        final (c, r) = stack.removeLast();
        for (final (dc, dr) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          final c2 = c + dc, r2 = r + dr;
          if (c2 < 0 || c2 >= g[0].length || r2 < 0 || r2 >= g.length) {
            continue;
          }
          if (g[r2][c2] == colour && seen.add((c2, r2))) {
            stack.add((c2, r2));
          }
        }
      }
      return seen;
    }

    List<List<int>> flood(List<List<int>> g, int colour) {
      final area = areaOf(g);
      return [
        for (var r = 0; r < g.length; r++)
          [
            for (var c = 0; c < g[r].length; c++)
              area.contains((c, r)) ? colour : g[r][c],
          ],
      ];
    }

    Offset point((int, int) cell) => Offset(
          xs.first + spacing * cell.$1 + spacing / 2,
          ys.first + spacing * cell.$2 + spacing / 2,
        );

    // Жадный выбор: цвет с максимальным приростом области.
    final taps = <SoftTap>[];
    var board = grid;
    var guard = 0;
    while (guard++ < 200) {
      final area = areaOf(board);
      if (area.length == board.length * board[0].length) break;
      final gain = <int, int>{};
      for (final (c, r) in area) {
        for (final (dc, dr) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          final c2 = c + dc, r2 = r + dr;
          if (c2 < 0 || c2 >= board[0].length || r2 < 0 || r2 >= board.length) {
            continue;
          }
          if (area.contains((c2, r2))) continue;
          gain[board[r2][c2]] = (gain[board[r2][c2]] ?? 0) + 1;
        }
      }
      if (gain.isEmpty) throw StateError('Flood: strategy stuck');
      // Метрика — размер области ПОСЛЕ заливки, а не соседние клетки цвета.
      final scored = {
        for (final colour in gain.keys)
          colour: areaOf(flood(board, colour)).length,
      };
      final colour = scored.entries
          .reduce((a, b) => b.value > a.value ? b : a)
          .key;
      // Тычок в клетку этого цвета вне области: движок заливает её цветом.
      (int, int)? target;
      outer:
      for (var r = 0; r < board.length; r++) {
        for (var c = 0; c < board[r].length; c++) {
          if (board[r][c] == colour && !area.contains((c, r))) {
            target = (c, r);
            break outer;
          }
        }
      }
      if (target == null) throw StateError('Flood: colour vanished');
      taps.add(_tap(point(target)));
      board = flood(board, colour);
    }
    // Проверка последовательности на самом движке.
    for (final tap in taps) {
      oracle.tap(tap.at.dx.round(), tap.at.dy.round());
    }
    if (oracle.status != 1) {
      throw StateError('Flood: greedy lost — pick another seed');
    }
    return SoftScript(taps: taps);
  }
}

// ── Инерция: лучевой поиск по слайдам ────────────────────────────────────

class _InertiaPlayer extends SoftEntryPlayer {
  static const _dirs = [
    ('cursor-left', -1, 0),
    ('cursor-right', 1, 0),
    ('cursor-up', 0, -1),
    ('cursor-down', 0, 1),
    ('cursor-up-left', -1, -1),
    ('cursor-up-right', 1, -1),
    ('cursor-down-left', -1, 1),
    ('cursor-down-right', 1, 1),
  ];

  @override
  SoftScript moves(TathamEngine oracle, String params, int seed) {
    final index = oracle.indexOf('Inertia');
    if (!oracle.start(index, params, seed)) {
      throw StateError('Inertia: deal rejected');
    }
    final frame = PuzzleFrame.parse(oracle.draw());
    final clips = [for (final k in frame.ops.whereType<OpClip>()) (k.x, k.y)];
    if (clips.isEmpty) throw StateError('Inertia: no grid');
    final xs = clips.map((k) => k.$1).toSet().toList()..sort();
    final ys = clips.map((k) => k.$2).toSet().toList()..sort();
    (int, int) cellAt(double x, double y) {
      var best = (0, 0);
      var dist = double.infinity;
      for (var r = 0; r < ys.length; r++) {
        for (var c = 0; c < xs.length; c++) {
          final d = math.pow(x - xs[c], 2) + math.pow(y - ys[r], 2);
          if (d < dist) {
            dist = d.toDouble();
            best = (c, r);
          }
        }
      }
      return best;
    }

    final walls = <(int, int)>{};
    final mines = <(int, int)>{};
    final stops = <(int, int)>{};
    final gems = <(int, int)>[];
    (int, int)? player;
    for (final op in frame.ops) {
      switch (op) {
        case OpRect(:final x, :final y, :final w, :final h, :final colour)
            when w >= 24 && h >= 24 && colour == 8:
          walls.add(cellAt(x - 3.0, y - 3.0));
        case OpCircle(:final cx, :final cy, :final r, :final fill)
            when r == 13 && fill == -1:
          stops.add(cellAt(cx - 16.0, cy - 16.0));
        case OpCircle(:final cx, :final cy, :final r, :final fill)
            when r == 10 && fill == 6:
          mines.add(cellAt(cx - 16.0, cy - 16.0));
        case OpCircle(:final cx, :final cy, :final r, :final fill)
            when r == 10 && fill == 4:
          player = cellAt(cx - 16.0, cy - 16.0);
        case OpPoly(:final fill, :final outline, :final points)
            when fill == 7 && outline == 1 && points.length == 8:
          gems.add(cellAt(
            points[0] - 16.0,
            points[1] + 11.0 - 16.0,
          ));
        default:
          break;
      }
    }
    if (player == null) throw StateError('Inertia: player not found');
    final w = xs.length, h = ys.length;
    final gemIndex = {for (final (i, g) in gems.indexed) g: i};
    // Слайд направления: конечная клетка и собранные алмазы; мина — смерть.
    ((int, int), int, bool) slide((int, int) from, int dc, int dr, int mask) {
      var (x, y) = from;
      while (true) {
        final nx = x + dc, ny = y + dr;
        if (nx < 0 || nx >= w || ny < 0 || ny >= h || walls.contains((nx, ny))) {
          return ((x, y), mask, false);
        }
        x = nx;
        y = ny;
        final g = gemIndex[(x, y)];
        if (g != null) mask |= 1 << g;
        if (mines.contains((x, y))) return ((x, y), mask, true);
        if (stops.contains((x, y))) return ((x, y), mask, false);
      }
    }

    final full = (1 << gems.length) - 1;
    int popcount(int v) {
      var n = 0;
      while (v != 0) {
        n += v & 1;
        v >>= 1;
      }
      return n;
    }

    var beam = <((int, int), int, List<String>)>{(player, 0, <String>[])};
    List<String>? answer;
    var guard = 0;
    while (answer == null && beam.isNotEmpty && guard++ < 400) {
      final next = <((int, int), int), List<String>>{};
      outer:
      for (final (pos, mask, path) in beam) {
        for (final (name, dc, dr) in _dirs) {
          final (landing, mask2, dead) = slide(pos, dc, dr, mask);
          if (dead || landing == pos) continue;
          final path2 = [...path, name];
          if (mask2 == full) {
            answer = path2;
            break outer;
          }
          final key = (landing, mask2);
          final old = next[key];
          if (old == null || path2.length < old.length) next[key] = path2;
        }
      }
      if (answer != null) break;
      final entries = next.entries.toList()
        ..sort((a, b) {
          final cmp = popcount(full & ~a.key.$2).compareTo(popcount(full & ~b.key.$2));
          return cmp != 0 ? cmp : a.value.length.compareTo(b.value.length);
        });
      beam = {
        for (final e in entries.take(600)) (e.key.$1, e.key.$2, e.value),
      };
    }
    if (answer == null) throw StateError('Inertia: no tour — pick another seed');
    return SoftScript(arrows: answer);
  }
}

// ── Отгадка: мастермайнд по точкам ответа ────────────────────────────────

class _GuessPlayer extends SoftEntryPlayer {
  @override
  SoftScript moves(TathamEngine oracle, String params, int seed) {
    final dims = RegExp(r'c(\d+)p(\d+)g(\d+)').firstMatch(params)!;
    final colours = int.parse(dims[1]!);
    final pegs = int.parse(dims[2]!);
    final index = oracle.indexOf('Guess');
    if (!oracle.start(index, params, seed)) {
      throw StateError('Guess: deal rejected');
    }
    // Геометрия: пеги рядов — круги r=15 у правой части (у образцов цвета
    // слева тот же радиус — отсекаем по x). Активный ряд 0 — ВЕРХНИЙ
    // (y = base), следующий на spacing ниже; точки ответа у ряда — кружки
    // r=5 на y = rowY ± 7.
    final frame = PuzzleFrame.parse(oracle.draw());
    final rowYs = <int>{
      for (final c in frame.ops.whereType<OpCircle>())
        if (c.r == 15 && c.cx > 60) c.cy,
    }.toList()
      ..sort();
    if (rowYs.isEmpty) throw StateError('Guess: no guess rows');
    final base = rowYs.first;
    final spacing = rowYs.length > 1 ? rowYs[1] - base : 35;
    final hintX = {
      for (final c in frame.ops.whereType<OpCircle>())
        if (c.r == 5) c.cx,
    }.reduce(math.max);

    var pool = <List<int>>[
      for (var i = 0; i < math.pow(colours, pegs); i++)
        [
          for (var p = 0, v = i; p < pegs; p++, v ~/= colours) v % colours + 1,
        ],
    ];
    (int, int) score(List<int> a, List<int> b) {
      var black = 0;
      final restA = <int>[], restB = <int>[];
      for (var i = 0; i < pegs; i++) {
        if (a[i] == b[i]) {
          black++;
        } else {
          restA.add(a[i]);
          restB.add(b[i]);
        }
      }
      var white = 0;
      final used = List.filled(restB.length, false);
      for (final x in restA) {
        for (var j = 0; j < restB.length; j++) {
          if (!used[j] && restB[j] == x) {
            used[j] = true;
            white++;
            break;
          }
        }
      }
      return (black, white);
    }

    final palette = oracle.colours;
    final taps = <SoftTap>[];
    var rowY = base;
    var guard = 0;
    while (guard++ < 40) {
      final guess = pool.first;
      taps.addAll([for (final colour in guess) _key(colour)]);
      taps.add(_tap(Offset(hintX.toDouble(), rowY.toDouble() - 7)));
      for (final colour in guess) {
        oracle.key('0'.codeUnitAt(0) + colour);
      }
      oracle.tap(hintX, rowY - 7);
      if (oracle.status == 1) return SoftScript(taps: taps);
      // Точки ответа последнего ряда: тёмная — цвет на месте, светлая — не там.
      final feedback = PuzzleFrame.parse(oracle.draw());
      var black = 0, white = 0;
      for (final c in feedback.ops.whereType<OpCircle>()) {
        if (c.r != 5 || (c.cy - rowY).abs() > 12) continue;
        final rgb = c.fill >= 0 && c.fill < palette.length
            ? palette[c.fill]
            : const [128, 128, 128];
        final lum = rgb[0] + rgb[1] + rgb[2];
        if (lum < 200) {
          black++;
        } else if (lum > 500) {
          white++;
        }
      }
      pool = [
        for (final candidate in pool)
          if (score(candidate, guess) == (black, white)) candidate,
      ];
      if (pool.isEmpty) throw StateError('Guess: inconsistent feedback');
      rowY += spacing;
    }
    throw StateError('Guess: out of guesses');
  }
}
