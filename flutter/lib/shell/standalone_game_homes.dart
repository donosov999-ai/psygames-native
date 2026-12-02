import 'puzzle_routes.g.dart';

/// Exact personal entry routes reviewed for a standalone pre-game home.
/// Composite modes keep their mini-hub; external callers never consult this registry.
abstract final class StandaloneGameHomes {
  static const counting = {
    '/games/pattern',
    '/games/quick-count',
    '/games/puzzles?mode=Mines',
    '/games/puzzles?mode=Range',
    '/games/puzzles?mode=Guess',
  };

  static const search = {
    '/games/visual-search',
    '/games/find-differences',
    '/games/hidden-character',
    '/games/object-tracker',
    '/games/sdmt',
    '/games/set-game',
    '/games/kids-find',
    '/games/search-runner',
    '/games/submarines',
    '/games/puzzles?mode=Map',
    '/games/puzzles?mode=Dominosa',
  };

  static const spatial = {
    '/games/dots-connect',
    '/games/one-line',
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
  };

  static const sorting = {
    '/games/goods-sort',
    '/games/water-sort',
    '/games/ball-sort',
    '/games/nut-sort',
    '/games/cake-sort',
    '/games/pizza-sort',
    '/games/hanoi',
    '/games/tower-london',
    '/games/puzzles?mode=Flood',
    '/games/puzzles?mode=Same%20Game',
    '/games/animal-queue',
    '/games/kids-sort',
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
    final mode = uri.queryParameters['mode'];
    return uri.path == '/games/puzzles' &&
        uri.queryParameters.length == 1 &&
        mode != null &&
        _puzzleRoutes.contains(
          '/games/puzzles?mode=${Uri.encodeComponent(mode)}',
        );
  }

  static String levelKey(String route) {
    final uri = Uri.parse(route);
    final mode = uri.queryParameters['mode'];
    if (uri.path == '/games/puzzles' && mode != null) {
      return 'puzzles_${mode.toLowerCase().replaceAll(RegExp(r'\s+'), '_')}';
    }
    return uri.pathSegments.last.replaceAll('-', '_');
  }
}
