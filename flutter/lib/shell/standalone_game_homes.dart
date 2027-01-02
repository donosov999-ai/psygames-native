import 'puzzle_routes.g.dart';

/// Exact personal entry routes reviewed for a standalone pre-game home.
/// Composite modes keep their mini-hub; external callers never consult this registry.
abstract final class StandaloneGameHomes {
  static const counting = {
    '/games/math-sprint?mode=flash-sum',
    '/games/math-sprint?mode=decimal-roots',
    '/games/math-sprint?mode=signed-expressions',
    '/games/math-sprint?mode=digit-filter',
    '/games/math-sprint?mode=fraction-compare',
    '/games/math-sprint?mode=largest-result',
    '/games/math-sprint?mode=closest-denominator',
    '/games/math-sprint?mode=fraction-sum',
    '/games/math-sprint?mode=product-root',
    '/games/math-sprint?mode=division-remainder',
    '/games/math-sprint?mode=product-check',
    '/games/calendar-weekday',
    '/games/puzzles?mode=Mines',
    '/games/puzzles?mode=Guess',
  };

  static const search = {
    '/games/visual-search?mode=hidden-scenes',
    '/games/visual-search?mode=pose-match',
    '/games/visual-search?mode=prime-addresses',
    '/games/visual-search',
    '/games/submarines',
    '/games/submarines?duel=bot',
    '/games/submarines?duel=friend',
    '/games/puzzles?mode=Map',
    '/games/puzzles?mode=Dominosa',
  };

  static const spatial = {
    '/games/dots-connect',
    '/games/dots-connect?mode=block-fill',
    '/games/dots-connect?mode=multi-fill',
    '/games/puzzles?mode=Sokoban',
    '/games/puzzles?mode=Galaxies',
    '/games/puzzles?mode=Slant',
    '/games/puzzles?mode=Bridges',
    '/games/puzzles?mode=Train%20Tracks',
    '/games/puzzles?mode=Untangle',
    '/games/puzzles?mode=Flip',
    '/games/puzzles?mode=Cube',
    '/games/puzzles?mode=Black%20Box',
  };

  static const chess = {
    '/games/puzzles?mode=Signpost',
    '/games/puzzles?mode=Pegs',
    '/games/puzzles?mode=Inertia',
  };

  static const sudoku = {
    '/games/puzzles?mode=Unruly',
    '/games/puzzles?mode=Singles',
    '/games/puzzles?mode=Undead',
    '/games/puzzles?mode=Keen',
    '/games/puzzles?mode=Solo',
    '/games/puzzles?mode=Towers',
    '/games/puzzles?mode=Unequal',
    '/games/puzzles?mode=Filling',
    '/games/puzzles?mode=Tents',
    '/games/puzzles?mode=Rectangles',
    '/games/puzzles?mode=Palisade',
    '/games/puzzles?mode=Mosaic',
    '/games/puzzles?mode=Pattern',
    '/games/puzzles?mode=Range',
    '/games/puzzles?mode=Light%20Up',
    '/games/puzzles?mode=Magnets',
  };

  static const sorting = {
    '/games/number-slide',
    '/games/number-slide?mode=easy',
    '/games/number-slide?mode=hard',
    '/games/number-chains',
    '/games/number-chains?mode=easy',
    '/games/number-chains?mode=hard',
    '/games/goods-sort',
    '/games/goods-sort-daily',
    '/games/goods-sort-workshop',
    '/games/water-sort',
    '/games/ball-sort',
    '/games/nut-sort',
    '/games/cake-sort',
    '/games/pizza-sort',
    '/games/cake-place',
    '/games/falling-blocks',
    '/games/falling-blocks?mode=sand',
    '/games/falling-blocks?mode=fruit',
    '/games/block-puzzles',
    '/games/block-puzzles?mode=squares',
    '/games/block-puzzles?mode=wide',
    '/games/block-puzzles?mode=challenge',
    '/games/block-puzzles?mode=rotate',
    '/games/block-puzzles?mode=daily',
    '/games/hanoi',
    '/games/tower-london',
    '/games/puzzles?mode=Flood',
    '/games/puzzles?mode=Same%20Game',
    '/games/animal-queue',
    '/games/kids-sort',
    '/games/card-solitaire',
    '/games/card-solitaire?mode=freecell',
  };

  static const unranked = {
    '/games/block-puzzles?mode=daily',
    '/games/goods-sort-daily',
    // These series resume by their own position, never by the main dictation ladder.
    '/games/dictation?mode=championship-facts',
    '/games/dictation?mode=championship-words',
  };

  static const all = {
    ...counting,
    ...search,
    ...spatial,
    ...chess,
    ...sudoku,
    ...sorting,
  };

  static final _puzzleRoutes = puzzleRoutes().keys.toSet();

  /// Bundled puzzle cards are generated from the same modes as native routes.
  /// Do not match launch/preset URLs here: only manual catalogue card routes.
  static bool isTathamCard(String route) {
    final uri = Uri.parse(route);
    if (uri.path != '/games/puzzles') return false;
    if (uri.query.isEmpty) return true; // the existing catalogue alias
    final mode = uri.queryParameters['mode'];
    return uri.queryParameters.length == 1 &&
        mode != null &&
        _puzzleRoutes.contains(
          '/games/puzzles?mode=${Uri.encodeComponent(mode)}',
        );
  }

  /// The registered bare URL plays Unruly. Its home must use exactly the same
  /// rules, artwork and preferences as the explicit mode, without adding a card.
  static const puzzleAlias = '/games/puzzles';
  static const puzzleAliasMode = 'Unruly';

  static String? puzzleMode(String route) {
    final uri = Uri.parse(route);
    if (uri.path != puzzleAlias) return null;
    return uri.queryParameters['mode'] ?? puzzleAliasMode;
  }

  static String levelKey(String route) {
    final uri = Uri.parse(route);
    final mode = puzzleMode(route);
    if (mode != null) {
      return 'puzzles_${mode.toLowerCase().replaceAll(RegExp(r'\s+'), '_')}';
    }
    final variant = uri.queryParameters['mode'];
    switch (uri.path) {
      case '/games/number-slide':
        return 'number_slide_${variant ?? 'medium'}';
      case '/games/number-chains':
        return 'number_chains_${variant ?? 'medium'}';
      case '/games/falling-blocks':
        return 'falling_blocks_${variant ?? 'numbers'}';
      case '/games/block-puzzles':
        return 'block_puzzles_${variant ?? 'classic'}';
      case '/games/dots-connect':
        if (variant != null) return 'dots_${variant.replaceAll('-', '_')}';
      case '/games/card-solitaire':
        if (variant == 'freecell') return 'freecell';
      case '/games/submarines':
        if (uri.queryParameters['duel'] case final opponent?) {
          return 'submarines_duel_$opponent';
        }
    }
    return uri.pathSegments.last.replaceAll('-', '_');
  }
}
