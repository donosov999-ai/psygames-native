import 'dart:math' as math;

import 'package:flutter/foundation.dart' show Key;

import '../../shell/game_outcome_adapter.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import 'junior.dart';
import 'levels.dart';
import 'modes.dart';

/// ОДНА КАРТА УРОВНЕЙ (Денис, 24.12.2026): лёгкие поля — уровни самой игры, а не
/// отдельный режим «Полегче». Здесь — классическое и детское судоку.
///
/// 🔴 СОХРАНЕНИЯ НЕ ПЕРЕПИСЫВАЮТСЯ. Карта — вид поверх двух прежних записей, каждая со
/// своими номерами: их читают облако, тропы и список игр.
typedef SudokuMapStep = ({
  /// Уровень лежит в лёгкой записи (`…_growth`), иначе в обычной.
  bool size,

  /// Номер внутри своей записи, с единицы.
  int level,

  /// Номер той же доски в обычной записи, если она там тоже есть.
  int? twin,

  /// Ступень «Судоку Тэтхэма» (`puzzles_solo`). У своей доски Тэтхэма [level] = 0.
  int? tatham,

  /// Ступень его прежнего «Полегче» (`puzzles_solo_sizes`) — поле того же размера.
  int? tathamSize,

  /// Полоса банка; у доски Тэтхэма — запасная, той же трудности.
  double? rating,
});

SudokuMapStep _step({
  required bool size, required int level, int? twin, int? tatham, int? tathamSize, double? rating,
}) => (size: size, level: level, twin: twin, tatham: tatham, tathamSize: tathamSize, rating: rating);

/// Обычное 9×9 после размеров, по трудности: (полоса банка, ступень Тэтхэма).
///
/// 📍 Замер 24.12.2026: все 1835 досок банка прогнаны через решатель самого Тэтхэма. Его
/// «средняя» — это полосы 2.5–2.8, «продвинутая» 3.0–3.6, «крайняя» 3.8–4.6, «запредельная»
/// целиком — от 7.3. Там его ступени и стоят.
const List<(double, int?)> _classicOrder = [
  (1.2, null), (1.5, null), (1.7, null), (2.0, null), (2.3, null), (2.5, null), (2.6, null), (2.8, null),
  (2.8, 2),
  (3.0, null), (3.2, null), (3.4, null), (3.6, null),
  (3.6, 3),
  (3.8, null), (4.0, null), (4.1, null), (4.2, null), (4.4, null), (4.5, null), (4.6, null),
  (4.6, 4),
  (5.4, null), (5.6, null), (6.3, null), (6.4, null), (6.6, null), (6.8, null), (7.0, null), (7.2, null),
  (7.3, 5), (7.3, null), (7.3, 6), (7.4, 7), (7.4, null), (7.4, 8), (7.8, 9), (7.8, null),
  (7.8, 10), (8.2, 11), (8.2, null), (8.2, 12),
];

/// Классика: шесть полей 4×4 → 9×9 (они же — обе прежние дорожки и «Полегче» Тэтхэма), дальше
/// обычное 9×9 из банка вперемежку с досками движка Тэтхэма. Новые уровни продолжают счёт
/// прежней записи `sudoku_classic`: 7, 8, 9…
final classicOneMap = List<SudokuMapStep>.unmodifiable(() {
  var own = sudokuGrowthSteps;
  return [
    for (var step = 1; step <= sudokuGrowthSteps; step++)
      _step(size: true, level: step, twin: step, tathamSize: step,
          tatham: step == sudokuGrowthSteps ? 1 : null),
    for (final (rating, tatham) in _classicOrder)
      _step(size: false, level: tatham == null ? ++own : 0, tatham: tatham, rating: rating),
  ];
}());

/// Та же детская карта без чтения досок: разделу нужен только номер на карточке, а
/// файлы досок весят больше мегабайта. С [juniorOneMap] её сверяет проба.
final juniorMapLayout = List<SudokuMapStep>.unmodifiable(() {
  const easyAt = [2, 8, 10, 16, 17, 18];
  var kids = 0;
  return [
    for (var position = 1; position <= 18; position++)
      if (easyAt.contains(position))
        _step(size: true, level: easyAt.indexOf(position) + 1)
      else
        _step(size: false, level: ++kids),
  ];
}());

/// Детское: поле растёт, внутри размера цифр в задании всё меньше.
List<SudokuMapStep> juniorOneMap(KidsBoards kids, SideModes modes) {
  double givens(SideBoard b) =>
      b.puzzle.expand((row) => row).where((v) => v != 0).length.toDouble();
  final map = <SudokuMapStep>[];
  var k = 0;
  void takeKids() => map.add(_step(size: false, level: ++k));
  for (var step = 1; step <= sudokuGrowthSteps; step++) {
    final n = sudokuSizeAt(step);
    final pool = modes.sizedBoardsFor(SideMode.animals, n).toList();
    if (pool.isEmpty) continue;
    final mean = pool.map(givens).reduce((a, b) => a + b) / pool.length;
    while (k < kids.steps.length &&
        (kids.steps[k].n < n || (kids.steps[k].n == n && kids.steps[k].givens > mean))) {
      takeKids();
    }
    map.add(_step(size: true, level: step));
  }
  while (k < kids.steps.length) {
    takeKids();
  }
  return map;
}

/// Доска детской карты на месте [position]; [pick] выбирает доску по кругу.
SudokuBoard? juniorMapBoard(
  List<SudokuMapStep> map, KidsBoards kids, SideModes modes, int position, int pick,
) {
  final entry = map[(position - 1).clamp(0, map.length - 1)];
  final SudokuBoard board;
  if (entry.size) {
    final pool = modes.sizedBoardsFor(SideMode.animals, sudokuSizeAt(entry.level)).toList();
    if (pool.isEmpty) return null;
    final b = pool[pick % pool.length];
    return SudokuBoard(
      level: position, n: b.n, br: b.br, bc: b.bc,
      variant: b.geometry.regions == null ? 'none' : 'jigsaw',
      puzzle: b.puzzle, solution: b.solution,
      geometry: b.geometry, geometryJson: b.geometryJson,
    );
  }
  board = kids.board(entry.level, pick);
  return SudokuBoard(
    level: position, n: board.n, br: board.br, bc: board.bc, variant: board.variant,
    puzzle: board.puzzle, solution: board.solution, geometry: board.geometry,
  );
}

/// Прогресс карты: читает и пишет обе прежние записи, своих ключей не заводит.
class SudokuMapProgress {
  SudokuMapProgress._(this.state, this.map, this._mainKey, this._mainId, this._sizeId);

  SudokuMapProgress.classic(SharedState state)
    : this._(state, classicOneMap, _stepKey('sudoku_classic'), 'sudoku_classic',
          sudokuGrowthId(SideMode.classic));

  SudokuMapProgress.junior(SharedState state, List<SudokuMapStep> map)
    : this._(state, map, SharedState.levelKey(juniorLadderId, state.activeProfile),
          juniorLadderId, sudokuGrowthId(SideMode.animals));

  static String _stepKey(String id) =>
      '${SharedState.prefix}${id}_step_${SharedState.progressProfile('')}';

  final SharedState state;
  final List<SudokuMapStep> map;
  final String _mainKey, _mainId, _sizeId;

  SudokuMapStep at(int position) => map[(position - 1).clamp(0, map.length - 1)];
  int get last => map.length;

  String _key(bool size) => size ? _stepKey(_sizeId) : _mainKey;
  int? _step(bool size) => int.tryParse(state.get(_key(size)) ?? '');
  Map<int, int> _stars(bool size) => decodeLevelStars(state.get(
    '${SharedState.prefix}${size ? _sizeId : _mainId}_stars_${SharedState.progressProfile('')}',
  ));

  int? _own(SudokuMapStep entry, bool size) =>
      entry.size == size ? (entry.level > 0 ? entry.level : null) : size ? null : entry.twin;

  static const _tathamId = 'puzzles_solo';
  static const _tathamSizeId = 'puzzles_solo_sizes';

  /// Обе дорожки «Судоку Тэтхэма»: докуда игрок в них дошёл и за что получил звёзды.
  late final _hasTatham = map.any((entry) => entry.tatham != null);
  int? _tathamStep(String id) {
    if (!_hasTatham) return null;
    final seen = [
      for (final what in const ['level', 'best'])
        ?int.tryParse(state.get(
          '${SharedState.prefix}${id}_${what}_${SharedState.progressProfile('')}') ?? ''),
    ];
    return seen.isEmpty ? null : seen.reduce(math.max);
  }

  Map<int, int> _tathamStars(String id) => !_hasTatham ? const {} : decodeLevelStars(
    state.get('${SharedState.prefix}${id}_stars_${SharedState.progressProfile('')}'));

  Iterable<(String, int)> _tathamOwn(SudokuMapStep entry) => [
    if (entry.tatham case final own?) (_tathamId, own),
    if (entry.tathamSize case final own?) (_tathamSizeId, own),
  ];

  /// Место, до которого игрок дошёл в прежнем «Судоку Тэтхэма»; 0 — не играл.
  int get _tathamPlace {
    var place = 0;
    for (final id in const [_tathamId, _tathamSizeId]) {
      final step = _tathamStep(id) ?? 1;
      if (step <= 1) continue;
      for (final (index, entry) in map.indexed) {
        if (_tathamOwn(entry).any((own) => own.$1 == id && own.$2 <= step)) {
          place = math.max(place, index + 1);
        }
      }
    }
    return place;
  }

  /// Начатую в прежнем «Судоку Тэтхэма» партию продолжают только на её ступени.
  bool resumesTatham(int position) {
    final entry = at(position);
    return entry.level == 0 && !_passed[position - 1] && entry.tatham == (_tathamStep(_tathamId) ?? 1);
  }

  /// Пройден ли каждый уровень: ступень записи ушла дальше или за него есть звёзды
  /// (последняя ступень записи дальше не уходит).
  List<bool> get _passed {
    final steps = {for (final size in const [true, false]) size: _step(size) ?? 1};
    final stars = {for (final size in const [true, false]) size: _stars(size)};
    final tatham = {
      for (final id in const [_tathamId, _tathamSizeId]) id: (_tathamStep(id) ?? 1, _tathamStars(id)),
    };
    return [
      for (final entry in map)
        const [true, false].any((size) {
          final own = _own(entry, size);
          return own != null && (own < steps[size]! || (stars[size]![own] ?? 0) > 0);
        }) || _tathamOwn(entry).any((own) {
          final (step, won) = tatham[own.$1]!;
          return own.$2 < step || (won[own.$2] ?? 0) > 0;
        }),
    ];
  }

  /// Уровень «дальше»: первый непройденный за последним пройденным. Лёгкое поле, до
  /// которого игрок сам не доходил, мимо не проводит и назад не возвращает: у прежнего
  /// игрока следующим остаётся его уровень. Впереди пусто — ведёт к пропущенному.
  int get current {
    final passed = _passed;
    // Кто в «Судоку Тэтхэма» ушёл дальше, остаётся на своей ступени: всё до неё засчитано.
    final place = _tathamPlace;
    if (place > 0 && !passed[place - 1]) return place;
    final from = passed.lastIndexOf(true) + 1;
    final sizeStep = _step(true) ?? 0;
    for (var i = from; i < map.length; i++) {
      if (!passed[i] && (!map[i].size || map[i].twin != null || map[i].level <= sizeStep)) return i + 1;
    }
    final next = passed.indexOf(false, from);
    if (next >= 0) return next + 1;
    final gap = passed.indexOf(false);
    return gap < 0 ? map.length : gap + 1;
  }

  /// Самый дальний открытый уровень: всё до него можно выбрать.
  int get best {
    var out = math.max(current, _tathamPlace);
    for (final size in const [true, false]) {
      final step = _step(size);
      if (step == null) continue;
      for (final (index, entry) in map.indexed) {
        final own = _own(entry, size);
        // Между своими уровнями классики стоят доски Тэтхэма: открыто пройденное, не следующее.
        if (own != null && (_hasTatham ? own < step : own <= step)) out = math.max(out, index + 1);
      }
    }
    return out;
  }

  Future<Map<int, int>> readStars() async {
    final easy = _stars(true), main = _stars(false);
    final tatham = {for (final id in const [_tathamId, _tathamSizeId]) id: _tathamStars(id)};
    return {
      for (final (index, entry) in map.indexed)
        if ([
          (entry.size ? easy : main)[entry.level] ?? 0,
          main[entry.twin] ?? 0,
          for (final (id, own) in _tathamOwn(entry)) tatham[id]![own] ?? 0,
        ].reduce(math.max) case final stars when stars > 0)
          index + 1: stars,
    };
  }

  /// Победа на уровне [played]. Звёзды и ступень ложатся в свою запись, доска обеих
  /// записей — в обе; ниже прежнего не опускается ничего.
  Future<({int stars, RecordedLevelJourney? journey})> recordWin(int played, int stars) async {
    final before = current;
    final entry = at(played);
    final store = SharedLevelStore(state);
    for (final size in const [true, false]) {
      final own = _own(entry, size);
      if (own == null) continue;
      final id = size ? _sizeId : _mainId;
      final saved = {...await store.readStars(id)};
      if ((saved[own] ?? 0) < stars) {
        saved[own] = stars;
        await store.writeStars(id, saved);
      }
      final trackLast = map.map((e) => _own(e, size) ?? 0).reduce(math.max);
      final step = _step(size) ?? 1;
      if (own < trackLast && (own == step || (entry.twin != null && own > step))) {
        await state.set(_key(size), '${own + 1}');
      }
    }
    if (entry.level == 0) {
      final saved = {...await store.readStars(_tathamId)};
      if ((saved[entry.tatham!] ?? 0) < stars) {
        saved[entry.tatham!] = stars;
        await store.writeStars(_tathamId, saved);
      }
    }
    // Ступень Тэтхэма отмечаем, когда игрок до неё дошёл, а не заранее: между двумя
    // его ступенями на карте стоят другие уровни.
    if (played == before && played < last && map[played].level == 0) {
      final own = map[played].tatham!;
      if ((_tathamStep(_tathamId) ?? 1) < own) {
        await store.writeInt('$_tathamId.level', own);
      }
    }
    // Дальше по карте — лёгкое поле: отмечаем, что игрок до него дошёл.
    if (played == before && played < last) {
      final ahead = map[played];
      if (ahead.size && ahead.twin == null && (_step(true) ?? 0) < ahead.level) {
        await state.set(_key(true), '${ahead.level}');
      }
    }
    final next = current;
    if (played != before || next != played + 1) return (stars: stars, journey: null);
    return (
      stars: stars,
      journey: RecordedLevelJourney(
        from: played, to: next, last: last, earnedStars: stars,
        stars: Map.unmodifiable(await readStars()),
        starsKey: const Key('level-result-stars'),
      ),
    );
  }
}
