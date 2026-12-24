import 'puzzle_routes.g.dart';

/// Exact personal entry routes reviewed for a standalone pre-game home.
/// Composite modes keep their mini-hub; external callers never consult this registry.
abstract final class StandaloneGameHomes {
  static const counting = {
    '/games/puzzles?mode=Mines',
    '/games/puzzles?mode=Guess',
  };

  static const search = {
    '/games/visual-search',
    '/games/submarines',
    '/games/puzzles?mode=Map',
    '/games/puzzles?mode=Dominosa',
  };

  static const spatial = {
    '/games/dots-connect',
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
    '/games/goods-sort',
    '/games/water-sort',
    '/games/ball-sort',
    '/games/nut-sort',
    '/games/cake-sort',
    '/games/pizza-sort',
    '/games/cake-place',
    '/games/hanoi',
    '/games/tower-london',
    '/games/puzzles?mode=Flood',
    '/games/puzzles?mode=Same%20Game',
    '/games/animal-queue',
    '/games/kids-sort',
    '/games/card-solitaire',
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
    return uri.pathSegments.last.replaceAll('-', '_');
  }
}
