import 'package:flutter/material.dart';

import '../../shell/daily_calendar.dart';
import '../../shell/hub_screen.dart';
import '../../shell/standalone_game_homes.dart';
import '../../shell/shared_state.dart';
import '../authored_trails/registry.dart';
import '../block_puzzles/board.dart';
import '../block_puzzles/daily.dart';
import '../block_puzzles/screen.dart' show BlockPuzzlePreview;
import '../card_solitaire/klondike.dart' show Klondike;
import '../card_solitaire/screen.dart' show KlondikeBoard;
import '../falling_blocks/model.dart';
import '../falling_blocks/screen.dart';
import '../freecell/model.dart';
import '../freecell/screen.dart';
import '../goods_sort/challenges.dart';
import '../pentomino/deshon_course.dart';
import '../pentomino/deshon_screen.dart';
import '../pentomino/garland_course.dart';
import '../pentomino/garland_screen.dart';
import '../pentomino/pento_paint_course.dart';
import '../pentomino/pento_paint_screen.dart';
import '../pentomino/planet_rings_screen.dart';
import '../pentomino/pentonuri_course.dart';
import '../pentomino/statue_park_screen.dart';
import '../pentomino/placement_variants.dart';
import 'course_groups.dart';
import '../number_chains/model.dart';
import '../number_chains/screen.dart';
import '../number_slide/model.dart';
import '../number_slide/screen.dart';

/// РАЗВИЛКА «СОРТИРОВКА» — тонкий маршрут поверх общего хаба, как в вебе.
///
/// Здесь различаются ровно три вещи: ключ развилки, значок и градиент. Копии
/// экрана нет и быть не должно — разбор в шапке `HubScreen`.
///
/// ⚠️ ЧЕМ ЭТА РАЗВИЛКА ОТЛИЧАЕТСЯ ОТ ДРУГИХ (это в неё и собрано): здесь ход
/// ограничивает ВМЕСТИМОСТЬ, и главный дефицит — куда положить. Башни влиты
/// сюда же решением Дениса 06.09.2026.
class SortingHubScreen extends StatelessWidget {
  const SortingHubScreen({super.key, required this.state, this.isNative});

  final SharedState state;
  final bool Function(String route)? isNative;

  // Keep the registered card/engine identities. Entry homes don't regroup
  // the exercises or touch routes that the workout host calls directly.
  static final homeRoutes = StandaloneGameHomes.sorting.where((route) =>
      (!Uri.parse(route).hasQuery || StandaloneGameHomes.isTathamCard(route)) &&
      route != goodsDailyRoute && route != goodsWorkshopRoute).toSet();

  static final _pentominoModes = HubModeGroup(
    'pentomino',
    [
      '/games/pentomino',
      for (final mode in PlacementVariant.values) mode.route,
      deshonRoute,
      pentoPaintRoute,
      for (final mode in PlanetMode.values) mode.route,
      garlandRoute,
      pentonuriRoute,
      for (final mode in StatueParkMode.values) mode.route,
    ],
    previewAboveModes: true,
    showSetupShortcut: true,
    nativeHomeRoutes: const {'/games/pentomino'},
    setupLevelLimits: {
      for (final mode in PlacementVariant.values) mode.route: mode.levels.length,
      deshonRoute: deshonCourse.length,
      pentoPaintRoute: pentoPaintCourse.length,
      for (final mode in PlanetMode.values) mode.route: mode.length,
      garlandRoute: garlandCourse.length,
      pentonuriRoute: pentonuriCourse.length,
      for (final mode in StatueParkMode.values) mode.route: mode.levels.length,
    },
    extras: placementVariantCards,
  );

  static const _goodsModes = HubModeGroup(
    'goodsSort',
    [goodsClassicRoute, goodsDailyRoute, goodsWorkshopRoute],
    modeLabels: {goodsClassicRoute: 'classicLabel'},
    unrankedRoutes: {goodsDailyRoute},
    previewAboveModes: true,
    setupOnPlay: true,
    extras: [
      HubCard(
        route: goodsDailyRoute,
        icon: 'calendar',
        nameKey: 'goodsDailyOrder',
        descKey: '',
        type: null,
      ),
      HubCard(
        route: goodsWorkshopRoute,
        icon: 'basket',
        nameKey: 'goodsWorkshop',
        descKey: '',
        type: null,
        levelKey: goodsWorkshopId,
      ),
    ],
  );

  HubModeGroup get _blockModes => HubModeGroup(
    'blockPuzzles',
    [for (final mode in BlockMode.values) mode.route],
    extras: [
      for (final mode in BlockMode.values.skip(1))
        HubCard(
          route: mode.route,
          icon: 'grid',
          nameKey: 'blockMode_${mode.name}',
          descKey: 'blockRule_${mode.name}',
          type: null,
          levelKey: mode == BlockMode.daily ? null : mode.gameId,
        ),
    ],
    modeLabels: {BlockMode.classic.route: 'blockMode_classic'},
    modeDescriptions: {BlockMode.classic.route: 'blockRule_classic'},
    modeExamples: {
      for (final mode in BlockMode.values)
        mode.route: BlockPuzzlePreview(
          mode: mode,
          board: mode == BlockMode.daily
              ? BlockDailyStore(state).open(currentPuzzleDay()).board
              : null,
        ),
    },
    unrankedRoutes: {
      for (final mode in BlockMode.values)
        if (mode == BlockMode.daily) mode.route,
    },
    previewAboveModes: true,
    setupOnPlay: true,
  );

  static final _fallingCards = [
    for (final mode in FallingMode.values)
      HubCard(
        route: mode.route,
        icon: 'layers',
        nameKey: 'fallMode_${mode.name}',
        descKey: 'fallRule_${mode.name}',
        type: null,
        levelKey: mode.id,
      ),
  ];

  static final _fallingModes = HubModeGroup(
    'fallFamily',
    [for (final mode in FallingMode.values) mode.route],
    extras: _fallingCards.skip(1).toList(),
    modeExamples: {
      for (final mode in FallingMode.values)
        mode.route: FallingPreview(mode: mode),
    },
    previewAboveModes: true,
    setupOnPlay: true,
  );

  static final _chainCards = [
    for (final difficulty in [
      ChainDifficulty.medium,
      ChainDifficulty.easy,
      ChainDifficulty.hard,
    ])
      HubCard(
        route: difficulty.route,
        icon: 'grid',
        nameKey: difficulty.name,
        descKey: 'numberChainsRule',
        type: null,
        levelKey: difficulty.gameId,
      ),
  ];
  static final _chainModes = HubModeGroup(
    'numberChains',
    [for (final card in _chainCards) card.route],
    extras: _chainCards.skip(1).toList(),
    modeExamples: {
      for (final difficulty in ChainDifficulty.values)
        difficulty.route: NumberChainsPreview(difficulty: difficulty),
    },
    previewAboveModes: true,
    setupOnPlay: true,
  );

  static final _slideCards = [
    for (final mode in [
      SlideDifficulty.medium,
      SlideDifficulty.easy,
      SlideDifficulty.hard,
    ])
      HubCard(
        route: mode.route,
        icon: 'grid',
        nameKey: mode.name,
        descKey: 'numberSlideRule',
        type: null,
        levelKey: mode.gameId,
      ),
  ];
  static final _slideModes = HubModeGroup(
    'numberSlide',
    [for (final card in _slideCards) card.route],
    extras: _slideCards.skip(1).toList(),
    modeExamples: {
      for (final mode in SlideDifficulty.values)
        mode.route: NumberSlidePreview(mode: mode),
    },
    previewAboveModes: true,
    setupOnPlay: true,
  );

  static final _solitaires = HubModeGroup(
    'solitaireFamily',
    ['/games/card-solitaire', freeCellRoute],
    extras: const [
      HubCard(
        route: freeCellRoute,
        icon: 'copy-outline',
        nameKey: 'freecell',
        descKey: 'freecellRules',
        type: null,
        levelKey: freeCellId,
      ),
    ],
    modeExamples: {
      '/games/card-solitaire': FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: 390,
          height: 310,
          child: KlondikeBoard(game: Klondike.deal(674), height: 310),
        ),
      ),
      freeCellRoute: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: 390,
          height: 260,
          child: FreeCellBoard(game: FreeCell.deal(1), legend: false),
        ),
      ),
    },
    previewAboveModes: true,
    setupOnPlay: true,
  );

  @override
  Widget build(BuildContext context) => HubScreen(
    state: state,
    hubRoute: '/games/sorting-hub',
    pinnedTrail: HubTrailKind.sorting.previewCard,
    icon: Icons.filter_alt_outlined,
    gradient: const [Color(0xFFF7971E), Color(0xFF0EA5E9)],
    isNative: isNative,
    standaloneHomes: homeRoutes,
    additionalCards: [
      _fallingCards.first,
      _chainCards.first,
      _slideCards.first,
    ],
    modeGroups: [
      _pentominoModes,
      _goodsModes,
      _blockModes,
      _fallingModes,
      _chainModes,
      _slideModes,
      _solitaires,
    ],
    modeHomes: true,
  );
}
