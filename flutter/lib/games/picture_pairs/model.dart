import 'dart:math';

import 'board_catalog.dart';
import 'progression_map.g.dart';

/// «Парные картинки» — найти одинаковые карты по памяти.
///
/// Правила перенесены из `frontend/app/games/picture-pairs.tsx` и сверены с
/// эталонами, выгруженными прогоном ЖИВОГО TS (`test/fixtures/picture-pairs-reference.json`):
/// параметры уровня на L1…L60, число обменов после ошибки и раскладка сетки на пяти
/// размерах окна. Проверять перенос той же формулой, которой переносил, нельзя.

/// Картинок в наборе. Групп на поле больше не бывает — отсюда потолок объёма.
const pairsSpriteCount = 12;

/// Последний уровень, где растёт ОБЪЁМ: с L13 групп 4 + (L − 13), и на L21 их
/// двенадцать — все картинки набора. Там же время показа на карту доходит до пола.
/// Выше растёт другая ось — обмены карт после ошибки (починка 16.09, cdc75852).
const pairsVolumeTop = 13 + pairsSpriteCount - 4;

/// 🔴 Показ растёт с числом карт, а время на карту убывает плавно (отчёт 7d506dbe,
/// задача 0d6d8b28; разбор с замером — у `previewMsPerCard` в
/// `frontend/app/games/picture-pairs.tsx`). Было `max(250, 800 − 40·L)`: на L1
/// восемь карт за 0,76 с — меньше одной фиксации глаза на карту, и туда же
/// онбординг ведёт новичка. Стало: 400 мс на карту на L1, дальше в одно и то же
/// число раз за уровень до пола 100 мс ровно на L21 — внутри пар, троек и четвёрок
/// больше карт — дольше показ.
const pairsPreviewPerCardStartMs = 400;
const pairsPreviewPerCardFloorMs = 100;

/// Сколько показа приходится на одну карту на уровне [level].
int previewMsPerCard(int level) {
  final passed = min(level, pairsVolumeTop) - 1;
  const share = pairsPreviewPerCardFloorMs / pairsPreviewPerCardStartMs;
  return (pairsPreviewPerCardStartMs * pow(share, passed / (pairsVolumeTop - 1))).round();
}

/// Сколько пара подсвечена перед обменом и пауза до следующей пары.
const swapLitMs = 450;
const swapGapMs = 150;

/// Зазор между картами и норма пальца — карта мельче не бывает.
const pairsCardGap = 8.0;
const pairsFingerMin = 48.0;

/// Содержимое открытой карточки.
enum PairsFaces {
  pictures, numbers, letters, icons, dots;

  int get symbolCount => this == numbers ? 10 : pairsSpriteCount;
}

const pairsCommonLevelCount = 45;

class PairsCommonStep {
  PairsCommonStep.of(int level)
      : _index = max(0, level - 1);

  final int _index;
  bool get advanced => _index >= pairsProgressionMap.length;
  int get _advancedIndex => _index - pairsProgressionMap.length;
  String get key => keyAt(_index + 1, pairsProgressionMap);

  static String keyAt(int level, List<String> map) =>
      level <= map.length ? map[level - 1] : 'practice/${level - map.length}';

  int get groupSize => advanced ? 4 : int.parse(key.split('/')[1]);
  PairsFaces get faces => PairsFaces.values.byName(advanced
      ? _sequence[_advancedIndex ~/ 3 % _sequence.length]
      : key.split('/').first);
  int get groups => _symbols.length;

  static final _sequence = pairsBoardSources.keys.toList(growable: false);

  /// Positions are derived from the current map. Practice has its own identity.
  static int? levelForKey(String key, {List<String> map = pairsProgressionMap}) {
    final index = map.indexOf(key);
    if (index >= 0) return index + 1;
    if (!key.startsWith('practice/')) return null;
    final number = int.tryParse(key.substring('practice/'.length));
    return number == null || number < 1 ? null : map.length + number;
  }

  List<int> get _symbols => advanced
      ? pairsBoardSources[faces.name]![_advancedIndex % 3 + 1]!
      : pairsBoards[key]!;

  LevelCfg get config => LevelCfg(
        pairs: groups,
        groupSize: groupSize,
        photo: true,
        previewMs: groups * groupSize * 700,
        swapsPerMiss: advanced ? 0.25 + (_advancedIndex ~/ 15) * 0.25 : 0,
      );

  List<int> deck(Random random) => [
        for (final symbol in _symbols)
          for (var copy = 0; copy < groupSize; copy++) symbol,
      ]..shuffle(random);
}

const pairsAuthoredDifficultyVersion = 'pairs-authored-v1';

String _pairsBoardFingerprint(PairsCommonStep step, List<int> deck) =>
    '${step.faces.name}:${step.groupSize}:${step.config.previewMs}:${deck.join(',')}';

(String, String, String)? pairsAuthoredIdentityAt(int level) {
  final step = PairsCommonStep.of(level);
  if (step.advanced) return null;
  return (
    '${step.faces.name}/${step.groupSize}',
    pairsAuthoredDifficultyVersion,
    _pairsBoardFingerprint(step, step.deck(Random(_pairsBoardSeed(step.key)))),
  );
}

int _pairsBoardSeed(String key) =>
    key.codeUnits.fold<int>(7, (hash, unit) => (hash * 31 + unit) & 0x7fffffff);

/// Что задаёт уровень.
class LevelCfg {
  const LevelCfg({
    required this.pairs,
    required this.groupSize,
    required this.photo,
    required this.previewMs,
    required this.swapsPerMiss,
  });

  /// Сколько групп на поле (пар, троек или четвёрок).
  final int pairs;

  /// Сколько одинаковых карт в группе: L1–9 пары, L10–12 тройки, L13+ четвёрки.
  final int groupSize;

  /// Фото-показ перед партией — на лестнице всегда включён.
  final bool photo;

  /// Сколько длится показ всех карт лицом вверх: карт × [previewMsPerCard].
  final int previewMs;

  /// Среднее обменов закрытых карт на одну ошибку; дробная часть — броском.
  final double swapsPerMiss;

  static LevelCfg of(int level) {
    final groupSize = level <= 9 ? 2 : level <= 12 ? 3 : 4;
    final wanted = level <= 9
        ? min(12, 3 + level)
        : level <= 12
            ? 4 + (level - 10)
            : 4 + (level - 13);
    final pairs = min(wanted, pairsSpriteCount);
    return LevelCfg(
      pairs: pairs,
      groupSize: groupSize,
      photo: true,
      previewMs: pairs * groupSize * previewMsPerCard(level),
      swapsPerMiss: max(0, level - pairsVolumeTop) / 4,
    );
  }

  /// Какое правило уровня действует — для карточки перед партией. Побеждает
  /// ПОСЛЕДНЕЕ подошедшее, как в вебе (правила идут по возрастанию уровня).
  static String? ruleAt(int level) {
    if (level >= pairsVolumeTop + 1) return 'swap';
    if (level >= 13) return 'quad';
    if (level >= 10 && level <= 12) return 'triple';
    return null;
  }
}

/// Сколько обменов после этой ошибки: целая часть среднего — всегда, дробная — броском.
int swapsAfterMiss(double swapsPerMiss, double Function() rnd) {
  final whole = swapsPerMiss.floor();
  return whole + (rnd() < swapsPerMiss - whole ? 1 : 0);
}

/// Раскладка поля: столбцы и сторона карты.
class PairsGrid {
  const PairsGrid({
    required this.cols,
    required this.card,
    required this.width,
    required this.height,
    required this.fits,
  });

  final int cols;
  final double card;
  final double width;
  final double height;

  /// Поле целиком помещается без прокрутки.
  final bool fits;
}

/// Перенос `сеткаПар` из веба. Сторона карты — по ширине И по высоте поля, но не
/// мельче пальца; ширина — жёсткий предел. Столбцы 4 или 6 выбираются по тому,
/// что помещается: правило «до 10 групп — 4 столбца» писалось под пары, у
/// четвёрок оно давало 9–10 рядов и не помещалось даже на 390×844.
PairsGrid pairsGrid({
  required int groups,
  required int cards,
  required double containerWidth,
  required double fieldHeight,
  required double bottomReserve,
  required double hint,
  double gap = pairsCardGap,
  int? columns,
}) {
  PairsGrid variant(int cols) {
    final rows = max(1, (cards / cols).ceil());
    final byWidth = (containerWidth - (cols - 1) * gap) / cols;
    final byHeight = fieldHeight > 0
        ? (fieldHeight - bottomReserve - hint - (rows - 1) * gap) / rows
        : double.infinity;
    final card = min(byWidth, max(pairsFingerMin, byHeight)).floorToDouble();
    final height = rows * card + (rows - 1) * gap;
    return PairsGrid(
      cols: cols,
      card: card,
      width: cols * card + (cols - 1) * gap,
      height: height,
      fits: fieldHeight <= 0 || height + hint + bottomReserve <= fieldHeight,
    );
  }

  if (columns != null) return variant(columns);
  final previous = groups <= 10 ? 4 : 6;
  if (fieldHeight <= 0) return variant(previous);
  final four = variant(4);
  final six = variant(6);
  if (four.fits != six.fits) return four.fits ? four : six;
  if (four.card != six.card) return four.card > six.card ? four : six;
  return previous == 4 ? four : six;
}

/// Карта поля: номер картинки и её состояние.
/// 🧠 ЭТАЛОН ИДЕАЛЬНОЙ ПАМЯТИ — сколько ходов нужно игроку, который помнит ВСЁ увиденное в
/// партии и только его (показ перед партией не в счёт). Решение Дениса 30.09.2026, задача
/// cd9685ec: движки MindLab добавляем в разделы нативно.
///
/// Перенос `perfect_memory_moves` движка «Пары» (abstract-games-core 73ec95d,
/// engines/mindlab/kids/pairs.py), обобщённый на тройки и четвёрки:
///   · известна целая группа — снять её одним ходом;
///   · иначе открыть первую неизвестную карту, добрать известными той же картинки,
///     остаток хода — неизвестными по порядку.
/// На парах совпадает с движком ход в ход; на тройках не хуже `perfect_moves` из Punchline,
/// который известными не добирает. Эталон — `flutter/tools/pairs_ideal_memory_reference.py`.
///
/// ЗАЧЕМ. Голое число ходов зависит от везения расклада. Ходы идеальной памяти на ТОМ ЖЕ
/// раскладе, делённые на ходы игрока, — эффективность, сравнимая между партиями.
int idealMemoryMoves(List<int> deck, int groupSize) {
  final counts = <int, int>{};
  for (final s in deck) {
    counts[s] = (counts[s] ?? 0) + 1;
  }
  if (counts.values.any((c) => c != groupSize)) {
    throw ArgumentError('deck is not made of whole groups of $groupSize: $counts');
  }
  final n = deck.length;
  final taken = List<bool>.filled(n, false);
  final known = List<bool>.filled(n, false);
  var left = n;
  var moves = 0;
  while (left > 0) {
    // Известная целая группа — первая по месту первой карты, как в движке.
    final bySymbol = <int, List<int>>{};
    for (var i = 0; i < n; i++) {
      if (!taken[i] && known[i]) bySymbol.putIfAbsent(deck[i], () => []).add(i);
    }
    final group = bySymbol.values.where((v) => v.length == groupSize).firstOrNull;
    final open = group ?? <int>[];
    if (group == null) {
      final a = List.generate(n, (i) => i).firstWhere((i) => !taken[i] && !known[i]);
      known[a] = true;
      open.add(a);
      for (var i = 0; i < n && open.length < groupSize; i++) {
        if (i != a && !taken[i] && known[i] && deck[i] == deck[a]) open.add(i);
      }
      for (var i = 0; i < n && open.length < groupSize; i++) {
        if (!taken[i] && !known[i]) {
          known[i] = true;
          open.add(i);
        }
      }
    }
    moves += 1;
    if (open.every((i) => deck[i] == deck[open.first])) {
      for (final i in open) {
        taken[i] = true;
      }
      left -= open.length;
    }
  }
  return moves;
}

/// 👯 ПОХОЖИЕ ПАРЫ (задача a944dd36; Papa Meias: «сложность: размер поля, число пар, похожие
/// (трудные) пары»). Двойник — та же картинка на ЖЁЛТОЙ карточке, и это ДРУГАЯ пара: собрать
/// надо обычную с обычной, жёлтую с жёлтой. Номер карты несёт и картинку, и карточку:
/// картинка + [pairsSpriteCount] × вариант (0 — обычная карточка, 1 — жёлтая).
///
/// 📍 ПОЧЕМУ ЦВЕТ КАРТОЧКИ, А НЕ ЗЕРКАЛО — замер 02.10.2026 по всем 108 картинкам девяти наборов
/// на карте 48 пт (картинка 39 пт, худший случай — 1x):
///   · фон карточки виден на 54–74 % лица у восьми наборов и на 34 % у «мозга» (там картинки во
///     весь квадрат, остаётся рамка 4 пт). Жёлтый отстоит от фона лица на ΔE 73 в светлой теме и
///     107 в тёмной, от зелёного «собрано» — на 70. Различим у КАЖДОЙ картинки;
///   · зеркало различимо только у несимметричных: силуэт расходится с отражением (1 − IoU масок
///     ≥ 0,10) у 42 картинок из 108, у «мозга» — у 0 из 12. Ступенью для всех наборов оно быть
///     не может.
int pairsSpriteOf(int symbol) => symbol % pairsSpriteCount;

/// Карта — жёлтый двойник.
bool pairsIsTwin(int symbol) => symbol >= pairsSpriteCount;

/// 🧸 МАЛЫШИ — движок MindLab «Пары» (Papa Meias, abstract-games-core engines/mindlab/kids/pairs.py)
/// режимом «Парных картинок». Решение Дениса 30.09.2026, задача cd9685ec: движки MindLab добавляем
/// нативно — «Пары» похожи на «Парные картинки», значит это их режим.
///
/// Как в движке: поле растёт ступенями 4 → 8 → 12 пар (`KID_PAIRS`: tiny, junior, standard),
/// показа нет, часов нет. Партию оценивают не временем, а ходами против идеальной памяти на том
/// же раскладе ([idealMemoryMoves]) — «эталон для оценки ребёнка».
///
/// После 12 пар картинки набора кончаются, и лестница растёт ПОХОЖИМИ ПАРАМИ (a944dd36): на тех
/// же 12 парах двойников 2 → 4 → 6, потом поле растёт двойниками — 16, 20, 24 пары, где каждая
/// картинка лежит и обычной парой, и жёлтой. `twins` — сколько пар на поле жёлтые.
const pairsKidsSteps = <({int pairs, int twins})>[
  (pairs: 4, twins: 0),
  (pairs: 8, twins: 0),
  (pairs: 12, twins: 0),
  (pairs: 12, twins: 2),
  (pairs: 12, twins: 4),
  (pairs: 12, twins: 6),
  (pairs: 16, twins: 8),
  (pairs: 20, twins: 10),
  (pairs: 24, twins: 12),
];

/// Правила ступени «Малышей»: пары без показа и обменов. Число пар не режется по набору
/// картинок — с двойниками пар бывает больше, чем картинок.
LevelCfg pairsKidsCfg(({int pairs, int twins}) step) =>
    LevelCfg(pairs: step.pairs, groupSize: 2, photo: false, previewMs: 0, swapsPerMiss: 0);

/// Колода ступени: `pairs − twins` разных картинок обычными парами, и у `twins` из них — ещё
/// жёлтая пара-двойник.
List<int> pairsKidsDeck(({int pairs, int twins}) step, Random rnd) {
  final plain = step.pairs - step.twins;
  if (plain > pairsSpriteCount || step.twins > plain) {
    throw ArgumentError('step needs $plain sprites and ${step.twins} twins of them');
  }
  final chosen = (List.generate(pairsSpriteCount, (i) => i)..shuffle(rnd)).take(plain).toList();
  final symbols = [...chosen, for (final s in chosen.take(step.twins)) s + pairsSpriteCount];
  return [for (final s in symbols) ...[s, s]]..shuffle(rnd);
}

/// Звёзды за партию по эффективности (ходы идеальной памяти / ходы ребёнка).
///
/// 📍 ПОРОГИ — ПО ЗАМЕРУ, а не на глаз (01.10.2026, по 1000 раздач, «ребёнок» — бот с памятью
/// на N последних карт, играет один). Медиана эффективности: 4 пары — память 2 карты 0,67,
/// 3 карты 0,86, всё 1,00; 8 пар — 0,38 · 0,65 · 1,00; 12 пар — 0,26 · 0,47 · 1,00. Две звезды
/// (0,6) на 4 парах берёт и тот, кто помнит две карты (652 из 1000), — первая ступень проходима;
/// на 8 парах их уже не хватает (76 из 1000), нужна память получше. Три звезды (0,8) —
/// почти идеальная память.
int pairsKidsStars(double efficiency) => efficiency >= 0.8
    ? 3
    : efficiency >= 0.6
        ? 2
        : 1;

/// Ступень после партии: две звезды и больше — следующая, иначе та же.
int pairsKidsNextStep(int step, int stars) => stars >= 2 ? min(step + 1, pairsKidsSteps.length - 1) : step;

class PairCard {
  PairCard(this.symbol);
  final int symbol;
  bool flipped = false;
  bool matched = false;
}

/// Чем кончилось нажатие.
enum TapResult {
  /// Не в счёт: карта уже открыта или собрана, или группа набрана.
  ignored,

  /// Карта открыта, группа ещё не набрана.
  opened,

  /// Набрана группа одинаковых — её можно снимать.
  groupMatched,

  /// Набрана группа, и в ней разные картинки — промах.
  groupMissed,
}

/// Партия на одном уровне: колода, открытые карты, ходы и ошибки.
class PairsGame {
  /// [cfg] — правила свободной партии ([pairsFreeCfg]); без него правила берутся из уровня.
  PairsGame({required this.level, LevelCfg? cfg, List<int>? deck, Random? rnd, this.boardKey, this.faces = PairsFaces.pictures})
      : cfg = cfg ?? LevelCfg.of(level),
        _rnd = rnd ?? Random() {
    final symbols = deck ?? _buildDeck();
    cards = [for (final s in symbols) PairCard(s)];
    _startDeck = List.unmodifiable(symbols);
    _seen = List<bool>.filled(cards.length, false);
  }

  factory PairsGame.common(int level, Random random, {bool sample = false}) {
    final step = PairsCommonStep.of(level);
    // Authored boards have a stable initial layout. The preview is a separate
    // example, and the post-map practice deals keep their random layouts.
    final seed = _pairsBoardSeed(step.key);
    final deal = step.advanced || sample ? random : Random(seed);
    return PairsGame(level: level, cfg: step.config, deck: step.deck(deal),
        faces: step.faces, boardKey: step.key, rnd: random);
  }

  final int level;
  final LevelCfg cfg;
  final PairsFaces faces;
  final String? boardKey;

  /// Emits identity only for the exact authored board, including a resumed
  /// board whose order still matches. Free boards and the random tail omit it.
  (String, String, String)? get authoredCreditIdentity {
    final key = boardKey;
    if (key == null) return null;
    final step = PairsCommonStep.of(level);
    if (step.key != key || step.advanced || faces != step.faces ||
        cfg.groupSize != step.groupSize || cfg.previewMs != step.config.previewMs ||
        !cfg.photo || cfg.swapsPerMiss != 0) {
      return null;
    }
    final expected = pairsAuthoredIdentityAt(level);
    if (expected == null || _pairsBoardFingerprint(step, _startDeck) != expected.$3) {
      return null;
    }
    return expected;
  }

  final Random _rnd;
  late final List<PairCard> cards;

  /// Расклад, с которого партия началась, — до первого обмена.
  late final List<int> _startDeck;

  /// Ходов идеальной памяти на ЭТОМ раскладе ([idealMemoryMoves]) — по раскладу начала,
  /// а не нынешнему: обмены после ошибки — трудность уровня, а не везение расклада.
  late final int idealMoves = idealMemoryMoves(_startDeck, cfg.groupSize);

  /// Места, чьё лицо игрок видел в партии. Показ перед партией не в счёт: на нём видно всё.
  /// После возврата к незаконченной партии знание начинается заново — за перерыв человек
  /// мог забыть, и считать его промахи «известными» было бы нечестно.
  late final List<bool> _seen;

  /// Видел ли игрок карту ДО текущего хода — по одной отметке на открытую карту хода.
  final List<bool> _openWasSeen = [];

  /// 🔁 ПЕРСЕВЕРАЦИИ: ход открыл две карты, которые игрок УЖЕ видел, и картинки на них
  /// разные — промах, известный заранее. Аналог метрики MindLab (sort.py) для игры на
  /// переворот; задача cd9685ec.
  int perseverations = 0;

  /// Эффективность: ходов идеальной памяти на ходы игрока. 1 — как идеальная память;
  /// больше 1 бывает, если человек унёс расклад с показа.
  double get efficiency => moves == 0 ? 0 : idealMoves / moves;

  /// Карты, открытые в текущем ходе (номера мест на поле).
  final List<int> open = [];
  int moves = 0;
  int errors = 0;

  /// Сколько групп в колоде — считается ПО КОЛОДЕ, а не по уровню. В вебе победа
  /// когда-то сверялась с конфигом, и при расхождении партия не кончалась никогда.
  int get groups => cards.map((c) => c.symbol).toSet().length;
  int get matchedGroups => cards.where((c) => c.matched).length ~/ cfg.groupSize;
  bool get isWon => cards.every((c) => c.matched);

  /// Колода: случайные картинки набора, каждая по `groupSize` раз, вперемешку.
  List<int> _buildDeck() {
    final symbols = List.generate(faces.symbolCount, (i) => i)..shuffle(_rnd);
    final deck = <int>[
      for (final s in symbols.take(cfg.pairs))
        for (var k = 0; k < cfg.groupSize; k++) s,
    ]..shuffle(_rnd);
    return deck;
  }

  TapResult tap(int i) {
    if (i < 0 || i >= cards.length) return TapResult.ignored;
    final c = cards[i];
    if (c.matched || c.flipped || open.length >= cfg.groupSize) return TapResult.ignored;
    c.flipped = true;
    open.add(i);
    _openWasSeen.add(_seen[i]);
    if (open.length < cfg.groupSize) return TapResult.opened;
    moves += 1;
    if (_knownWrong()) perseverations += 1;
    for (final j in open) {
      _seen[j] = true;
    }
    final first = cards[open.first].symbol;
    if (open.every((j) => cards[j].symbol == first)) return TapResult.groupMatched;
    errors += 1;
    return TapResult.groupMissed;
  }

  /// Среди открытых в ходе есть две карты, виденные ДО хода, с разными картинками.
  bool _knownWrong() {
    for (var a = 0; a < open.length; a++) {
      if (!_openWasSeen[a]) continue;
      for (var b = a + 1; b < open.length; b++) {
        if (_openWasSeen[b] && cards[open[a]].symbol != cards[open[b]].symbol) return true;
      }
    }
    return false;
  }

  /// Снять набранную группу одинаковых.
  void settleMatch() {
    for (final j in open) {
      cards[j].matched = true;
    }
    open.clear();
    _openWasSeen.clear();
  }

  /// Закрыть промах — карты лицом вниз, ход закончен.
  void settleMiss() {
    for (final j in open) {
      cards[j].flipped = false;
    }
    open.clear();
    _openWasSeen.clear();
  }

  /// Закрытые карты — только они и меняются местами.
  List<int> get closed => [
        for (var i = 0; i < cards.length; i++)
          if (!cards[i].matched && !cards[i].flipped) i,
      ];

  /// Поменять местами две карты. Знание едет вместе с картой: обмен показан подсветкой.
  void swap(int a, int b) {
    final t = cards[a];
    cards[a] = cards[b];
    cards[b] = t;
    final s = _seen[a];
    _seen[a] = _seen[b];
    _seen[b] = s;
  }

  /// Счёт уровня — как в вебе: лишние ходы и время снимают очки, но не ниже 50.
  int score(int seconds) => max(50, (400 - max(0, moves - groups) * 15 - seconds * 2).round());

  /// Счёт свободной партии — как в вебе: от 2000, лишний ход стоит 30, секунда — 1.
  int freeScore(double seconds) => max(0, (2000 - (moves - groups) * 30 - seconds).round());

  /// Сколько ходов сверх идеальных — веб `extra_moves`.
  int get extraMoves => moves - groups;
}

/// СВОБОДНАЯ ПАРТИЯ (веб: режим `single`) — число пар и фото-показ выбирает человек.
/// Всегда ПАРЫ и без обменов после ошибки: тройки, четвёрки и обмены — оси лестницы
/// уровней, свободная партия их не берёт. [groupSize] меняет только дуэль: она бывает и на
/// тройках (a944dd36).
const pairsFreeCounts = <int>[6, 8, 10, 12];
const pairsFreePreviewMs = <int>[500, 1500, 3000];

LevelCfg pairsFreeCfg({required int pairs, required bool photo, required int previewMs, int groupSize = 2}) => LevelCfg(
      pairs: min(pairs, pairsSpriteCount),
      groupSize: groupSize,
      photo: photo,
      previewMs: photo ? previewMs : 0,
      swapsPerMiss: 0,
    );

/// НЕЗАКОНЧЕННАЯ ПАРТИЯ — снимок в ФОРМЕ ВЕБ-СЕССИИ (`PairsResume` в picture-pairs.tsx,
/// `RESUME_V = 1`): ключ и конверт даёт общий `ResumeStore`, состав — этот. Одну и ту же
/// партию с картинками человек может начать в одной половине гибрида и
/// продолжить в другой. Для других типов лиц снимок читает только Flutter.
///
/// ⚠️ РАСКЛАД ЦЕЛИКОМ, а не «уровень + сколько собрано»: человек держит в голове ПОЗИЦИИ
/// увиденных карт, другой расклад стёр бы ровно то, что он запоминал. Недособранная группа
/// закрывается: вернувшийся начинает ход заново, а не получает подсказку из открытой карты.
/// ⚠️ Фото-показ не сохраняется вовсе (это решает экран): выход и возврат превращались бы
/// в бесконечный показ — способ обойти механику.
const pairsGameId = 'picture_pairs';
const pairsProgressionResumeId = 'picture_pairs_progression';
const pairsResumeVersion = 1;

Map<String, Object?> pairsSnapshot(PairsGame g, {required bool free, required int score, required double elapsed}) => {
      'mode': free ? 'single' : 'game',
      'level': g.level,
      'pairsCount': g.groups,
      'groupSize': g.cfg.groupSize,
      'boardKey': ?g.boardKey,
      if (g.faces != PairsFaces.pictures) 'faces': g.faces.name,
      'cards': [
        for (var i = 0; i < g.cards.length; i++)
          {'id': i, 'symbol': g.cards[i].symbol, 'flipped': g.cards[i].matched, 'matched': g.cards[i].matched},
      ],
      'moves': g.moves,
      'matched': g.matchedGroups,
      'errors': g.errors,
      'score': score,
      'elapsed': elapsed,
    };

/// Поднять партию из снимка. `null` — снимок не годится (пустой, порченый, расклад не
/// сходится с размером группы): лучше честно начать заново, чем поднять доску, которой
/// не бывает.
({PairsGame game, bool free, int score, double elapsed})? pairsRestore(Map<String, Object?>? s, {Random? rnd, bool common = false}) {
  if (s == null) return null;
  final cards = s['cards'];
  final storedLevel = s['level'];
  final groupSize = s['groupSize'];
  if (cards is! List || cards.isEmpty || storedLevel is! int || groupSize is! int || groupSize < 2 || groupSize > 4) return null;
  final free = s['mode'] == 'single';
  final storedKey = s['boardKey'];
  final level = common && !free && storedKey is String
      ? PairsCommonStep.levelForKey(storedKey)
      : storedLevel;
  if (level == null) return null;
  if (common && level < 1) return null;
  final step = common && !free ? PairsCommonStep.of(level) : null;
  final faces = step?.faces ?? (free
      ? PairsFaces.values.where((value) => value.name == s['faces']).firstOrNull ?? PairsFaces.pictures
      : PairsFaces.pictures);
  final symbols = <int>[];
  final matched = <bool>[];
  for (final c in cards) {
    if (c is! Map || c['symbol'] is! int || c['matched'] is! bool) return null;
    final sym = c['symbol'] as int;
    if (sym < 0 || sym >= faces.symbolCount) return null;
    symbols.add(sym);
    matched.add(c['matched'] as bool);
  }
  final groups = symbols.toSet().length;
  if (step != null && groups != step.groups) return null;
  final cfg = step?.config ??
      (free ? pairsFreeCfg(pairs: groups, photo: false, previewMs: 0, groupSize: groupSize) : null);
  final game = PairsGame(level: level, cfg: cfg, deck: symbols, rnd: rnd, faces: faces, boardKey: step?.key);
  if (game.cfg.groupSize != groupSize) return null;
  // Каждой картинки ровно по группе, и собранная группа собрана целиком.
  final bySymbol = <int, List<int>>{};
  for (var i = 0; i < symbols.length; i++) {
    bySymbol.putIfAbsent(symbols[i], () => []).add(i);
  }
  for (final places in bySymbol.values) {
    if (places.length != groupSize) return null;
    final m = places.where((i) => matched[i]).length;
    if (m != 0 && m != groupSize) return null;
  }
  for (var i = 0; i < symbols.length; i++) {
    game.cards[i].matched = matched[i];
    game.cards[i].flipped = matched[i];
  }
  game.moves = s['moves'] is int ? s['moves'] as int : 0;
  game.errors = s['errors'] is int ? s['errors'] as int : 0;
  final elapsed = s['elapsed'];
  return (
    game: game,
    free: free,
    score: s['score'] is int ? s['score'] as int : 0,
    elapsed: elapsed is num ? max(0.0, elapsed.toDouble()) : 0.0,
  );
}
