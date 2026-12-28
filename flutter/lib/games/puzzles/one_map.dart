import 'dart:math' as math;

import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import 'engine.dart';
import 'ladder.dart';
import 'shikaku.dart';
import 'shikaku_course.dart';
import 'size_ladder.dart';

/// ОДНА КАРТА УРОВНЕЙ (Денис, 24.12.2026): лёгкие поля — первые уровни игры,
/// а не отдельный режим «Полегче».
///
/// 🔴 СОХРАНЕНИЯ НЕ ПЕРЕПИСЫВАЮТСЯ. Карта — вид поверх двух прежних дорожек:
/// каждый её уровень помнит, в какой дорожке и под каким номером лежит его
/// прогресс. Тропы хабов, облако и перенос читают те же ключи с теми же номерами.
typedef PuzzleMapStep = ({
  PuzzleStep step,

  /// Уровень лежит в дорожке размеров (`<игра>_sizes`), иначе в обычной.
  bool size,

  /// Номер внутри своей дорожки, с единицы.
  int level,

  /// Номер той же доски в обычной дорожке, если она там тоже есть.
  int? twin,
});

class ShikakuStep extends PuzzleStep {
  ShikakuStep(this.puzzle)
      : super('${puzzle.width}×${puzzle.height}', '${puzzle.width}x${puzzle.height}');

  final ShikakuPuzzle puzzle;

  @override
  String get templateKey => puzzle.id;
}

/// Порядок трудности внутри одного размера — буквы пресетов Тэтхэма.
const _difficulty = {'b': 0, 't': 0, 'e': 1, 'i': 1, 'n': 2, 'a': 2, 'k': 3, 'h': 3, 'u': 5, 'x': 5};

(int, int) _rank(String mode, String params) {
  final size = RegExp(r'^(\d+)(?:x(\d+))?').firstMatch(params);
  final w = int.tryParse(size?[1] ?? '') ?? 0;
  final h = int.tryParse(size?[2] ?? '') ?? (mode == 'Solo' && !params.contains('j') ? w : 1);
  final area = switch (mode) {
    'Solo' => size?[2] == null ? w * w : w * h * w * h,
    'Towers' || 'Keen' || 'Unequal' => w * w,
    _ => w * h,
  };
  final letter = RegExp(r'd([a-z])').firstMatch(params)?[1];
  // «t» у одних игр «начальная», у других «хитрая» — различает сама игра.
  final level = letter == 't' && mode != 'Unruly' ? 3 : _difficulty[letter] ?? 0;
  return (area, level);
}

/// Одна и та же первая доска, записанная двумя способами.
bool _sameBoard(PuzzleStep easy, PuzzleStep main) =>
    main.seed == null &&
    (main.params == easy.params || (easy.params == '3x3h0' && main.params == '3x3'));

/// Слияние двух дорожек. Поле растёт, а внутри размера растёт трудность;
/// порядок внутри каждой дорожки не меняется, поэтому пройденное остаётся
/// пройденным. Одинаковая доска стоит один раз.
List<PuzzleMapStep> puzzleOneMap(String mode, List<PuzzleStep> main) {
  final sizes = puzzleSizeLadder(mode);
  final twins = <int, int>{};
  for (final (s, step) in sizes.indexed) {
    final m = main.indexWhere((other) => _sameBoard(step, other));
    if (m >= 0) twins[s] = m;
  }
  final taken = twins.values.toSet();
  final map = <PuzzleMapStep>[];
  var m = 0;
  void takeMain() {
    if (!taken.contains(m)) map.add((step: main[m], size: false, level: m + 1, twin: null));
    m++;
  }

  for (final (s, step) in sizes.indexed) {
    final (area, hard) = _rank(mode, step.params);
    final until = twins[s];
    while (m < main.length && m != until) {
      final (otherArea, otherHard) = _rank(mode, main[m].params);
      final earlier = otherArea < area || (otherArea == area && otherHard < hard);
      if (until == null ? !earlier : m > until) break;
      takeMain();
    }
    map.add((step: step, size: true, level: s + 1, twin: until == null ? null : until + 1));
  }
  while (m < main.length) {
    takeMain();
  }
  // Append after merging the two old tracks: even a smaller authored board
  // must not shift an existing map position or source level.
  if (mode == 'Rectangles') {
    for (final (index, puzzle) in shikakuCourse.indexed) {
      map.add((
        step: ShikakuStep(puzzle),
        size: false,
        level: main.length + index + 1,
        twin: null,
      ));
    }
  }
  return map;
}

final _maps = <String, List<PuzzleMapStep>>{};

/// Карта режима для экранов, где движок ещё не открыт. Пусто — у режима нет
/// лёгкой дорожки или движок недоступен.
Future<List<PuzzleMapStep>> loadPuzzleOneMap(
  String? name, {
  String? libraryPath,
}) async {
  if (name == null || puzzleSizeLadder(name).isEmpty) return const [];
  if (_maps[name] case final known?) return known;
  try {
    await PuzzleModes.load();
    final mode = PuzzleModes.all[name];
    if (mode == null) return const [];
    var main = mode.steps;
    if (main.isEmpty) {
      final engine = TathamEngine.openPlatform(path: libraryPath);
      final index = engine.indexOf(mode.engineName);
      if (index < 0) return const [];
      main = resolveSteps(mode, engine, index);
    }
    return _maps[name] = puzzleOneMap(mode.engineName, main);
  } catch (_) {
    // Движок откроет сама игра и сама скажет о его ошибке.
    return const [];
  }
}

/// Прогресс единой карты: читает и пишет прежние дорожки, своих ключей не заводит.
class PuzzleMapStore implements LevelStore, StarsStore {
  PuzzleMapStore(this.state, this.mode, this.map, {String? profile})
    : _inner = SharedLevelStore(state, profile: profile);

  final SharedState state;
  final PuzzleMode mode;
  final List<PuzzleMapStep> map;
  final SharedLevelStore _inner;

  String get _main => mode.levelKey;
  String get _sizes => puzzleSizeLevelKey(_main);
  String trackKey(int level) => at(level).size ? _sizes : _main;
  PuzzleMapStep at(int level) => map[(level - 1).clamp(0, map.length - 1)];

  /// Номер на карте для уровня дорожки. Уровень за её концом — последний её уровень.
  int positionOf({required bool size, required int level}) {
    var last = 1;
    for (final (index, entry) in map.indexed) {
      final own = entry.size == size ? entry.level : size ? null : entry.twin;
      if (own == null) continue;
      if (own > level) break;
      last = index + 1;
    }
    return last;
  }

  Future<int?> _track(bool size, String what) async {
    if (size) return _inner.readInt('$_sizes.$what');
    final now = await _inner.readInt('$_main.$what');
    final legacy = mode.legacyLevelKey;
    final was = legacy == null ? null : await _inner.readInt('$legacy.$what');
    return now == null ? was : was == null ? now : math.max(now, was);
  }

  Future<int?> _reached(bool size) async {
    final level = await _track(size, 'level');
    final best = await _track(size, 'best');
    return level == null ? best : math.max(level, best ?? level);
  }

  @override
  Future<int?> readInt(String key) async {
    final what = key.substring(key.lastIndexOf('.') + 1);
    final firstShape = map.indexWhere((entry) => entry.step is ShikakuStep);
    if (what == 'best') {
      final easy = await _reached(true);
      final main = await _reached(false);
      if (easy == null && main == null) return null;
      var regularBest = main == null ? 1 : positionOf(size: false, level: main);
      if (firstShape > 0 && regularBest == firstShape) {
        final lastLegacy = map[firstShape - 1];
        final stars = await _inner.readStars(_main);
        if ((stars[lastLegacy.level] ?? 0) > 0) regularBest = firstShape + 1;
      }
      return math.max(
        easy == null ? 1 : positionOf(size: true, level: easy),
        regularBest,
      );
    }
    if (what != 'level') return _inner.readInt(key);
    final choice = state.get(puzzleSizeChoiceKey(state, _main));
    final main = await _track(false, 'level');
    final size = choice == '1' || (choice != '0' && main == null);
    final level = size ? await _track(true, 'level') : main;
    if (level == null && choice != '0') return null;
    final position = positionOf(size: size, level: level ?? 1);
    if (!size && firstShape > 0 && position == firstShape) {
      final lastLegacy = map[firstShape - 1];
      final stars = await _inner.readStars(_main);
      if ((stars[lastLegacy.level] ?? 0) > 0) return firstShape + 1;
    }
    return position;
  }

  @override
  Future<void> writeInt(String key, int value) async {
    final what = key.substring(key.lastIndexOf('.') + 1);
    if (what != 'level' && what != 'best') return _inner.writeInt(key, value);
    final entry = at(value);
    final track = trackKey(value);
    // Достигнутое дорожки только растёт: до смены номера закрепляем прежнее.
    final reached = await _reached(entry.size) ?? 1;
    if (reached >= entry.level || what == 'best') {
      await _inner.writeInt('$track.best', math.max(reached, entry.level));
    }
    if (what == 'best') return;
    await _inner.writeInt('$track.level', entry.level);
    await state.set(puzzleSizeChoiceKey(state, _main), entry.size ? '1' : '0');
  }

  @override
  Future<Map<int, int>> readStars(String gameId) async {
    final easy = await _inner.readStars(_sizes);
    final main = await _inner.readStars(_main);
    return {
      for (final (index, entry) in map.indexed)
        if (math.max(
          (entry.size ? easy : main)[entry.level] ?? 0,
          main[entry.twin] ?? 0,
        ) case final stars when stars > 0)
          index + 1: stars,
    };
  }

  @override
  Future<void> writeStars(String gameId, Map<int, int> stars) async {
    final before = await readStars(gameId);
    for (final size in const [true, false]) {
      final key = size ? _sizes : _main;
      final saved = {...await _inner.readStars(key)};
      var changed = false;
      stars.forEach((level, value) {
        final entry = at(level);
        // Доска обеих дорожек пройдена в обеих: её ищут тропы и список игр.
        final own = entry.size == size ? entry.level : size ? null : entry.twin;
        if (own == null || (before[level] ?? 0) >= value) return;
        if ((saved[own] ?? 0) >= value) return;
        saved[own] = value;
        changed = true;
      });
      if (changed) await _inner.writeStars(key, saved);
    }
  }
}
