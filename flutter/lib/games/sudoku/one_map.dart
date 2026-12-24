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
});

/// Классика: обе дорожки — одни и те же шесть полей 4×4 → 9×9 из одного набора досок.
final classicOneMap = List<SudokuMapStep>.unmodifiable([
  for (var step = 1; step <= sudokuGrowthSteps; step++) (size: true, level: step, twin: step),
]);

/// Та же детская карта без чтения досок: разделу нужен только номер на карточке, а
/// файлы досок весят больше мегабайта. С [juniorOneMap] её сверяет проба.
final juniorMapLayout = List<SudokuMapStep>.unmodifiable(() {
  const easyAt = [2, 8, 10, 16, 17, 18];
  var kids = 0;
  return [
    for (var position = 1; position <= 18; position++)
      if (easyAt.contains(position))
        (size: true, level: easyAt.indexOf(position) + 1, twin: null)
      else
        (size: false, level: ++kids, twin: null),
  ];
}());

/// Детское: поле растёт, внутри размера цифр в задании всё меньше.
List<SudokuMapStep> juniorOneMap(KidsBoards kids, SideModes modes) {
  double givens(SideBoard b) =>
      b.puzzle.expand((row) => row).where((v) => v != 0).length.toDouble();
  final map = <SudokuMapStep>[];
  var k = 0;
  void takeKids() => map.add((size: false, level: ++k, twin: null));
  for (var step = 1; step <= sudokuGrowthSteps; step++) {
    final n = sudokuSizeAt(step);
    final pool = modes.sizedBoardsFor(SideMode.animals, n).toList();
    if (pool.isEmpty) continue;
    final mean = pool.map(givens).reduce((a, b) => a + b) / pool.length;
    while (k < kids.steps.length &&
        (kids.steps[k].n < n || (kids.steps[k].n == n && kids.steps[k].givens > mean))) {
      takeKids();
    }
    map.add((size: true, level: step, twin: null));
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
      entry.size == size ? entry.level : size ? null : entry.twin;

  /// Пройден ли каждый уровень: ступень записи ушла дальше или за него есть звёзды
  /// (последняя ступень записи дальше не уходит).
  List<bool> get _passed {
    final steps = {for (final size in const [true, false]) size: _step(size) ?? 1};
    final stars = {for (final size in const [true, false]) size: _stars(size)};
    return [
      for (final entry in map)
        const [true, false].any((size) {
          final own = _own(entry, size);
          return own != null && (own < steps[size]! || (stars[size]![own] ?? 0) > 0);
        }),
    ];
  }

  /// Уровень «дальше»: первый непройденный за последним пройденным. Лёгкое поле, до
  /// которого игрок сам не доходил, мимо не проводит и назад не возвращает: у прежнего
  /// игрока следующим остаётся его уровень. Впереди пусто — ведёт к пропущенному.
  int get current {
    final passed = _passed;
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
    var out = current;
    for (final size in const [true, false]) {
      final step = _step(size);
      if (step == null) continue;
      for (final (index, entry) in map.indexed) {
        final own = _own(entry, size);
        if (own != null && own <= step) out = math.max(out, index + 1);
      }
    }
    return out;
  }

  Future<Map<int, int>> readStars() async {
    final easy = _stars(true), main = _stars(false);
    return {
      for (final (index, entry) in map.indexed)
        if (math.max(
          (entry.size ? easy : main)[entry.level] ?? 0,
          main[entry.twin] ?? 0,
        ) case final stars when stars > 0)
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
