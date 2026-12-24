import 'dart:math' as math;

import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/soft_entry.dart' show regularAfterIntroKey;
import 'ladder.dart';

/// ОДНА КАРТА «КОШЕК» (Денис, 24.12.2026): лёгкие поля — уровни игры, а не режим.
///
/// 🔴 МЕСТО ЛЁГКОГО ПОЛЯ — ПО МЕРЕ, А НЕ ПО РАЗМЕРУ. Замер 24.12.2026 ([gradeCats], все
/// 24 доски): поля 4×4…9×9 требуют приёма ступени 4, а обычные уровни 1–5 — ступеней 1–3.
/// Поэтому открывают карту только 4×4 и 5×5 (цена 15–26 на крошечном поле), остальные
/// стоят среди уровней своей цены: 6×6 — 32–36, 7×7 — 40–45, 8×8 — 53–56, 9×9 — 59–65.
///
/// Здесь — после какого обычного уровня стоит каждое лёгкое поле. Порядок внутри обеих
/// дорожек не меняется, поэтому пройденное остаётся пройденным.
const catsSizeAfterRegular = [0, 0, 7, 8, 9, 9];

typedef CatsMapStep = ({bool size, int level});

/// Место на карте для уровня дорожки.
int catsMapPosition({required bool size, required int level}) => size
    ? catsSizeAfterRegular[level.clamp(1, catsSizeLadderLength) - 1] +
        level.clamp(1, catsSizeLadderLength)
    : level + catsSizeAfterRegular.where((after) => after < level).length;

/// Что лежит на месте [position]: дорожка и номер в ней.
CatsMapStep catsMapAt(int position) {
  for (var level = 1; level <= catsSizeLadderLength; level++) {
    final at = catsMapPosition(size: true, level: level);
    if (at == position) return (size: true, level: level);
    if (at > position) return (size: false, level: position - level + 1);
  }
  return (size: false, level: position - catsSizeLadderLength);
}

/// Прогресс карты поверх двух прежних записей. Своих ключей не заводит: «игрок на
/// обычных уровнях» хранит прежняя отметка конца лёгкой дорожки.
class CatsMapStore implements LevelStore, StarsStore {
  CatsMapStore(this.state) : _inner = SharedLevelStore(state);

  final SharedState state;
  final SharedLevelStore _inner;

  static String _track(bool size) => size ? catsSizeLadderId : 'cats';
  String get _choiceKey => regularAfterIntroKey(state, 'cats');

  Future<int?> _reached(bool size) async {
    final level = await _inner.readInt('${_track(size)}.level');
    final best = await _inner.readInt('${_track(size)}.best');
    return level == null ? best : math.max(level, best ?? level);
  }

  @override
  Future<int?> readInt(String key) async {
    if (key == 'cats.best') {
      final easy = await _reached(true);
      final main = await _reached(false);
      if (easy == null && main == null) return null;
      return math.max(
        easy == null ? 1 : catsMapPosition(size: true, level: easy),
        main == null ? 1 : catsMapPosition(size: false, level: main),
      );
    }
    if (key != 'cats.level') return _inner.readInt(key);
    final choice = state.get(_choiceKey);
    final main = await _inner.readInt('cats.level');
    if (choice == '1' || (choice != '0' && main != null)) {
      return catsMapPosition(size: false, level: main ?? 1);
    }
    final easy = await _inner.readInt('$catsSizeLadderId.level');
    return easy == null ? null : catsMapPosition(size: true, level: easy);
  }

  @override
  Future<void> writeInt(String key, int value) async {
    if (key != 'cats.level' && key != 'cats.best') return _inner.writeInt(key, value);
    final entry = catsMapAt(value);
    final track = _track(entry.size);
    // Достигнутое дорожки только растёт: до смены номера закрепляем прежнее.
    await _inner.writeInt(
      '$track.best', math.max(await _reached(entry.size) ?? 1, entry.level),
    );
    if (key == 'cats.best') return;
    await _inner.writeInt('$track.level', entry.level);
    await state.set(_choiceKey, entry.size ? '0' : '1');
  }

  @override
  Future<Map<int, int>> readStars(String gameId) async => {
    for (final size in const [true, false])
      for (final e in (await _inner.readStars(_track(size))).entries)
        if (!size || e.key <= catsSizeLadderLength)
          catsMapPosition(size: size, level: e.key): e.value,
  };

  @override
  Future<void> writeStars(String gameId, Map<int, int> stars) async {
    for (final size in const [true, false]) {
      final saved = {...await _inner.readStars(_track(size))};
      var changed = false;
      stars.forEach((position, value) {
        final entry = catsMapAt(position);
        if (entry.size != size || (saved[entry.level] ?? 0) >= value) return;
        saved[entry.level] = value;
        changed = true;
      });
      if (changed) await _inner.writeStars(_track(size), saved);
    }
  }
}
