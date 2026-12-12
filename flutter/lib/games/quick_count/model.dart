/// ПРАВИЛА «БЫСТРОГО СЧЁТА» — перенос из frontend/app/games/quick-count.tsx.
///
/// Точки вспыхивают на мгновение, и надо назвать, сколько их было. Лестница
/// растит три оси по очереди: объём (точек больше), скорость (показ короче) и —
/// с 32-го уровня — ЗАДЕРЖКУ: пауза между исчезновением точек и появлением
/// кнопок, когда число надо продержать в уме.
///
/// 🔴 ЧТО ЗДЕСЬ ПРАВИЛО, А НЕ ВЁРСТКА. Окно ответов и раскладка точек —
/// ПРАВИЛА, и перенесены как правила:
/// · окно из шести чисел подряд не должно выдавать ответ. Замер 17.09.2026
///   показал, что окно вокруг ответа его выдавало: игрок, запомнивший для
///   каждого окна самый частый ответ, угадывал 45 % при потолке 33 %. Теперь,
///   если все возможные ответы уровня помещаются в окно, окно накрывает их
///   целиком, а сдвиг выбирает лишь начало. Проба это МЕРЯЕТ перебором.
/// · раскидывание точек держит отступ от края и зазор между точками: от них
///   зависит, читается ли картинка как отдельные точки, а не как пятно.
library;

import 'dart:math' as math;

/// Standard levels selected for the shared memory trail.
const quickCountTrailLevels = [1, 2, 3, 6, 11, 16, 21, 26, 31];

/// Больше двадцати точек на экране телефона не различить — потолок задачи.
const int maxDots = 20;

/// Уровень, на котором кончаются оси «объём» и «скорость». Дальше растёт задержка.
const int volumeSpeedEnd = 31;

/// Сколько чисел показывается в ряду ответов. Шесть — не украшение: каркас
/// держит по краям слота 66 точек, и на экране 360 в ряд влезает по три кнопки.
const int answerMax = 6;

const int bossEvery = 3;
const int trialsPerRound = 12;

/// Уровень взят при точности не ниже 80 % за двенадцать проб.
const double passAccuracyPercent = 80;

/// First level for each board size. Keep the table in sync with the web game.
const _gridStages = [(1, 3), (6, 4), (11, 5), (16, 6), (21, 7), (26, 8), (31, 9)];

int quickCountGridSide(int level) {
  for (final (firstLevel, side) in _gridStages.reversed) {
    if (level >= firstLevel) return side;
  }
  return _gridStages.first.$2;
}

class LevelParams {
  const LevelParams({required this.minN, required this.maxN, required this.exposureMs, required this.holdMs});
  final int minN, maxN, exposureMs, holdMs;

  @override
  bool operator ==(Object other) =>
      other is LevelParams &&
      other.minN == minN &&
      other.maxN == maxN &&
      other.exposureMs == exposureMs &&
      other.holdMs == holdMs;

  @override
  int get hashCode => Object.hash(minN, maxN, exposureMs, holdMs);

  @override
  String toString() => '$minN..$maxN/$exposureMs/$holdMs';
}

/// Сколько миллисекунд точки на экране. 🔴 ЗАДАЧА 62888e28 (13.11.2026): на 5-м уровне Денис ошибся
/// 5 раз из 7 — «очень быстро, не успеваю». Было `max(300, 900 − 40·L)`: 860 мс на L1 и 700 на L5 при
/// 5–8 точках, а пол 300 мс достигался уже на L15, и ещё 26 уровней скорость стояла. Стало линейно
/// от 1300 мс (L1) до 300 мс (L41, где кончается лестница скорости, `quickCountLevels`): L1…L5 —
/// 1300…1200 мс, то есть не меньше 1200, дальше ровно −25 мс за уровень. Показ растёт плавно и без
/// плато; пол 300 мс — предел различимости вспышки, не потолок лестницы (рядом растут задержка и
/// приманки). Правка — только Flutter: веб-копия игры под нативной оболочкой не играется.
int exposureMsFor(int level) => math.max(300, 1325 - level * 25);

/// ⚠️ Потолок держит ОБЕ границы: раньше нижняя росла без потолка и с L40
/// обгоняла верхнюю — на 45-м кнопок не оставалось ни одной, партия вставала.
LevelParams levelParams(int level) {
  final spread = 2 + (level / 5).floor();
  final wanted = 3 + ((level - 1) / 2).floor();
  final maxN = math.min(maxDots, wanted + spread);
  final minN = math.max(2, math.min(wanted, maxN - 2));
  return LevelParams(
    minN: minN,
    maxN: maxN,
    exposureMs: exposureMsFor(level),
    holdMs: math.min(2000, math.max(0, (level - volumeSpeedEnd) * 200)),
  );
}

/// Докуда лестница реально растёт — СЧИТАЕТСЯ из levelParams, а не вписано числом:
/// иначе следующая правка параметров разошлась бы с подписью молча.
final int quickCountLevels = (() {
  var last = 1;
  var prev = levelParams(1);
  for (var l = 2; l <= 200; l += 1) {
    final current = levelParams(l);
    if (current != prev) {
      last = l;
      prev = current;
    }
  }
  return last;
})();

// ─────── Вспышки-приманки — с 42-го уровня, без потолка (задача 7f81fbc6) ───────
//
// 🔴 ПОТОЛКА НЕТ (правило Дениса 06.09.2026). К 41-му все три оси лестницы на верху: точек
// 18–20 (`maxDots`), показ 300 мс, задержка 2 с (`quickCountLevels` = 41) — и лестница стояла
// на жёстком пределе: номер уровня выше 41-го не рос вовсе. Свободны оси 4, 5, 7 и 9 (реф
// раздела, §R). С 42-го проба — СЕРИЯ вспышек: одна своего цвета, остальные — приманки другого
// цвета, своя стоит в серии на случайном месте (ось 9). Считать только свои (ось 5 — отвлечение).
// Растут две вещи:
// · цвет приманок сходится к своему (ось 7 — сходство) — но до ПОЛА различимости
//   `qcDecoyColorFloor`, а не до нуля. Без пола к ~110-му цвета совпали бы до пикселя: соседние
//   уровни одинаковы, а проба — монетка «какая из вспышек моя». Пол — восприятие, а не потолок:
//   рядом с ним стоит живая ось;
// · число приманок — живая ось без предела: в среднем на одну больше каждые `qcDecoyEvery`
//   уровней. Дробная часть разыгрывается в каждой пробе, поэтому среднее растёт на КАЖДОМ
//   уровне и соседние уровни не совпадают никогда.
// Уровни 1…41 — прежние, байт в байт: приманки тянутся из генератора после всего остального.

/// Первый уровень со вспышками-приманками.
const int qcDecoysFrom = 42;

/// Во сколько раз сокращается остаток пути цвета приманок к полу с каждым уровнем выше 42-го.
const double qcDecoyRatio = 0.92;

/// Ниже этой доли пути от своего цвета к оранжевому цвет приманок не подходит: дальше вспышки
/// по цвету не различить, и ступень перестала бы быть проходимой.
const double qcDecoyColorFloor = 0.25;

/// Через сколько уровней в среднем прибавляется ещё одна приманка.
const double qcDecoyEvery = 8;

/// Пауза между вспышками серии, мс.
const int qcFlashGapMs = 400;

bool qcDecoys(int level) => level >= qcDecoysFrom;

/// Насколько цвет приманок далёк от своего: 1 на 42-м (оранжевый), дальше к полу 0,25 —
/// строго ближе на каждом уровне, но никогда не ниже пола.
double qcDecoySpread(int level) => level <= qcDecoysFrom
    ? 1
    : qcDecoyColorFloor + (1 - qcDecoyColorFloor) * math.pow(qcDecoyRatio, level - qcDecoysFrom).toDouble();

/// Среднее число приманок в пробе: 1 на 42-м и +1/8 за каждый уровень выше — без предела.
double qcDecoyMean(int level) => level < qcDecoysFrom ? 0 : 1 + (level - qcDecoysFrom) / qcDecoyEvery;

/// Сколько приманок в этой пробе: целая часть среднего всегда, ещё одна — с вероятностью дробной.
int qcDrawDecoys(int level, math.Random rnd) {
  final mean = qcDecoyMean(level);
  final whole = mean.floor();
  return whole + (rnd.nextDouble() < mean - whole ? 1 : 0);
}

/// Полный набор возможных кнопок: весь диапазон уровня плюс запас с обеих сторон.
List<int> answerChoices(LevelParams p) {
  final lo = math.max(1, p.minN - 2);
  final hi = p.maxN + 2;
  return List<int>.generate(hi - lo + 1, (i) => lo + i);
}

/// Окно из шести чисел подряд. Верный ответ ВСЕГДА внутри окна, но положение
/// задаётся сдвигом, а не центром: окно «n−3…n+3» раздавало бы ответ даром.
List<int> answerWindow(LevelParams p, int n, int shift) {
  final all = answerChoices(p);
  if (all.length <= answerMax) return all;
  final first = all.first;
  final last = all.last;
  final place = ((shift % answerMax) + answerMax) % answerMax;
  final from = math.max(first, p.maxN - answerMax + 1);
  final to = math.min(p.minN, last - answerMax + 1);
  if (from <= to) {
    final start = from + (place % (to - from + 1));
    return List<int>.generate(answerMax, (i) => start + i);
  }
  var lo = n - place;
  if (lo < first) lo = first;
  if (lo + answerMax - 1 > last) lo = last - answerMax + 1;
  return List<int>.generate(answerMax, (i) => lo + i);
}

/// Бросок для положения окна. Тянется ОДИН раз на пробу: иначе кнопки
/// перескакивали бы при каждой перерисовке, пока человек целится.
int rollWindowShift(math.Random rnd) => rnd.nextInt(answerMax);

class Dot {
  const Dot(this.x, this.y);
  final double x, y;
}

/// Раскидать n точек без наложения: отступ от края `r+8`, зазор между точками
/// `r*2.4`, не больше 60 попыток на точку — чтобы не зависнуть на тесном поле.
/// ⚠️ На тесном поле запасной путь ставит точку куда придётся: замер веба
/// (20 точек на 200×160, r=18) — 1539 слишком близких пар из 40 раздач.
/// Поэтому поле обязано быть достаточным, а не «как получится».
List<Dot> scatterDots(int n, double w, double h, double r, math.Random rnd) {
  final dots = <Dot>[];
  final pad = r + 8;
  double rx() => pad + rnd.nextDouble() * math.max(1, w - pad * 2);
  double ry() => pad + rnd.nextDouble() * math.max(1, h - pad * 2);
  for (var i = 0; i < n; i += 1) {
    var placed = false;
    for (var attempt = 0; attempt < 60 && !placed; attempt += 1) {
      final x = rx();
      final y = ry();
      final ok = dots.every((d) => math.sqrt(math.pow(d.x - x, 2) + math.pow(d.y - y, 2)) >= r * 2.4);
      if (ok) {
        dots.add(Dot(x, y));
        placed = true;
      }
    }
    if (!placed) dots.add(Dot(rx(), ry()));
  }
  return dots;
}

/// Насколько часто угадает игрок, запомнивший для каждого окна самый частый
/// ответ. Считается точным перебором всех n и всех сдвигов — тем же способом,
/// которым мерили утечку в вебе. Потолок честной игры — 1 / (число возможных).
double windowGuessRate(LevelParams p) {
  final byWindow = <String, Map<int, int>>{};
  var total = 0;
  for (var n = p.minN; n <= p.maxN; n += 1) {
    for (var shift = 0; shift < answerMax; shift += 1) {
      final key = answerWindow(p, n, shift).join(',');
      final m = byWindow.putIfAbsent(key, () => <int, int>{});
      m[n] = (m[n] ?? 0) + 1;
      total += 1;
    }
  }
  var best = 0;
  for (final m in byWindow.values) {
    best += m.values.reduce(math.max);
  }
  return best / total;
}

// ─────────────────────── Раскладка ряда ответов (ПРАВИЛО) ───────────────────
//
// 🔴 СТОЛБЦЫ СЧИТАЮТСЯ ОТ САМОГО УЗКОГО ЭКРАНА, А НЕ ОТ ТЕКУЩЕГО. Иначе на 390
// выходит два ряда, на 360 — три, и полоса ответа прыгает при переходе между
// телефонами. Замер веба 09.09.2026: 133 точки на 390 против 193 на 360 — и это
// раздражало в «Зарядке», где игры идут одна за другой. Числа взяты у соседнего
// раздела («Внимание», ANSWER_BAR_H = 120), чтобы разделы не разъехались между собой.
//
// ⚠️ Когда вторая перенесённая игра раздела попросит те же числа — переехать в
// общий слой. Пока пользователь один, и копия была бы хуже общего места.

const double gutterBoth = 132;
const double btnGap = 8;
const double minTap = 48;
const double searchBarH = 120;
const double minScreenW = 320;

class AnswerGrid {
  const AnswerGrid({required this.cols, required this.rows, required this.size});
  final int cols, rows;

  /// Сторона кнопки: квадрат, чтобы цифра стояла в центре.
  final double size;
}

AnswerGrid answerGrid(int count, double screenW) {
  final n = math.max(1, math.min(count, answerMax));
  final narrow = minScreenW - gutterBoth;
  final cols = math.max(1, ((narrow + btnGap) / (minTap + btnGap)).floor());
  final rows = (n / cols).ceil();
  final screen = screenW.isFinite && screenW >= minScreenW ? screenW : minScreenW;
  final free = screen - gutterBoth;
  final byWidth = ((free - (cols - 1) * btnGap) / cols).floorToDouble();
  final byHeight = ((searchBarH - 16 - (rows - 1) * btnGap) / rows).floorToDouble();
  return AnswerGrid(cols: cols, rows: rows, size: math.max(minTap, math.min(byWidth, byHeight)));
}
