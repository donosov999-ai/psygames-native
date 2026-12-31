/// «Мишени» — десятая игра раздела «Конфликт внимания» на Flutter.
///
/// Правила перенесены из `frontend/app/games/targets.tsx`; эталон выгружен
/// прогоном живого TS в `test/fixtures/targets-reference.json`.
///
/// 🔴 ДОЛЯ МИШЕНЕЙ — ЗАДАННЫЙ ПАРАМЕТР (0,5), А НЕ СЛЕДСТВИЕ АРИФМЕТИКИ.
/// В первой редакции мишенью считался случайно совпавший цвет, и с ростом числа
/// фигур совпадение становилось неизбежным по принципу Дирихле: вероятность
/// мишени доходила до 1,0000, «жать всегда» становилось безошибочной стратегией,
/// и проба на торможение переставала мерить торможение. Поэтому сначала решаем,
/// мишень это или нет, и уже ПОД РЕШЕНИЕ подбираем цвета.
///
/// 🔴 ЛЕСТНИЦА ИДЁТ ВНУТРИ ПАРТИИ, а не между партиями: каждые 10 раундов уровень
/// растёт, и партия кончается либо на L15, либо когда кончились жизни.
library;

import 'dart:math';

/// Палитра фигур. Число цветов задаёт потолок числа квадратов: «не мишень» —
/// это ВСЕ цвета разные, и построить её при фигурах больше палитры нельзя.
const List<String> targetColors = ['#FF6B6B', '#4ECDC4', '#45B7D1', '#FFA07A', '#98D8C8', '#F7DC6F', '#BB8FCE'];

/// Дополнительные уровни: 12 цветов × 7 знаков = 84 разных сочетания.
/// Цвета исходных пятнадцати уровней не меняются.
const List<String> targetGridColors = [
  '#D84242', '#EC7826', '#D6AF00', '#8AAE22', '#269958', '#00A39A',
  '#178CB5', '#426DCC', '#6655BF', '#A64FC0', '#CF4C84', '#91663F',
];
const int targetGridSymbolCount = 7;
const int targetsLegacyMaxLevel = 15;


/// Доля мишеней. ⚠️ Заморожена: у go/no-go доля мишеней и есть та величина,
/// относительно которой считаются ошибки торможения, и ручкой сложности быть
/// не может.
const double targetRate = 0.5;

/// Раундов на уровень и потолок лестницы.
const int roundsPerLevel = 10;
const int targetsMaxLevel = 30;
const int targetsFeedbackMs = 300;
const int targetsGapMs = 200;
const int targetsFirstGapMs = 500;

/// Два режима: «поле» — совпадение ВНУТРИ раунда, «джокер» — совпадение с цветом
/// круга ПРОШЛОГО раунда (нагрузка на удержание, а не на сличение).
enum TargetsMode { field, joker }

/// Что задаёт уровень.
class TargetsLevel {
  const TargetsLevel({required this.delayMs, required this.numSquares, required this.jitterPx, required this.lifeBonus});

  /// Сколько раунд висит на экране: 1990 → 450 мс.
  final int delayMs;

  /// Квадратов рядом с кругом: 2 → 5.
  final int numSquares;

  /// ТРЕТЬЯ ОСЬ: разброс фигур по вертикали, 0 → 26 px.
  ///
  /// 🔴 Осей было две — темп и число квадратов, но второе упирается в палитру:
  /// «не мишень» требует, чтобы все цвета были разными, поэтому фигур не больше
  /// семи. Замер по уровням: numSquares идёт 2·2·2·2·3·3·3·3·4·4·4·4·5·5·5 —
  /// всего ЧЕТЫРЕ разных значения на пятнадцать ступеней.
  ///
  /// ⚠️ Ось сходства цветов, которая напрашивается, НЕ взята: вся задача здесь —
  /// сравнение цветов, и сблизив их, мы отняли бы решаемость у людей с
  /// дальтонизмом (замер 10.09 по ΔE в Lab плюс симуляция трёх видов показал,
  /// что запаса нет уже сейчас). Разброс свободен от этого: цвета не трогает,
  /// долю мишеней не трогает, раздаётся одинаково мишеням и не-мишеням. Растёт
  /// время ОБХОДА поля: ровный ряд читается одним движением глаз, разбросанный —
  /// нет.
  final int jitterPx;

  /// Жизней за взятие уровня.
  final int lifeBonus;

  /// УСЛОВИЕ, ПРИ КОТОРОМ СНЯТА МЕРА ПРОХОДА, — В САМУ ПАРТИЮ.
  ///
  /// `commission_errors` зависит и от темпа, и от числа фигур, и от разброса.
  /// Два одинаковых на вид числа, снятые на разных уровнях, означают РАЗНОЕ, а
  /// раздел с 09.09.2026 меряет прогресс ЧЕЛОВЕКА, а не среднее по уровням.
  bool get isGrid => numSquares > targetColors.length - 1;

  /// Размер сетки включает круг и все квадраты.
  int get gridSide => sqrt(numSquares + 1).ceil();

  Map<String, Object?> get condition => {
    'delay': delayMs, 'numSquares': numSquares, 'jitterPx': jitterPx,
    if (isGrid) 'gridSide': gridSide,
    if (isGrid) 'symbolCount': targetGridSymbolCount,
  };

  static TargetsLevel of(int level) {
    if (level > targetsLegacyMaxLevel) {
      final extra = min(targetsMaxLevel, level) - targetsLegacyMaxLevel;
      final squares = 5 + extra * 5;
      // На плотном поле время чтения растёт вместе с количеством объектов.
      // Это стартовая настройка, требующая проверки живыми игроками.
      return TargetsLevel(delayMs: 450 + squares * 100, numSquares: squares,
          jitterPx: 0, lifeBonus: 5);
    }
    // ⚠️ Шаг 110, а НЕ 120. При шаге 120 пол 450 мс достигался уже на L14, а
    // квадратов на L14 и L15 поровну — пятнадцатый уровень побайтово совпадал с
    // четырнадцатым. При шаге 110 все пятнадцать задержек разные, а верх не
    // смягчён: на L15 по-прежнему 450 мс и 5 квадратов.
    final delay = max(450, 2100 - level * 110);
    final wanted = 2 + ((level - 1) ~/ 4);
    return TargetsLevel(
      delayMs: delay,
      numSquares: min(wanted, targetColors.length - 1),
      jitterPx: level <= 4 ? 0 : min(26, 8 + (level - 5) * 2),
      lifeBonus: level <= 3 ? 1 : (level <= 6 ? 3 : 5),
    );
  }
}

/// Раунд: цвет круга, цвета квадратов и заданный исход.
class TargetsRound {
  const TargetsRound({required this.circle, required this.squares, required this.isTarget,
    this.dy = const [], this.circleSymbol, this.squareSymbols = const [], this.circleIndex = 0});
  final String circle;
  final List<String> squares;
  final bool isTarget;
  final int? circleSymbol;
  final List<int> squareSymbols;
  final int circleIndex;

  /// The primary field can duplicate two squares instead of the circle.
  /// In the road that pair's colour belongs to the avatar. This preserves
  /// the authored target/non-target ratio and makes both duplicates valid.
  String get roadMatchColor {
    if (squares.contains(circle)) return circle;
    final seen = <String>{};
    for (final color in squares) {
      if (!seen.add(color)) return color;
    }
    return circle;
  }

  /// Смещение по вертикали для каждой фигуры: [0] — круг, дальше квадраты.
  ///
  /// ⚠️ Рождается ВМЕСТЕ с раундом, а не в отрисовке: иначе фигуры дрожали бы на
  /// каждом кадре, дрожание читалось бы как движение и добавляло к пробе совсем
  /// другую нагрузку. Смещение делается трансформацией, а не отступом: отступ
  /// подвинул бы соседей и менял бы ещё и расстояние между фигурами — вторую
  /// ось разом.
  final List<int> dy;

  TargetsRound withJitter(List<int> shifts) =>
      TargetsRound(circle: circle, squares: squares, isTarget: isTarget, dy: shifts,
        circleSymbol: circleSymbol, squareSymbols: squareSymbols, circleIndex: circleIndex);

  /// Positions in the displayed grid, not indexes in the squares array.
  Set<int> matchingPositions(TargetsMode mode, {String? previousColor, int? previousSymbol}) {
    if (!isTarget || circleSymbol == null) return const {};
    final tokens = <({String color, int symbol})>[
      for (var pos = 0; pos <= squares.length; pos++)
        if (pos == circleIndex)
          (color: circle, symbol: circleSymbol!)
        else
          (
            color: squares[pos < circleIndex ? pos : pos - 1],
            symbol: squareSymbols[pos < circleIndex ? pos : pos - 1],
          ),
    ];
    if (mode == TargetsMode.joker) {
      return {
        for (final (index, token) in tokens.indexed)
          if (index != circleIndex &&
              token.color == previousColor && token.symbol == previousSymbol) index,
      };
    }
    final duplicates = <({String color, int symbol})>{};
    final seen = <({String color, int symbol})>{};
    for (final token in tokens) {
      if (!seen.add(token)) duplicates.add(token);
    }
    return {
      for (final (index, token) in tokens.indexed)
        if (duplicates.contains(token)) index,
    };
  }
}

/// Перемешивание палитры.
///
/// 🔴 ЗДЕСЬ ИСПРАВЛЕНА ТАСОВКА ВЕБ-ВЕРСИИ. Там стоит `sort(() => Math.random() − 0.5)`,
/// и это не перемешивание: замер 120 000 прогонов на семи цветах показал, куда
/// попадает первый элемент — 18,87 / 18,76 / 15,36 / 14,19 / 13,51 / 11,49 / 7,81 %
/// при равномерных 14,29 %. Крайние позиции расходятся в 2,4 раза, то есть первый
/// цвет палитры систематически чаще оказывается кругом. Здесь честный Фишер—Йетс.
/// Порядок цветов на психометрику не влияет (мишень задаётся отдельно), поэтому
/// эталон сверяет ИНВАРИАНТЫ раунда, а не конкретную перестановку.
List<String> shufflePalette(List<String> palette, double Function() rnd) {
  final out = [...palette];
  for (var i = out.length - 1; i > 0; i--) {
    final j = (rnd() * (i + 1)).floor();
    final tmp = out[i];
    out[i] = out[j];
    out[j] = tmp;
  }
  return out;
}

/// Цвета раунда под ЗАДУМАННЫЙ исход.
///
/// `prevColor == null` — первый раунд «джокера»: мишени там быть не может,
/// сличать не с чем.
TargetsRound buildRoundColors({
  required int numSquares,
  required TargetsMode mode,
  required bool wantTarget,
  required String? prevColor,
  required double Function() rnd,
  List<String> palette = targetColors,
  bool gridMode = false,
  int? prevSymbol,
}) {
  if (gridMode) {
    return _buildGridRound(numSquares: numSquares, mode: mode,
      wantTarget: wantTarget, prevColor: prevColor, prevSymbol: prevSymbol, rnd: rnd);
  }
  String pick() => palette[(rnd() * palette.length).floor()];

  if (mode == TargetsMode.joker) {
    final circle = pick();
    if (wantTarget && prevColor != null) {
      // Мишень: прежний цвет круга обязан встретиться среди квадратов.
      final squares = List.generate(numSquares, (_) => pick());
      squares[(rnd() * numSquares).floor()] = prevColor;
      return TargetsRound(circle: circle, squares: squares, isTarget: true);
    }
    // Не мишень: прежнего цвета среди квадратов быть не должно.
    final allowed = palette.where((c) => c != prevColor).toList();
    return TargetsRound(
      circle: circle,
      squares: List.generate(numSquares, (_) => allowed[(rnd() * allowed.length).floor()]),
      isTarget: false,
    );
  }

  final shuffled = shufflePalette(palette, rnd);
  final distinct = shuffled.take(numSquares + 1).toList();
  final circle = distinct[0];
  final squares = distinct.sublist(1);
  if (!wantTarget) {
    // Не мишень: все цвета разные.
    return TargetsRound(circle: circle, squares: squares, isTarget: false);
  }
  // Мишень: ровно одна пара одинаковых среди круга и квадратов.
  //
  // ⚠️ Цвет дублируется из ДРУГОГО места, иначе присваивание может оказаться
  // «сам себе», и совпадения не выйдет вовсе. Первая редакция веб-версии
  // выбирала источник и место независимо и на двух квадратах промахивалась.
  // Индексы: 0 — круг, 1..n — квадраты.
  final to = (rnd() * numSquares).floor();
  final others = [for (var i = 0; i <= numSquares; i++) if (i != to + 1) i];
  final from = others[(rnd() * others.length).floor()];
  squares[to] = from == 0 ? circle : squares[from - 1];
  return TargetsRound(circle: circle, squares: squares, isTarget: true);
}

/// Невозможность ложного совпадения: каждая пара «цвет + знак» уникальна,
/// кроме единственной намеренно созданной пары в целевом раунде.
TargetsRound _buildGridRound({required int numSquares, required TargetsMode mode,
  required bool wantTarget, required String? prevColor, required int? prevSymbol,
  required double Function() rnd}) {
  if (numSquares < 1 || numSquares > 80) throw RangeError.range(numSquares, 1, 80);
  final tokens = <({String color, int symbol})>[
    for (final color in targetGridColors)
      for (var symbol = 1; symbol <= targetGridSymbolCount; symbol++)
        (color: color, symbol: symbol),
  ];
  for (var i = tokens.length - 1; i > 0; i--) {
    final j = (rnd() * (i + 1)).floor();
    final tmp = tokens[i]; tokens[i] = tokens[j]; tokens[j] = tmp;
  }
  final circle = tokens.first;
  if (mode == TargetsMode.joker) {
    final prev = prevColor != null && prevSymbol != null
        ? (color: prevColor, symbol: prevSymbol) : null;
    final allowed = tokens.skip(1).where((token) => token != prev).take(numSquares).toList();
    // Если круг совпал с предыдущим, skip(1) уже исключил его из 84 токенов.
    if (wantTarget && prev != null) allowed[(rnd() * numSquares).floor()] = prev;
    return TargetsRound(circle: circle.color, circleSymbol: circle.symbol,
      squares: [for (final item in allowed) item.color],
      squareSymbols: [for (final item in allowed) item.symbol],
      isTarget: wantTarget && prev != null, circleIndex: (rnd() * (numSquares + 1)).floor());
  }
  final squares = tokens.skip(1).take(numSquares).toList();
  if (wantTarget) {
    final to = (rnd() * numSquares).floor();
    final others = [circle, for (var i = 0; i < squares.length; i++) if (i != to) squares[i]];
    squares[to] = others[(rnd() * others.length).floor()];
  }
  return TargetsRound(circle: circle.color, circleSymbol: circle.symbol,
    squares: [for (final item in squares) item.color],
    squareSymbols: [for (final item in squares) item.symbol], isTarget: wantTarget,
    circleIndex: (rnd() * (numSquares + 1)).floor());
}

/// Доля ошибок торможения — от ФАКТИЧЕСКИ показанных не-мишеней, а не от
/// заданной доли: в короткой партии они расходятся. `null` при нуле не-мишеней —
/// доли нет, и ноль тут означал бы «не ошибался».
double? commissionRate(int commissions, int nonTargetsShown) {
  if (nonTargetsShown <= 0) return null;
  return double.parse((commissions / nonTargetsShown).toStringAsFixed(3));
}

enum TargetsOutcome { hit, commission, omission, correctReject }

/// Партия заканчивается на последнем уровне или когда кончились жизни.
class TargetsGame {
  TargetsGame({
    int startLevel = 1,
    this.mode = TargetsMode.field,
    this.singleLevel = false,
    this.maxLevel = targetsMaxLevel,
    Random? rnd,
    int Function()? nowMs,
  })  : level = startLevel,
        _rnd = rnd ?? Random(),
        _now = nowMs ?? (() => DateTime.now().millisecondsSinceEpoch) {
    lives = 3 + TargetsLevel.of(level).lifeBonus;
  }

  final TargetsMode mode;
  final bool singleLevel;
  final int maxLevel;
  final Random _rnd;
  final int Function() _now;

  int level;
  late int lives;
  int round = 0;
  int score = 0;
  int errors = 0;

  /// Ошибки торможения: нажал на не-мишень.
  int commissions = 0;

  /// Пропуски: не нажал на мишень.
  int omissions = 0;

  int shownTargets = 0;
  int shownNonTargets = 0;

  final List<int> rts = [];

  TargetsRound? current;
  String? _prevColor;
  int? _prevSymbol;
  bool _live = false;
  int _shownAt = 0;
  bool over = false;
  bool _accuracyFailed = false;
  int _stageHits = 0, _stageRejections = 0;
  int _stageTargets = 0;

  bool get passed => over && lives > 0 && !_accuracyFailed;

  TargetsLevel get params => TargetsLevel.of(level);
  double _next() => _rnd.nextDouble();

  /// Стимул на экране и ещё не отвечен.
  bool get live => _live;
  int get stimulusElapsedMs =>
      (_now() - _shownAt).clamp(0, params.delayMs);

  /// Новый раунд. false — партия кончилась.
  bool nextRound({int elapsedMs = 0}) {
    if (over) return false;
    final drawnTarget = _next() < targetRate;
    // A scored grid must offer both responses. On the last draw only, correct
    // a one-class deal rather than fail someone for a response they never saw.
    final wantTarget = params.isGrid && round == roundsPerLevel - 1
        ? (_stageTargets == 0 ? true : _stageTargets == round ? false : drawnTarget)
        : drawnTarget;
    final r = buildRoundColors(
      numSquares: params.numSquares,
      mode: mode,
      wantTarget: wantTarget,
      prevColor: _prevColor,
      prevSymbol: _prevSymbol,
      gridMode: params.isGrid,
      rnd: _next,
    );
    // ⚠️ Разброс раздаётся ОДИНАКОВО мишеням и не-мишеням — он не должен
    // намекать на ответ. Поэтому считается ПОСЛЕ цветов и ни на что не смотрит.
    final swing = params.jitterPx;
    int shift() => swing == 0 ? 0 : ((_next() * 2 - 1) * swing).round();
    _prevColor = r.circle;
    _prevSymbol = r.circleSymbol;
    current = r.withJitter([for (var i = 0; i <= r.squares.length; i++) shift()]);
    if (r.isTarget) {
      shownTargets += 1;
      _stageTargets++;
    } else {
      shownNonTargets += 1;
    }
    _shownAt = _now() - elapsedMs.clamp(0, params.delayMs);
    _live = true;
    return true;
  }

  /// Нажатие. ⚠️ Тап засчитывается ТОЛЬКО пока стимул на экране и не отвечен:
  /// иначе тап в паузе между раундами читал бы исход ПРОШЛОГО раунда — фантомный
  /// «хит» с завышенным временем или потеря жизни ни за что.
  TargetsOutcome? tap({int? elapsedMs}) {
    if (over || !_live) return null;
    return _respond(current!.isTarget, elapsedMs);
  }

  /// A road crossing identifies a particular square rather than reporting
  /// a generic match. A wrong square is a commission even on a target row.
  TargetsOutcome? crossFieldSquare(int index, {int? elapsedMs}) {
    final field = current;
    if (over || !_live || field == null || mode != TargetsMode.field ||
        params.isGrid || index < 0 || index >= field.squares.length) {
      return null;
    }
    return _respond(field.squares[index] == field.roadMatchColor, elapsedMs);
  }

  TargetsOutcome _respond(bool hit, int? elapsedMs) {
    _live = false;
    final rt = elapsedMs ?? _now() - _shownAt;
    if (hit) {
      _stageHits++;
      rts.add(rt);
      // Очки: чем быстрее внутри окна, тем больше; уровень входит квадратом.
      score += (level * level) * max(0, params.delayMs - rt) ~/ 100;
      return TargetsOutcome.hit;
    }
    errors += 1;
    commissions += 1;
    _spendLife();
    return TargetsOutcome.commission;
  }

  /// Окно раунда истекло.
  TargetsOutcome? timeout() {
    if (over || !_live) return null;
    _live = false;
    if (!current!.isTarget) {
      _stageRejections++;
      return TargetsOutcome.correctReject;
    }
    errors += 1;
    omissions += 1;
    _spendLife();
    return TargetsOutcome.omission;
  }

  void _spendLife() {
    lives -= 1;
    if (lives <= 0) {
      lives = 0;
      over = true;
    }
  }

  /// Закрыть раунд и, если набралось десять, шагнуть на уровень выше.
  /// true — уровень вырос.
  bool advance() {
    if (over) return false;
    round += 1;
    if (round < roundsPerLevel) return false;
    if (params.isGrid &&
        (_stageHits + _stageRejections < 8 ||
            _stageHits == 0 || _stageRejections == 0)) {
      _accuracyFailed = true;
      over = true;
      return false;
    }
    if (singleLevel || level >= maxLevel) {
      over = true;
      return false;
    }
    level += 1;
    round = 0;
    _stageHits = _stageRejections = 0;
    _stageTargets = 0;
    lives += params.lifeBonus;
    return true;
  }

  /// Replay accepted inputs for a seeded trail task. Null is an elapsed
  /// response window. The same seed regenerates the same prior circles.
  TargetsOutcome? restoreTrailResponses(List<int?> responses, {bool feedbackPending = false}) {
    if (!singleLevel || responses.length > roundsPerLevel ||
        (!feedbackPending && responses.length == roundsPerLevel) ||
        (feedbackPending && responses.isEmpty)) {
      throw const FormatException('Invalid Targets trail checkpoint');
    }
    TargetsOutcome? result;
    for (final (index, elapsed) in responses.indexed) {
      if (!nextRound() ||
          (elapsed != null && (elapsed < 0 || elapsed > params.delayMs))) {
        throw const FormatException('Invalid Targets trail response');
      }
      result = elapsed == null ? timeout() : tap(elapsedMs: elapsed);
      if (!feedbackPending || index < responses.length - 1) advance();
      if (over) throw const FormatException('Targets trail checkpoint has finished');
    }
    return result;
  }

  int? get meanRtMs {
    if (rts.isEmpty) return null;
    return (rts.reduce((a, b) => a + b) / rts.length).round();
  }

  /// Разброс времени реакции — маркер плавания внимания.
  /// ⚠️ Делитель n, а не n−1: так же в веб-версии, и цифры обязаны сойтись.
  int? get stdRtMs {
    if (rts.length < 2) return null;
    final m = rts.reduce((a, b) => a + b) / rts.length;
    final v = rts.map((x) => (x - m) * (x - m)).reduce((a, b) => a + b) / rts.length;
    return sqrt(v).round();
  }

  double? get commissionErrorRate => commissionRate(commissions, shownNonTargets);

  /// Какая доля мишеней вышла НА САМОМ ДЕЛЕ. Рядом с ошибками торможения — чтобы
  /// их долю было с чем сравнивать.
  double? get targetRateActual {
    final n = shownTargets + shownNonTargets;
    if (n == 0) return null;
    return double.parse((shownTargets / n).toStringAsFixed(3));
  }
}
