/// ПРАВИЛА «ХАНОЙСКОЙ БАШНИ» — перенос `src/games/hanoi/optimal.ts` и правила
/// хода из живого экрана (`app/games/hanoi.tsx`).
///
/// 🔴 ОПТИМУМ ДЛЯ ЧЕТЫРЁХ И БОЛЕЕ СТЕРЖНЕЙ — НЕ «2ⁿ − 1». С пятого уровня в игре
/// появляется четвёртый стержень, и минимум считается формулой Фрейма-Стюарта
/// перебором разбиений: на 9 дисках это 41 ход против 511. Поставь степень
/// двойки — и звёзды начнут врать ровно там, где игра становится интереснее.
///
/// ⚠️ ПРОВАЛА ПО ЧИСЛУ ОШИБОК ЗДЕСЬ ПОКА НЕТ, И ЭТО НЕ НЕДОСМОТР. Решение Дениса
/// 23.09.2026 («провал по количеству ошибок, уровни не понижать») ведётся
/// отдельной задачей f911ecd2 у координатора: сначала замер, как это делают
/// другие, потом порог. Перенос повторяет нынешнее поведение и не опережает его.
library;

import 'dart:convert';

/// Минимум ходов. Для трёх стержней — степень двойки, дальше перебор разбиений.
///
/// ⚠️ ЗНАЧЕНИЯ КЭШИРУЮТСЯ: без памяти перебор пересчитывает одно и то же дерево
/// и на 12 дисках заметно тормозит прямо в отрисовке.
final Map<String, int> _cache = {};

int frameStewart(int n, int pegs) {
  if (n <= 0) return 0;
  if (n == 1) return 1;
  if (pegs < 3) throw ArgumentError('Ханой: $pegs стержня(ей) — задача неразрешима');
  if (pegs == 3) {
    var v = 1;
    for (var i = 0; i < n; i += 1) {
      v *= 2;
    }
    return v - 1;
  }
  final key = '$n:$pegs';
  final ready = _cache[key];
  if (ready != null) return ready;
  var best = 1 << 62;
  for (var k = 1; k < n; k += 1) {
    final v = 2 * frameStewart(k, pegs) + frameStewart(n - k, pegs - 1);
    if (v < best) best = v;
  }
  _cache[key] = best;
  return best;
}

/// Счёт партии: за лишние ходы снимается по 50, за секунды — по одной.
int hanoiScore(int moves, int min, int seconds) {
  final v = (1000 - (moves - min) * 50 - seconds).round();
  return v < 0 ? 0 : v;
}

/// Звёзды: ровно минимум — три; до полутора минимумов — две; дальше одна.
int hanoiStars(int moves, int min) {
  if (moves <= min) return 3;
  if (moves <= (min * 1.5).ceil()) return 2;
  return 1;
}

/// Расклад уровня: диски, стержни и минимум ходов. [scattered] — диски уже
/// разложены по стержням, а не стоят башней на первом.
typedef HanoiLevel = ({int discs, int pegs, int minimum, bool scattered});

HanoiLevel _tower(int discs, int pegs) =>
    (discs: discs, pegs: pegs, minimum: frameStewart(discs, pegs), scattered: false);

int _bits(int v) {
  var n = 0;
  for (var x = v; x > 0; x >>= 1) {
    n += x & 1;
  }
  return n;
}

/// ЛЕСТНИЦА: КАЖДЫЙ УРОВЕНЬ ТРЕБУЕТ БОЛЬШЕ ХОДОВ, ЧЕМ ПРЕДЫДУЩИЙ.
///
/// 🔴 ПОВОД (отзыв d0df6377, 24.12.2026, L31: «why does it stop at 12 with no adding
/// difficulty?»). Прежняя раздача с 13-го уровня была одной и той же доской (12 дисков,
/// 5 стержней, 47 ходов), а раньше проваливалась дважды: L4 — 63 хода, L5 — 13; L9 — 41,
/// L10 — 27. Новый стержень считался «новым вызовом», но на деле облегчал уровень.
///
/// Сначала полные башни по возрастанию минимума, дальше — три стержня и диски, уже
/// разложенные вперемешку. Минимум для такой доски известен точно ([scatteredMinimum]),
/// поэтому звёзды и счёт остаются честными.
///
/// ⚠️ Полных башен больше 12 дисков нет намеренно: на пяти стержнях телефона соседние
/// диски отличались бы по ширине меньше чем на 3 точки.
final List<HanoiLevel> hanoiLadder = () {
  final out = <HanoiLevel>[
    for (final (discs, pegs) in const [
      (3, 3), (4, 3), (6, 4), (7, 4), (5, 3), (8, 4),
      (11, 5), (9, 4), (12, 5), (10, 4), (6, 3), (11, 4), (12, 4),
    ])
      _tower(discs, pegs),
    // Меньше четырёх единиц в записи минимума — почти собранная башня, а не россыпь.
    for (var m = 66; m < 256; m += 1)
      if (_bits(m) >= 4 && m != 81) (discs: m < 128 ? 7 : 8, pegs: 3, minimum: m, scattered: true),
  ];
  return out..sort((a, b) => a.minimum.compareTo(b.minimum));
}();

/// Сколько последних ступеней ходит по кругу после конца лестницы.
const int _tailCycle = 40;

/// Раздача уровня. Дальше конца лестницы — её последние ступени по кругу, но с другой
/// раскладкой дисков: одинаковых уровней подряд нет.
HanoiLevel levelParams(int level) {
  final i = level < 1 ? 0 : level - 1;
  final n = hanoiLadder.length;
  return hanoiLadder[i < n ? i : n - _tailCycle + (i - n) % _tailCycle];
}

/// Сколько дисков считается освоенным — предел для шага зарядки (там всегда три стержня).
///
/// ⚠️ ОТДЕЛЬНО ОТ ЛЕСТНИЦЫ: на 3-м уровне шесть дисков, но на ЧЕТЫРЁХ стержнях (17 ходов).
/// Шаг зарядки с шестью дисками на трёх — это 63 хода, новичку рано.
int masteredDiscs(int level) {
  if (level <= 4) return 2 + (level < 1 ? 1 : level);
  if (level <= 9) return level;
  return level - 1 < 12 ? level - 1 : 12;
}

/// Точный минимум ходов до «всё на последнем стержне» из ЛЮБОЙ расстановки на трёх
/// стержнях. Идём от самого большого диска: стоит не там, куда надо, — один ход его
/// самого и 2^k − 1 ходов башни из k меньших, которую сперва надо собрать на третьем стержне.
int scatteredMinimum(HanoiState s) {
  assert(s.pegs.length == 3, 'формула верна только для трёх стержней');
  var target = 2, total = 0;
  for (var disc = s.discs; disc >= 1; disc -= 1) {
    final at = s.pegs.indexWhere((p) => p.contains(disc));
    if (at == target) continue;
    total += 1 << (disc - 1);
    target = 3 - at - target;
  }
  return total;
}

/// Расстановка с заданным минимумом ходов: та же формула в обратную сторону. Единица в
/// записи [minimum] — диск не на своём месте (на каком из двух чужих, решает [seed]).
HanoiState _scatter(int discs, int minimum, int seed) {
  final pegs = [<int>[], <int>[], <int>[]];
  var target = 2;
  var rnd = (seed * 2654435761) & 0x7fffffff;
  for (var disc = discs; disc >= 1; disc -= 1) {
    if (minimum & (1 << (disc - 1)) == 0) {
      pegs[target].add(disc);
      continue;
    }
    rnd = (rnd * 1103515245 + 12345) & 0x7fffffff;
    final at = (target + 1 + ((rnd >> 16) & 1)) % 3;
    pegs[at].add(disc);
    target = 3 - at - target;
  }
  // Все диски на первом стержне — это обычная башня: меняем место самого маленького.
  if (pegs[0].length == discs) pegs[target == 1 ? 2 : 1].add(pegs[0].removeLast());
  return HanoiState(pegs, discs);
}

/// Стержни: снизу вверх, число — размер диска (больше = шире).
class HanoiState {
  HanoiState(this.pegs, this.discs);

  factory HanoiState.start(int level) {
    final p = levelParams(level);
    return p.scattered ? _scatter(p.discs, p.minimum, level) : HanoiState.ofDiscs(p.discs, p.pegs);
  }

  /// Доска из заданного числа дисков и стержней — МИНУЯ лестницу.
  ///
  /// 🔴 НУЖНА ШАГУ ЗАРЯДКИ: плейлист задаёт доску сам (`?wu=1&discs=5`), и брать
  /// её из личного уровня игрока в этом случае неверно — человек играл бы не то,
  /// что ему назначено. Обычный заход по-прежнему идёт через `HanoiState.start`.
  factory HanoiState.ofDiscs(int discs, int pegs) {
    final first = [for (var i = 0; i < discs; i += 1) discs - i];
    return HanoiState(
      [first, for (var i = 1; i < pegs; i += 1) <int>[]],
      discs,
    );
  }

  final List<List<int>> pegs;
  final int discs;

  /// Минимум ходов, если партия НАЧИНАЕТСЯ с этой доски. Спрашивать только у стартовой
  /// расстановки: на четырёх и пяти стержнях формула знает лишь полную башню.
  int get minimumFromStart => pegs.length == 3 ? scatteredMinimum(this) : frameStewart(discs, pegs.length);

  HanoiState copy() => HanoiState(pegs.map((p) => [...p]).toList(), discs);

  /// Можно ли переложить: снимаем верхний и кладём ТОЛЬКО на больший или на
  /// пустой стержень.
  bool canMove(int from, int to) {
    if (from == to) return false;
    if (from < 0 || to < 0 || from >= pegs.length || to >= pegs.length) return false;
    final src = pegs[from];
    if (src.isEmpty) return false;
    final dst = pegs[to];
    return dst.isEmpty || dst.last > src.last;
  }

  /// Новое положение после хода; null — ход незаконен (в игре это ОШИБКА, и она
  /// считается отдельно от ходов).
  HanoiState? move(int from, int to) {
    if (!canMove(from, to)) return null;
    final next = copy();
    next.pegs[to].add(next.pegs[from].removeLast());
    return next;
  }

  /// Победа: все диски на ПОСЛЕДНЕМ стержне (правило одно на 3, 4 и 5 стержней).
  bool get solved => pegs.last.length == discs;

  Map<String, dynamic> toJson() => {'pegs': pegs.map((p) => [...p]).toList(), 'discs': discs};

  static HanoiState fromJson(Map<String, dynamic> j) => HanoiState(
        (j['pegs'] as List).map((p) => (p as List).cast<int>()).toList(),
        j['discs'] as int,
      );

  static HanoiState fromJsonString(String raw) =>
      HanoiState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
