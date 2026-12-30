import 'dart:math' show Random, max;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../games/animal_queue/model.dart';
import '../games/animal_queue/screen.dart' show AnimalQueueBoard;
import '../games/block_puzzles/board.dart';
import '../games/block_puzzles/challenges.dart';
import '../games/block_puzzles/daily.dart';
import '../games/block_puzzles/screen.dart' show BlockPuzzlePreview;
import '../games/cake_place/board.dart';
import '../games/cake_place/model.dart';
import '../games/cake_sort/board.dart';
import '../games/cake_sort/level_bank.dart';
import '../games/card_solitaire/klondike.dart';
import '../games/card_layout/screen.dart' show CardLayoutPreview;
import '../games/pentomino/screen.dart' show PentominoPreview;
import '../games/card_solitaire/screen.dart' show KlondikeBoard, KlondikeSeeds;
import '../games/falling_blocks/model.dart';
import '../games/falling_blocks/screen.dart' show FallingPreview;
import '../games/number_chains/model.dart';
import '../games/number_chains/screen.dart' show NumberChainsPreview;
import '../games/number_slide/model.dart';
import '../games/number_slide/screen.dart' show NumberSlidePreview;
import '../games/freecell/model.dart';
import '../games/freecell/screen.dart';
import '../games/dots_connect/board.dart';
import '../games/dots_connect/level_bank.dart';
import '../games/dots_connect/model.dart';
import '../games/goods_sort/challenges.dart';
import '../games/goods_sort/model.dart' show GoodsLevelSet;
import '../games/goods_sort/sets.dart';
import '../games/goods_sort/setup_preview.dart';
import '../games/hanoi/board.dart';
import '../games/hanoi/model.dart' show HanoiState;
import '../games/kids_sort/screen.dart' show KidsSortSetupField;
import '../games/sort_tubes/board.dart';
import '../games/sort_tubes/level_bank.dart';
import '../games/submarines/screen.dart'
    show SeaDuelSetupField, SubmarinesSetupField;
import '../games/submarines/duel_model.dart';
import '../games/tower_london/board.dart';
import '../games/tower_london/level_bank.dart';
import '../games/pentomino/placement_variants.dart';
import '../games/pentomino/deshon_course.dart';
import '../games/pentomino/deshon_screen.dart';
import '../games/pentomino/deshon_view.dart';
import '../games/pentomino/partition.dart';
import '../games/pentomino/pento_paint.dart';
import '../games/pentomino/pento_paint_course.dart';
import '../games/pentomino/pento_paint_screen.dart';
import '../games/pentomino/pento_paint_view.dart';
import '../games/pentomino/planet_rings_screen.dart';
import '../games/pentomino/garland_course.dart';
import '../games/pentomino/garland_screen.dart';
import '../games/pentomino/pentonuri_course.dart';
import '../games/pentomino/statue_park_screen.dart';
import '../games/pentomino/contact_view.dart';
import '../games/visual_search/screen.dart' show VisualSearchSetupField;
import 'daily_calendar.dart';
import 'l10n.dart';
import 'setup_scroll.dart';
import 'shared_level_store.dart';
import 'shared_state.dart';

/// A passive sample supplied by the game. It can select a board, but it does
/// not instantiate the game screen, attach handlers or write the level.
typedef HubSetupField = ({
  int? lastLevel,
  Widget Function(int level) board,
});

/// Draws the selected mode in the shared preview window without mounting a
/// game screen or changing progress. The route key resets the sample on select.
class HubModeFieldExample extends StatefulWidget {
  const HubModeFieldExample({
    super.key,
    required this.route,
    required this.level,
    required this.state,
    required this.icon,
  });

  final String route;
  final int level;
  final SharedState state;
  final IconData icon;

  @override
  State<HubModeFieldExample> createState() => _HubModeFieldExampleState();
}

class _HubModeFieldExampleState extends State<HubModeFieldExample> {
  Future<HubSetupField?>? _example;
  double? _width;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width = MediaQuery.sizeOf(context).width;
    if (width != _width) {
      _width = width;
      _example = _load(width);
    }
  }

  Future<HubSetupField?> _load(double width) async {
    final route = widget.route;
    final profile = widget.state.activeProfile;
    if (route == goodsClassicRoute) {
      final sets = await GoodsSets.load();
      final best = await SharedLevelStore(widget.state).readInt('goods_sort.best');
      final reached = max(best ?? 1, widget.level);
      final set = sets.byKey(sets.selectedFor(widget.state, reached));
      final bank = GoodsLevelSet.fromJsonString(
        await loadGoodsLevelData(set),
        width: width,
      );
      if (bank.levels.isEmpty) return null;
      return (
        lastLevel: bank.levels.length,
        board: (level) => GoodsSetupField(level: bank.byLevel(level), profile: profile),
      );
    }
    if (route == goodsDailyRoute) {
      final order = (await GoodsDailyBank.load()).on(currentPuzzleDay());
      if (order == null) return null;
      return (
        lastLevel: 1,
        board: (_) => GoodsSetupField(level: order.level, profile: profile),
      );
    }
    if (route == goodsWorkshopRoute) {
      final course = goodsWorkshop();
      return (
        lastLevel: course.length,
        board: (level) => GoodsSetupField(level: course[level - 1].level, profile: profile),
      );
    }
    return loadHubSetupField(route, state: widget.state);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<HubSetupField?>(
    future: _example,
    builder: (_, snapshot) {
      final preview = snapshot.data;
      if (preview == null) return Icon(widget.icon, size: 48);
      return KeyedSubtree(
        key: ValueKey('hub-mode-field-${widget.route}'),
        child: preview.board(widget.level.clamp(1, preview.lastLevel ?? 999)),
      );
    },
  );
}

Future<HubSetupField?> loadHubSetupField(String path, {SharedState? state}) async {
  final statue = StatueParkMode.values.where((mode) => mode.route == path).firstOrNull;
  if (statue != null) {
    return (lastLevel: statue.levels.length, board: (level) => statueParkPreview(statue, level - 1));
  }
  if (path == garlandRoute) {
    return (lastLevel: garlandCourse.length, board: (level) => garlandPreview(level - 1));
  }
  if (path == pentonuriRoute) {
    return (
      lastLevel: pentonuriCourse.length,
      board: (level) => PentoPaintField(
        PentoPaintBoard(pentonuriCourse[level - 1].puzzle),
      ),
    );
  }
  final planet = PlanetMode.values.where((mode) => mode.route == path).firstOrNull;
  if (planet != null) {
    return (lastLevel: planet.length, board: (level) => planetPreview(planet, level - 1));
  }
  if (path == pentoPaintRoute) {
    return (
      lastLevel: pentoPaintCourse.length,
      board: (level) => PentoPaintField(
        PentoPaintBoard(pentoPaintCourse[level - 1].puzzle),
      ),
    );
  }
  if (path == deshonRoute) {
    return (
      lastLevel: deshonCourse.length,
      board: (level) => DeshonField(DeshonBoard(deshonCourse[level - 1].puzzle)),
    );
  }
  final placement = PlacementVariant.values.where((mode) => mode.route == path).firstOrNull;
  if (placement != null) {
    return (
      lastLevel: placement.levels.length,
      board: (level) => PlacementPreview(
        placement.levels[level - 1].puzzle,
        showPieces: true,
      ),
    );
  }
  final slideDifficulty = SlideDifficulty.values.where((mode) => mode.route == path).firstOrNull;
  if (slideDifficulty != null) {
    return (lastLevel: SlideDifficulty.courseLength, board: (level) => NumberSlidePreview(mode: slideDifficulty, level: level));
  }
  final chainDifficulty = ChainDifficulty.values.where((mode) => mode.route == path).firstOrNull;
  if (chainDifficulty != null) {
    return (lastLevel: ChainDifficulty.courseLength, board: (level) => NumberChainsPreview(difficulty: chainDifficulty, level: level));
  }
  final fallingMode = FallingMode.values.where((mode) => mode.route == path).firstOrNull;
  if (fallingMode != null) {
    return (lastLevel: fallingMode.goals.length, board: (level) => FallingPreview(mode: fallingMode, level: level));
  }
  final blockMode = BlockMode.values.where((mode) => mode.route == path).firstOrNull;
  if (blockMode != null) {
    return (
      lastLevel: blockMode.ranked ? blockLevelBank(blockMode).length
          : blockMode == BlockMode.daily ? 1 : BlockMode.scoreGoals.length,
      board: (int level) => BlockPuzzlePreview(
        mode: blockMode,
        level: level,
        board: blockMode == BlockMode.daily && state != null
            ? BlockDailyStore(state).open(DateTime.now()).board
            : blockMode.authored ? null : BlockBoard.endless(blockMode, 3421 + (level - 1) * 7919),
      ),
    );
  }
  final duel = SeaDuelOpponent.values.where((mode) => mode.route == path).firstOrNull;
  if (duel != null) {
    return (
      lastLevel: duel.levelCount,
      board: (level) => SeaDuelSetupField(opponent: duel, level: level),
    );
  }
  switch (path) {
    case '/games/dots-connect':
    case '/games/dots-connect?mode=block-fill':
    case '/games/dots-connect?mode=multi-fill':
      final mode = DotsMode.values.firstWhere(
        (mode) => mode.route == path,
        orElse: () => DotsMode.classic,
      );
      final bank = await loadDotsLevelBank(mode);
      if (bank.levels.isEmpty) return null;
      return (
        lastLevel: bank.levels.length,
        board: (level) {
          final puzzle = bank.byLevel(level);
          return Semantics(
            label: '${L.t(mode.titleKey)} · ${puzzle.playableCells}',
            child: LayoutBuilder(
              builder: (_, bounds) => DotsBoard(
                key: ValueKey('dots-preview-$level'),
                level: puzzle,
                game: DotsGame(puzzle),
                fieldHeight: bounds.hasBoundedHeight
                    ? bounds.maxHeight
                    : GameSetupPreview.height,
              ),
            ),
          );
        },
      );
    case '/games/submarines':
      return (
        lastLevel: null,
        board: (level) => SubmarinesSetupField(
          key: ValueKey('submarines-preview-$level'),
          level: level,
        ),
      );
    case '/games/water-sort':
      return _loadTubes(TubeSkin.water);
    case '/games/ball-sort':
      return _loadTubes(TubeSkin.balls);
    case '/games/nut-sort':
      return _loadTubes(TubeSkin.nuts);
    case '/games/cake-sort':
      return _loadCakeTable(CakeSkin.cake);
    case '/games/pizza-sort':
      return _loadCakeTable(CakeSkin.pizza);
    case '/games/cake-place':
      final levels = PlaceLevelSet.fromJsonString(
          await rootBundle.loadString('assets/levels/cake_place.json'));
      return (
        lastLevel: null,
        board: (level) => _fitBoard(
          width: 390,
          height: 420,
          board: PlaceTable(
            key: ValueKey('cake-place-preview-$level'),
            game: PlaceGame.start(levels.byLevel(level)),
            height: 420,
            selected: null,
          ),
        ),
      );
    case '/games/card-layout':
      return (lastLevel: 1, board: (_) => const CardLayoutPreview());
    case '/games/pentomino':
      return (lastLevel: 1, board: (_) => const PentominoPreview());
    case freeCellRoute:
      return (
        lastLevel: FreeCell.levelCount,
        board: (level) => _fitBoard(
          width: 390, height: 265,
          board: FreeCellBoard(game: FreeCell.deal(level), legend: false),
        ),
      );
    case '/games/card-solitaire':
      final seeds = await KlondikeSeeds.load();
      return (
        lastLevel: null,
        board: (level) {
          final deal = seeds.forLevel(level);
          return _fitBoard(
            width: 390,
            height: 420,
            board: KlondikeBoard(
              key: ValueKey('card-solitaire-preview-$level'),
              game: Klondike.deal(deal.seed, drawCount: deal.draw),
              height: 420,
            ),
          );
        },
      );
    case '/games/hanoi':
      return (
        lastLevel: null,
        board: (level) => _fitBoard(
          width: 430,
          height: 224,
          board: HanoiBoard(
            key: ValueKey('hanoi-preview-$level'),
            state: HanoiState.start(level),
            fieldHeight: 224,
            selected: null,
          ),
        ),
      );
    case '/games/tower-london':
      final bank = await loadTowerLondonLevelBank();
      if (bank.levels.isEmpty) return null;
      return (
        lastLevel: null,
        board: (level) {
          final puzzle = bank.byLevel(level).puzzles.first;
          return _fitBoard(
            width: 430,
            height: 240,
            board: TolBoard(
              key: ValueKey('tower-london-preview-$level'),
              state: puzzle.start.copy(),
              goal: puzzle.goal,
              fieldHeight: 240,
              selected: null,
            ),
          );
        },
      );
    case '/games/animal-queue':
      final samples = <int, AnimalQueue>{};
      return (
        lastLevel: null,
        board: (int level) => _fitBoard(
          width: 630,
          height: 380,
          board: AnimalQueueBoard(
            key: ValueKey('animal-queue-preview-$level'),
            game: samples.putIfAbsent(
              level,
              () => generateQueue(level, Random(700 + level), attempts: 1).game,
            ),
          ),
        ),
      );
    case '/games/kids-sort':
      return (
        lastLevel: null,
        board: (level) => KidsSortSetupField(
          key: ValueKey('kids-sort-preview-$level'),
          level: level,
        ),
      );
    case '/games/visual-search':
      return (
        lastLevel: null,
        board: (level) => _fitBoard(
          width: 468,
          height: 380,
          board: VisualSearchSetupField(
            key: ValueKey('visual-search-preview-$level'),
            level: level,
          ),
        ),
      );
    default:
      return null;
  }
}

Widget _fitBoard({required double width, required double height, required Widget board}) =>
    Padding(
      padding: const EdgeInsets.all(4),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(width: width, height: height, child: board),
      ),
    );

Future<HubSetupField?> _loadCakeTable(CakeSkin skin) async {
  final bank = await loadCakeLevelBank();
  if (bank.levels.isEmpty) return null;
  return (
    lastLevel: null,
    board: (level) {
      const renderHeight = 340.0;
      final puzzle = bank.byLevel(level);
      return Padding(
        padding: const EdgeInsets.all(4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: 590,
            height: renderHeight,
            child: CakeTable(
              key: ValueKey('cake-preview-${skin.name}-$level'),
              board: puzzle.freshBoard(),
              fieldHeight: renderHeight,
              skin: skin,
              selected: null,
              selectedType: null,
            ),
          ),
        ),
      );
    },
  );
}

Future<HubSetupField?> _loadTubes(TubeSkin skin) async {
  final assets = await loadTubeLevelBank(skin: skin);
  if (assets.bank.levels.isEmpty || assets.palette.isEmpty) return null;
  return (
    // Like the real game, later levels cycle through the authored bank tail.
    lastLevel: null,
    board: (level) {
      final puzzle = assets.bank.byLevel(level);
      // Vessels keep their minimum tap size in a real round. Render the whole
      // passive board at full size and fit it into the preview card.
      const renderHeight = 390.0;
      return Padding(
        padding: const EdgeInsets.all(6),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: 620,
            height: renderHeight,
            child: TubesField(
              key: ValueKey('tubes-preview-${skin.name}-$level'),
              field: puzzle.freshField(),
              fieldHeight: renderHeight,
              skin: skin,
              palette: assets.palette,
              hidden: puzzle.hidden,
              selected: null,
            ),
          ),
        ),
      );
    },
  );
}
