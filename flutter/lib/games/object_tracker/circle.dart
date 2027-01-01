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
  });

  factory TrackerCircle.deal(String seed, int requestedLevel, int index) {
    final level = math.max(1, requestedLevel);
    final round = generateObjectTrackerRound(
      index == 0 ? seed : '$seed#$index',
      level,
      load: (
        objects: trackerBalls(level),
        targets: trackerTargets(level),
        speed: trackerCircleSpeed(level, index),
        durationMs: trackerCircleMs(level),
      ),
    );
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
