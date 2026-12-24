/// Начальные настройки тропы: какие игры включены, пока игрок не выбрал свои.
///
/// Схема Дениса 24.12.2026, три части:
///  * плейлист — все игры и режимы хаба с их уровнями, без отметок «включено»;
///  * настройки тропы — какие игры включены (здесь начальные, дальше шестерёнка);
///  * сборщик — один на все хабы: берёт из плейлиста только включённое.
/// Поменять игры по умолчанию — поменять строку здесь, а не плейлист и не сборщик.
class TrailDefaultSettings {
  const TrailDefaultSettings({this.enabledGames, this.modeOwners = const {}});

  /// `null` — включены все игры плейлиста.
  final Set<String>? enabledGames;

  /// Режим без своей строки в шестерёнке → игра, вместе с которой он включается.
  final Map<String, String> modeOwners;

  bool allows(String route, Set<String> enabled) =>
      enabled.contains(modeOwners[route] ?? route);

  /// Ключ тот же, под которым настройки тропы сохраняет игрок.
  static TrailDefaultSettings of(String trail) =>
      _byTrail[trail] ?? const TrailDefaultSettings();

  static const _byTrail = {
    // Список Дениса 24.12.2026: судочные игры и «Кошки».
    '/games/sudoku': TrailDefaultSettings(
      enabledGames: {
        '/games/sudoku-classic',
        '/games/sudoku?mode=towers',
        '/games/sudoku?mode=unequal',
        '/games/sudoku?mode=killer',
        '/games/sudoku?mode=free',
        '/games/puzzles?mode=Solo',
        '/games/puzzles?mode=Towers',
        '/games/puzzles?mode=Unequal',
        '/games/puzzles?mode=Keen',
        '/games/cats',
      },
      modeOwners: {'/games/sudoku-fractal-deep': '/games/sudoku-fractal'},
    ),
  };
}
