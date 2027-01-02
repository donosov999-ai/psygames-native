import 'dart:math' as math;

import 'model.dart';

/// РЕЖИМ «ВРАЗБРОС» (Денис 02.01.2027, задача 09aa6496): шары без клеток и новые задания.
///
/// 🔴 СЛОЖНОСТЬ РАСТЁТ ЗАДАНИЕМ, А НЕ ОДНОЙ СКОРОСТЬЮ. На «Сетке» к 41-му уровню 18–20 точек
/// гаснут за 0,3 с — сосчитать их нельзя, остаётся угадывать. Здесь показ не короче 0,35 с и
/// подходит к этому полу всё медленнее, а меняется сам вопрос.
enum CountLayout { grid, free }

enum CountTask {
  /// Сколько было шаров.
  count,

  /// Сколько было шаров названного цвета.
  colour,

  /// Какого цвета больше.
  more,

  /// Сколько всего в двух вспышках.
  sum,
}

/// С каких уровней приходят задания.
const int freeColourFrom = 8, freeMoreFrom = 14, freeSumFrom = 20;

/// Ошибок, после которых порог 80 % из двенадцати проб уже не взять.
const int qcWrongLimit = 3;

LevelParams freeParams(int level) {
  final n = math.max(1, level);
  // Число шаров останавливается на 12–18: больше на экране телефона не различить.
  final volume = levelParams(math.min(n, 20));
  return LevelParams(
    minN: volume.minN,
    maxN: volume.maxN,
    exposureMs: n <= 28 ? 1325 - n * 25 : (350 + 275 * math.pow(0.97, n - 28)).round(),
    holdMs: math.min(1500, math.max(0, (n - 30) * 100)),
  );
}

List<CountTask> freeTasks(int level) => [
  CountTask.count,
  if (level >= freeColourFrom) CountTask.colour,
  if (level >= freeMoreFrom) CountTask.more,
  if (level >= freeSumFrom) CountTask.sum,
];

/// Одна проба: что вспыхнет и что спросят.
class CountDraw {
  const CountDraw({
    required this.task,
    required this.own,
    required this.other,
    required this.correct,
    required this.window,
    this.amber = false,
  });

  final CountTask task;

  /// Шары первого и второго цвета по вспышкам.
  final List<int> own, other;

  /// Верный ответ; у «какого больше» 0 — фиолетовых, 1 — янтарных.
  final int correct;
  final List<int> window;

  /// Вопрос про янтарные.
  final bool amber;

  /// Какие вспышки показать в разборе: у суммы обе, у приманок — только свою.
  List<int> get review => [
    for (var i = 0; i < own.length; i += 1)
      if (own[i] > 0) i,
  ];
}

CountDraw drawFree(int level, math.Random rnd) {
  final p = freeParams(level);
  final tasks = freeTasks(level);
  final task = tasks[rnd.nextInt(tasks.length)];
  int between(int lo, int hi) => lo + rnd.nextInt(math.max(1, hi - lo + 1));
  final total = between(math.max(5, p.minN), math.max(6, p.maxN));
  List<int> window(int lo, int hi, int n) => answerWindow(
    LevelParams(minN: lo, maxN: hi, exposureMs: 0, holdMs: 0),
    n,
    rollWindowShift(rnd),
  );
  switch (task) {
    case CountTask.count:
      final n = between(p.minN, p.maxN);
      return CountDraw(
        task: task, own: [n], other: const [0], correct: n,
        window: window(p.minN, p.maxN, n),
      );
    case CountTask.colour:
      final own = between(2, total - 2);
      final amber = rnd.nextBool();
      final asked = amber ? total - own : own;
      return CountDraw(
        task: task, own: [own], other: [total - own], correct: asked, amber: amber,
        window: window(2, math.max(6, p.maxN) - 2, asked),
      );
    case CountTask.more:
      // Разница сходится к одному шару: на первых уровнях задания она видна сразу.
      final gap = math.max(1, (total * 0.5 * math.pow(0.94, level - freeMoreFrom)).round());
      final small = math.max(1, (total - gap) ~/ 2);
      final big = small + gap;
      final amber = rnd.nextBool();
      return CountDraw(
        task: task, own: [amber ? small : big], other: [amber ? big : small],
        correct: amber ? 1 : 0, window: const [0, 1],
      );
    case CountTask.sum:
      final a = between(2, math.max(3, p.maxN ~/ 2)), b = between(2, math.max(3, p.maxN ~/ 2));
      return CountDraw(
        task: task, own: [a, b], other: const [0, 0], correct: a + b,
        window: window(4, math.max(3, p.maxN ~/ 2) * 2, a + b),
      );
  }
}

/// Места шаров «Вразброс» — доли поля. Радиус задаёт уровень, а не число шаров: иначе
/// размер подсказывал бы ответ.
double freeRadius(int level, double w, double h) =>
    (math.sqrt(w * h / math.max(6, freeParams(level).maxN)) * 0.23).clamp(13.0, 30.0);

List<Dot> freePlaces(int n, double w, double h, double r, int seed) {
  List<Dot> best = const [];
  var clean = -1.0;
  for (var attempt = 0; attempt < 24; attempt += 1) {
    final dots = scatterDots(n, w, h, r, math.Random(seed * 31 + attempt));
    var near = double.infinity;
    for (var i = 0; i < dots.length; i += 1) {
      for (var j = i + 1; j < dots.length; j += 1) {
        near = math.min(near, math.sqrt(math.pow(dots[i].x - dots[j].x, 2) + math.pow(dots[i].y - dots[j].y, 2)));
      }
    }
    if (near >= r * 2.4) return dots;
    if (near > clean) {
      clean = near;
      best = dots;
    }
  }
  return best;
}

/// Тройки для разбора ошибки: верхний из оставшихся и два ближайших к нему.
List<List<int>> countInThrees(List<Dot> dots) {
  final left = List<int>.generate(dots.length, (i) => i)
    ..sort((a, b) => dots[a].y != dots[b].y ? dots[a].y.compareTo(dots[b].y) : dots[a].x.compareTo(dots[b].x));
  final out = <List<int>>[];
  while (left.isNotEmpty) {
    final first = left.removeAt(0);
    double far(int i) => math.pow(dots[i].x - dots[first].x, 2).toDouble() + math.pow(dots[i].y - dots[first].y, 2);
    final near = List<int>.of(left)..sort((a, b) => far(a).compareTo(far(b)));
    final group = [first, ...near.take(2)];
    left.removeWhere(group.contains);
    out.add(group);
  }
  return out;
}
