import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'design_template.dart';
import 'victory_style.dart';

/// 🔴 ИГРЫ ПЕРЕХОДЯТ НА «АВРОРУ» ПО ОДНОЙ (план обновления дизайна, 28.10.2026).
///
/// «Аврора» меняет общую тему, а игры читают её (`Theme.of`, `colorScheme`,
/// [WebTheme.of]) — без этой рамки переключатель перекрасил бы поле каждой
/// игры раньше, чем её раздел сверил его с референсом. Поэтому экран игры,
/// чьего маршрута нет в [auroraReadyRoutes], рисуется в классической теме,
/// даже когда человек выбрал «Аврору». Оболочка вокруг — уже в «Авроре».
///
/// Раздел добавляет сюда маршрут ТЕМ ЖЕ PR, где поле переведено на общие
/// цвета и сверено с листом референса (`flutter/DESIGN_SYSTEM.md`).
const Set<String> auroraReadyRoutes = {
  // Word Sort: neutral paper/wicker objects; theme roles for selection and shared chrome.
  '/games/semantic-sort',
  '/games/card-solitaire?mode=freecell',
  '/games/falling-blocks',
  '/games/falling-blocks?mode=sand',
  '/games/falling-blocks?mode=fruit',
  '/games/number-chains',
  '/games/number-chains?mode=easy',
  '/games/number-chains?mode=hard',
  '/games/number-slide',
  '/games/number-slide?mode=easy',
  '/games/number-slide?mode=hard',
  '/games/block-puzzles',
  '/games/block-puzzles?mode=squares',
  '/games/block-puzzles?mode=challenge',
  '/games/block-puzzles?mode=daily',
  '/games/block-puzzles?mode=wide',
  '/games/block-puzzles?mode=rotate',
  '/games/dots-connect',
  '/games/dots-connect?mode=block-fill',
  '/games/dots-connect?mode=multi-fill',
  '/games/spatial-prime-snakes',
  '/games/spatial-hidden-snake',
  '/games/arrow-clearance',
  '/games/spatial-striped-snake',
  '/games/spatial-counted-loop',
  '/games/spatial-honeycomb-loops',
  '/games/spatial-marked-hex-loop',
  '/games/spatial-hex-arrows',
  '/games/navigator-hex-cycle',
  '/games/navigator-hex-rally',
  '/games/navigator-stone-route',
  '/games/navigator-jump-sums',
  '/games/navigator-dice-route',
  '/games/navigator-column-maze',
  '/games/spatial-four-winds',
  '/games/spatial-arrow-loop',
  '/games/spatial-pinball',
  '/games/spatial-weather-vanes',
  '/games/spatial-five-rings',
  '/games/spatial-triangle-labels',
  '/games/spatial-pyramid',
  '/games/spatial-digit-reassembly',
  '/games/spatial-distances',
  '/games/spatial-symmetric-line',
  '/games/spatial-unique-route',
  '/games/spatial-cuboid-snakes',
  '/games/spatial-keypad-swap',
  '/games/spatial-slide-pipe',
  '/games/flip-switch-panel',
  '/games/cube-marked-route',
  '/games/cube-face-route',
  '/games/spatial-section-snake',
  '/games/spatial-four-lamps',
  '/games/spatial-fewest-cuts',
  '/games/spatial-ten-pieces',
  '/games/spatial-polygon-corners',
  '/games/spatial-triangle-cuts',
  '/games/spatial-similar-cuts',
  '/games/spatial-hex-reassembly',
  '/games/spatial-clock-sectors',
  '/games/spatial-polyhedron-fly',
  '/games/spatial-city-wall',
  '/games/spatial-robot-loop',
  '/games/spatial-cube-number-loop',
  // Чемпионатные режимы «Пространства»: поля на ролях GameColors.
  '/games/world-castle-wall',
  '/games/world-yajilin',
  '/games/world-regional-yajilin',
  '/games/world-invisible-yajilin',
  '/games/world-balance-loop',
  '/games/world-country-road',
  '/games/world-crossing-masyu',
  '/games/world-full-loops',
  '/games/world-gemini-loop',
  '/games/world-kropki-loop',
  '/games/world-maxi-loop',
  '/games/world-maxi-masyu',
  '/games/world-mid-loop',
  '/games/world-rail-pool',
  '/games/world-simple-loop',
  '/games/world-sutuna-loop',
  '/games/world-symmetry-loop',
  '/games/world-geradeweg',
  '/games/world-transporter',
  '/games/world-traitor-loops',
  '/games/world-adjacent-walk',
  '/games/world-energy-walk',
  '/games/world-fire-walk',
  '/games/world-ice-walk',
  '/games/world-matrix-walk',
  '/games/world-miasma-walk',
  '/games/world-morning-walk',
  '/games/world-robotic-walk',
  '/games/world-water-walk',
  '/games/world-myopia',
  '/games/world-loop-mashup',
  '/games/world-invisible-slitherlink',
  '/games/world-singular-slitherlink',
  '/games/world-turning-slitherlink',
  '/games/world-mintonette',
  '/games/world-hungarian-numberlink',
  '/games/world-urumi-spirals',
  '/games/world-curve-data',
  '/games/world-snake-pit',
  '/games/world-ringring',
  '/games/world-persistence',
  '/games/world-golem-grad',
  '/games/world-double-country-road',
  '/games/world-permaculture',
  '/games/world-double-choco',
  '/games/world-compass',
  '/games/world-singular-compass',
  '/games/world-sashigane',
  '/games/world-gemini-regions',
  '/games/world-deshon',
  '/games/world-sashigane-deshon',
  '/games/world-double-choco-deshon',
  '/games/world-pentominous-deshon',
  '/games/world-recto',
  '/games/world-araf',
  '/games/world-hidato',
  '/games/world-knight-hidato',
  '/games/world-math-path',
  '/games/world-meandering-numbers',
  '/games/world-juosan',
  '/games/world-slash-pack',
  '/games/world-pentopia',
  '/games/world-quad-pentopia',
  '/games/world-sashikabe',
  '/games/world-hexa-path',
  '/games/world-triangle-maze',
  '/games/world-nagastra',
  '/games/world-yin-yang',
  '/games/world-tapa',
  '/games/world-heyawake',
  '/games/world-kurotto',
  '/games/world-physarum',
  '/games/world-cave',
  '/games/world-coral',
  '/games/world-island-nations',
  '/games/world-islands',
  '/games/world-lits-size',
  '/games/world-creek',
  '/games/world-cross-the-streams',
  '/games/world-lakes',
  '/games/world-oasis',
  '/games/world-futari',
  '/games/world-no-four',
  '/games/world-two-stars',
  '/games/world-ripple-effect',
  '/games/world-suguru',
  '/games/world-different-neighbours',
  '/games/world-sukoro',
  '/games/world-doppelblock',
  '/games/world-nemo',
  '/games/world-sudoku-entropic',
  '/games/world-sudoku-missing-arrow',
  '/games/world-sudoku-missing-thermo',
  '/games/world-sudoku-no-three',
  '/games/world-sudoku-apart-line',
  '/games/world-sudoku-tunnel',
  '/games/world-sudoku-slot',
  '/games/world-sudoku-trishula',
  '/games/world-sudoku-consecutive',
  '/games/world-sudoku-transparent',
  '/games/world-sudoku-termination',
  '/games/world-sudoku-squares',
  '/games/world-sudoku-enemies',
  '/games/world-sudoku-friends',
  '/games/world-sudoku-same-neighbours',
  '/games/world-sudoku-mirror',
  '/games/world-sudoku-escape',
  '/games/world-sudoku-diagonal-apart',
  '/games/world-sudoku-search-6',
  '/games/world-sudoku-weighted',
  '/games/world-sudoku-even-sandwich',
  // Раздел «Судоку» (задача 6016f895): поле на ролях GameColors, сверено с листом 11 в обеих темах.
  // «Самурай», «Фрактал», «Кошки» — не сверены с листом 25 (своя клавиатура и заливка выбора,
  // пять рамок полей, палитра областей), остаются классическими до своего PR.
  '/games/sudoku',
  // Логика и режимы Судоку: поля на ролях «Авроры» в светлой и тёмной темах.
  '/games/abc-diagonal',
  '/games/abc-hexagon',
  '/games/abc-second',
  '/games/counting-circles',
  '/games/cross-sums',
  '/games/easy-sums',
  '/games/exact-differences',
  '/games/figure-differences',
  '/games/grid-ribbons',
  '/games/hex-kakuro',
  '/games/honeycomb-differences',
  '/games/jigsaw-latin',
  '/games/letter-kakuro',
  '/games/magic-edge-sums',
  '/games/magic-pieces',
  '/games/number-location',
  '/games/nurikabe',
  '/games/product-search',
  '/games/rain-clouds',
  '/games/square-differences',
  '/games/square-gardens',
  '/games/street-map',
  '/games/strip-magnets',
  '/games/puzzles?mode=Magnets',
  '/games/sudoku-alternating-stripes',
  '/games/sudoku-anti-clone',
  '/games/sudoku-clone',
  '/games/sudoku-creasing',
  '/games/sudoku-flame-path',
  '/games/sudoku-pinocchio',
  '/games/tent-pairs',
  '/games/tower-minimax',
  '/games/tower-product',
  // «Поиск глазами» и «Счёт» (29a06aa2): поля на ролях GameColors с #401, Classic прежний.
  // Сверка с листами 11/14/23/24/27/28 — ~/Documents/TeamOps/psygames-design/acceptance-20261029/search-counting/.
  '/games/visual-search',
  '/games/find-differences',
  '/games/mahjong',
  '/games/schulte',
  '/games/schulte?series=1',
  '/games/object-tracker',
  '/games/sdmt',
  '/games/set-game',
  '/games/hidden-character',
  '/games/monster-traits',
  '/games/monster-traits?mode=missing',
  '/games/kids-find',
  '/games/search-runner',
  '/games/submarines',
  '/games/counter',
  '/games/math-slider',
  '/games/math-sprint',
  '/games/number-bonds',
  '/games/number-run',
  '/games/pattern',
  '/games/quick-count',
  '/games/posner',
  '/games/ant',
  // «Мнемотехники» (волна 3, OWNERSHIP_145: psygames-memory-hearing-claude-mac), 13.11.2026: поля на
  // ролях темы и GameColors (RMET — correct/wrong вместо литералов, «Дворец» — onStrong на номере
  // места); цвета лица в «Лицах и именах» — стимул. Кадры Аврора тёмная/светлая + Classic —
  // ~/dev/psygames/memory-hearing-chat/frames-2026-11-13/aurora/.
  '/games/memory-palace',
  '/games/faces-names',
  '/games/word-pairs',
  '/games/rmet',
};

class AuroraGameScope extends StatelessWidget {
  const AuroraGameScope({
    super.key,
    required this.route,
    required this.child,
    this.ready = auroraReadyRoutes,
  });

  /// Ключ игры в `HybridApp.native` — тот же, по которому она открывается.
  final String route;
  final Widget child;
  final Set<String> ready;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.extension<UiTemplateTheme>()?.template != UiTemplate.aurora) return child;
    // Рамка игры (шапка, счётчики, пауза — GameShell) в «Авроре» всегда, поле — только
    // когда маршрут готов (этап 6а, задача 045be21d).
    return AuroraFrame(
      theme: theme,
      child: ready.contains(route) ? child : Theme(
        data: classicShellTheme(theme.brightness).copyWith(
          extensions: [VictoryStyle.of(context)],
        ),
        child: child,
      ),
    );
  }
}

/// Тема рамки игры. [GameShell] рисует шапку, счётчики, нижний ряд и паузу в ней, даже
/// когда поле под [AuroraGameScope] ещё классическое: рамку переводит один раз каркас,
/// поле — раздел, своим PR.
class AuroraFrame extends InheritedWidget {
  const AuroraFrame({super.key, required this.theme, required super.child});

  final ThemeData theme;

  static ThemeData? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AuroraFrame>()?.theme;

  @override
  bool updateShouldNotify(AuroraFrame oldWidget) => oldWidget.theme != theme;
}
