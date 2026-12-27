library;

/// 🔴 ПАРАМЕТРЫ АДРЕСА — ЭТО НАСТРОЙКИ ШАГА ЗАРЯДКИ, А НЕ УКРАШЕНИЕ.
///
/// НАЙДЕНО РАЗДЕЛОМ «ПРОСТРАНСТВО» 23.09.2026, замер по 14 перенесённым экранам:
/// `grep -rl "queryParameters" flutter/lib/games/` → НОЛЬ файлов. Хвост адреса до
/// нативного экрана не доходил вовсе: `routeOf` срезает `?…`, когда точного ключа
/// «адрес+хвост» в карте нет.
///
/// 🔴 И ГЛАВНОЕ ПОСЛЕДСТВИЕ, КОТОРОЕ НАЗВАЛИ НЕ СРАЗУ. В вебе партия-пресет НЕ
/// двигает лестницу: `passed = !isPreset && …` стоит в 36 экранах
/// (`frontend/src/hooks/useGamePreset.ts:22`). Нативно такой ветки не было ни у
/// одного экрана — все звали `ladder.win()/fail()` безусловно. Значит шаг зарядки,
/// открывшийся нативно, МОЛЧА менял личный уровень игрока: вверх при удаче, вниз
/// при провале. Перенос увёз правила игры и оставил бухгалтерию игрока.
///
/// 🔴 ПОЧЕМУ ПРАВИЛО ЖИВЁТ ЗДЕСЬ, А НЕ В 36 ЭКРАНАХ. Раздел предложил именно так, и
/// это верно: «при пресете лестница не двигается» — свойство ЗАПУСКА, а не игры.
/// Записанное в каждом экране, оно будет забыто в тридцать седьмом.
///
/// Значения ставит оболочка перед открытием нативного экрана (`HybridApp._openNative`)
/// и снимает после — ровно как `useLocalSearchParams` живёт только на своём экране.
class GamePreset {
  GamePreset._();

  static Map<String, String> _params = const {};

  /// Поставить параметры текущего экрана; пусто — обычный заход из каталога.
  static void set(Map<String, String> params) =>
      _params = Map.unmodifiable(params);
  static void clear() => _params = const {};

  static Map<String, String> get params => _params;

  /// `wu=1` — шаг плейлиста. Фиксированный замер остаётся пресетом;
  /// `progress=1` — полноценная тренировка со своей сохраняемой лестницей.
  ///
  /// ⚠️ Ежедневный вызов шлёт `auto=1`, а НЕ `wu=1`, и это не мелочь: когда он ходил
  /// с `wu=1`, уровни молча не засчитывались — два отчёта Вали на v1.185.0
  /// («уровней 15, но дальше первого я не ухожу»). Поэтому автостарт и пресет — два
  /// разных признака, а не один.
  static bool get isWarmup => _params['wu'] == '1';

  /// Full training round: progression is separate from the personal/assessment ladder.
  static bool get progressive => isWarmup && _params['progress'] == '1';

  static bool get isPreset => isWarmup && !progressive;

  /// A short, explicitly pinned preschool workout board.
  static bool get isPreschoolWorkout => isPreset && flag('preschoolWarmup');

  /// Стартовать сразу, минуя настройку: и шаг зарядки, и вызов дня.
  static bool get autostart => isWarmup || _params['auto'] == '1';

  /// 🔴 СТУПЕНЬ ЧУЖОЙ ЛЕСТНИЦЫ (`ladderGame` — чья, задача 4e3d3443): игру открыл
  /// `LevelTransition`, и её партия решает ступень ДРУГОЙ игры.
  ///
  /// ⚠️ Это НЕ [isPreset], и смешивать нельзя — замер по экранам 02.10.2026: при `wu=1`
  /// экраны сами считают партию непройденной (`passed = !isPreset && …` в digit_span,
  /// trail_making, scholars_mate…) и меняют правила (раунды, таймер, направление). Переход
  /// через пресет шага дал бы «поражение» при любой игре. Ступень играется ОБЫЧНОЙ
  /// партией; от шага зарядки у неё одно общее — собственная лестница игры стоит.
  static bool get isTransit => (_params['ladderGame'] ?? '').isNotEmpty;

  /// A trail introduction uses the guest game's size ladder without moving
  /// that player's personal tutorial or regular progress.
  static bool get sudokuTrailIntro => isTransit && flag('sudokuTrailIntro');

  /// Вечерний шаг: без гонки. Экран с обратным отсчётом обязан его убрать
  /// (отчёт «нельзя таймер» от 18.08.2026).
  static bool get isCalm => _params['calm'] == '1';
  static bool get isQuiet =>
      (isWarmup && _params['quiet'] == '1') ||
      (isTransit && _params['workoutQuiet'] == '1');

  static String str(String key, [String def = '']) {
    final v = _params[key];
    return (v != null && v.isNotEmpty) ? v : def;
  }

  static int num(String key, int def) =>
      int.tryParse(_params[key] ?? '') ?? def;

  static bool flag(String key, [bool def = false]) {
    final v = _params[key];
    if (v == '1' || v == 'true') return true;
    if (v == '0' || v == 'false') return false;
    return def;
  }
}
