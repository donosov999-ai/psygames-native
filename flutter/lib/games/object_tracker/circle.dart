import 'dart:math' as math;

import 'model.dart';

/// УРОВЕНЬ «ТРЕКЕРА» — ТРИ КРУГА (решение Дениса 02.01.2027, задача 256576e5).
///
/// 🔴 ОДИН КРУГ С ОДНОЙ ЦЕЛЬЮ УГАДЫВАЛСЯ. На уровнях 1–3 наугад проходила каждая
/// четвёртая попытка, до 9-го уровня цель была одна, круг длился три секунды, а выше
/// 41-го росла только скорость. Теперь кругов три и взять надо два, две цели — с 3-го
/// уровня, шариков до 16, целей до 7, каждый следующий круг быстрее.
///
/// Ядро `model.dart` сверено с эталоном веба и его же читает 3D-забег, поэтому прежний
/// генератор не тронут: нагрузка уровня передаётся ему сверху.
const int trackerCircles = 3;
const int trackerCirclesToWin = 2;

/// С каких уровней появляются помехи — те же числа в таблице правил уровней
/// (`frontend/src/games/object-tracker/nativeRules.ts`).
const int trackerFlashFrom = 12, trackerShutterFrom = 20, trackerSwapFrom = 30;

enum TrackerHazard { flash, shutter, swap }

/// Два режима (Денис 02.01.2027): «Вразброс» — шары едут по всему полю, «Сетка» —
/// перескакивают из клетки в соседнюю. У каждого своя лестница.
enum TrackerLayout { free, grid }

/// Ход на сетке: сколько длится один перескок вместе с остановкой.
int trackerHopMs(int level, int index) =>
    (math.max(330, 950 - (level - 1) * 14) / (1 + 0.1 * index)).round();

/// Сколько шаров (или пар) двигается за один ход.
int trackerHops(int level) => math.min(6, 1 + (level + 1) ~/ 5);

int trackerBalls(int level) => math.min(16, 5 + (level - 1) ~/ 3);

int trackerTargets(int level) => switch (level) {
  < 3 => 1,
  < 10 => 2,
  < 18 => 3,
  < 26 => 4,
  < 36 => 5,
  < 50 => 6,
  _ => 7,
};

/// Скорость круга [index] — доля поля в секунду. Каждый следующий круг быстрее на десятую.
double trackerCircleSpeed(int level, int index) {
  final base = level <= trackerLevels
      ? 0.12 + (level - 1) * 0.0045
      : 0.30 + (level - trackerLevels) * trackerSpeedPerLevelAbove;
  return base * (1 + 0.1 * index);
}

int trackerCircleMs(int level) => math.min(9000, 3600 + (level - 1) * 135);

/// Помехи круга. Первый круг всегда несёт самую новую — ту, о которой говорит карточка
/// правила; дальше по очереди. С 41-го уровня их по две сразу, с 60-го — все три.
List<TrackerHazard> trackerHazards(int level, int index) {
  final open = [
    if (level >= trackerFlashFrom) TrackerHazard.flash,
    if (level >= trackerShutterFrom) TrackerHazard.shutter,
    if (level >= trackerSwapFrom) TrackerHazard.swap,
  ];
  if (open.isEmpty) return const [];
  final many = level < 41 ? 1 : level < 60 ? 2 : 3;
  return [
    for (var k = 0; k < math.min(many, open.length); k += 1)
      open[(open.length - 1 + index + k) % open.length],
  ];
}

/// Один круг. Всё, что происходит по ходу движения, — функция времени мира: пауза,
/// пошаговый режим и возврат в начатую партию дают ту же картину.
class TrackerCircle {
  const TrackerCircle._({
    required this.round,
    required this.answer,
    required this.flashes,
    required this.shutter,
    required this.swap,
    this.grid,
  });

  factory TrackerCircle.deal(
    String seed,
    int requestedLevel,
    int index, {
    TrackerLayout layout = TrackerLayout.free,
  }) {
    final level = math.max(1, requestedLevel);
    var round = generateObjectTrackerRound(
      index == 0 ? seed : '$seed#$index',
      level,
      load: (
        objects: trackerBalls(level),
        targets: trackerTargets(level),
        speed: trackerCircleSpeed(level, index),
        durationMs: trackerCircleMs(level),
      ),
    );
    TrackerGrid? grid;
    if (layout == TrackerLayout.grid) {
      grid = TrackerGrid.deal(round, level, index);
      round = round.withTargets(round.targetIds, world: grid.worldAt(round, 0));
    }
    final hazards = trackerHazards(level, index);
    final rng = createRng('${round.seed}:$level:hazards-v1');
    final others = shuffle(rng, [
      for (final o in round.initialWorld.objects)
        if (!round.targetIds.contains(o.id)) o.id,
    ]);
    ({int at, String from, String to})? swap;
    var answer = round;
    if (hazards.contains(TrackerHazard.swap)) {
      final from = round.targetIds[randomInt(rng, 0, round.targetIds.length - 1)];
      final to = others.removeLast();
      swap = (at: (round.durationMs * 0.45).round(), from: from, to: to);
      answer = round.withTargets([
        for (final id in round.targetIds)
          if (id != from) id,
        to,
      ]..sort());
    }
    return TrackerCircle._(
      round: round,
      answer: answer,
      flashes: [
        if (hazards.contains(TrackerHazard.flash))
          for (final (k, part) in const [0.18, 0.42, 0.68].indexed)
            (at: (round.durationMs * part).round(), id: others[k % others.length]),
      ],
      shutter: hazards.contains(TrackerHazard.shutter),
      swap: swap,
      grid: grid,
    );
  }

  static const int flashMs = 420, swapMs = 1400;

  /// Полоса шторки — доли высоты поля.
  static const double shutterTop = 0.37, shutterBottom = 0.63;

  final ObjectTrackerRound round;

  /// Тот же круг с целями, которые надо назвать В КОНЦЕ: после смены цели они другие.
  final ObjectTrackerRound answer;
  final List<({int at, String id})> flashes;
  final bool shutter;
  final ({int at, String from, String to})? swap;

  /// Клетки и перескоки; `null` — режим «Вразброс».
  final TrackerGrid? grid;

  /// Мир через [ms]: на сетке — по расписанию ходов, иначе — физикой.
  TrackerWorld advance(TrackerWorld world, double ms) {
    final cells = grid;
    if (cells == null) return advanceTrackerWorld(round, world, ms);
    return cells.worldAt(round, math.min(round.durationMs.toDouble(), world.timeMs + math.max(0, ms)));
  }

  String? flashAt(double ms) {
    for (final f in flashes) {
      if (ms >= f.at && ms < f.at + flashMs) return f.id;
    }
    return null;
  }

  bool swapShown(double ms) => swap != null && ms >= swap!.at && ms < swap!.at + swapMs;

  /// Насколько закрыта шторка: 0 — открыта, 1 — закрыта. К концу круга открыта всегда.
  double shutterAt(double ms) {
    if (!shutter) return 0;
    final t = ms / round.durationMs;
    return math.min((t - 0.10) / 0.08, (0.92 - t) / 0.08).clamp(0.0, 1.0);
  }
}

/// Сетка: кто в какой клетке перед каждым ходом. Расписание известно заранее, поэтому
/// место шара — функция времени, как и все помехи.
class TrackerGrid {
  const TrackerGrid._(this.cols, this.rows, this.hopMs, this.cells);

  factory TrackerGrid.deal(ObjectTrackerRound round, int level, int index) {
    final n = round.objectCount;
    // Пустых клеток всегда больше половины занятых: есть куда прыгать.
    final (cols, rows) = n <= 8 ? (4, 4) : n <= 12 ? (4, 5) : (5, 6);
    final hopMs = trackerHopMs(level, index);
    final rng = createRng('${round.seed}:$level:grid-v1');
    var now = shuffle(rng, List<int>.generate(cols * rows, (i) => i)).sublist(0, n);
    final cells = [now];
    final targets = {
      for (var i = 0; i < n; i += 1)
        if (round.targetIds.contains(round.initialWorld.objects[i].id)) i,
    };
    final turns = round.durationMs ~/ hopMs;
    for (var turn = 0; turn < turns; turn += 1) {
      final next = List<int>.of(now);
      // busy — клетка занята ходом, near — рядом меняется местами пара: её дуги выходят
      // за свои клетки, и второй такой паре там не место.
      final busy = <int>{}, near = <int>{};
      // Цели ходят первыми через раз: стоящую на месте цель следить незачем.
      final order = shuffle(rng, List<int>.generate(n, (i) => i));
      if (turn.isEven) order.sort((a, b) => (targets.contains(a) ? 0 : 1).compareTo(targets.contains(b) ? 0 : 1));
      var left = trackerHops(level);
      for (final ball in order) {
        if (left == 0) break;
        final from = now[ball];
        if (busy.contains(from)) continue;
        for (final to in shuffle(rng, _around(from, cols, rows))) {
          final other = now.indexOf(to);
          if (busy.contains(to)) continue;
          // Меняются местами только с 10-го уровня; до него — прыжок в пустую клетку.
          if (other >= 0 && (level < 10 || near.contains(from) || near.contains(to))) continue;
          next[ball] = to;
          if (other >= 0) next[other] = from;
          busy..add(from)..add(to);
          if (other >= 0) {
            for (final cell in [from, to]) {
              near..add(cell)..addAll(_around(cell, cols, rows));
            }
          }
          left -= 1;
          break;
        }
      }
      cells.add(next);
      now = next;
    }
    return TrackerGrid._(cols, rows, hopMs, cells);
  }

  final int cols, rows, hopMs;

  /// `cells[ход][шар]` — клетка перед этим ходом; последняя строка — конец круга.
  final List<List<int>> cells;

  static List<int> _around(int cell, int cols, int rows) => [
    if (cell % cols > 0) cell - 1,
    if (cell % cols < cols - 1) cell + 1,
    if (cell >= cols) cell - cols,
    if (cell < cols * (rows - 1)) cell + cols,
  ];

  (double, double) center(int cell) => ((cell % cols + 0.5) / cols, (cell ~/ cols + 0.5) / rows);

  TrackerWorld worldAt(ObjectTrackerRound round, double ms) {
    final last = cells.length - 1;
    final turn = math.min(last, ms ~/ hopMs);
    // Две трети хода шар едет, треть стоит: остановка даёт глазу опору.
    final part = turn == last ? 0.0 : math.min(1.0, (ms - turn * hopMs) / (hopMs * 0.66));
    final ease = part * part * (3 - 2 * part);
    final from = cells[turn], to = cells[math.min(last, turn + 1)];
    return TrackerWorld(
      timeMs: ms,
      objects: [
        for (var i = 0; i < round.objectCount; i += 1)
          () {
            final (ax, ay) = center(from[i]);
            final (bx, by) = center(to[i]);
            final dx = bx - ax, dy = by - ay;
            // Пара, меняясь местами, разъезжается дугами: иначе два шара слились бы в один и
            // следить было бы не за кем. В пустую клетку шар едет прямо.
            final pair = from[i] != to[i] && from.contains(to[i]);
            final bow = pair ? math.sin(math.pi * ease) * 0.35 : 0.0;
            return TrackerObjectState(
              id: round.initialWorld.objects[i].id,
              x: ax + dx * ease - dy * rows / cols * bow,
              y: ay + dy * ease + dx * cols / rows * bow,
              vx: 0,
              vy: 0,
            );
          }(),
      ],
    );
  }
}
