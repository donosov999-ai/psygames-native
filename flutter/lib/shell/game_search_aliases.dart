/// Alternate names for existing games. Variants with a different win condition
/// get their own names and routes instead of an alias.
const gameSearchAliases = <String, List<String>>{
  '/games/puzzles?mode=Pearl': ['Масю', 'Мася', 'Masyu', 'Pearl', 'Pearl Loop'],
  '/games/sudoku?mode=towers': ['Skyscrapers', 'Towers', 'Tatham’s Towers'],
  '/games/puzzles?mode=Loopy': ['Loopy', 'Closed Loop'],
  '/games/puzzles?mode=Mines': ['Mines', 'Minesweeper', 'Сапер'],
  '/games/puzzles?mode=Tents': ['Tents', 'Tents by the Trees', 'Палатки'],
  '/games/puzzles?mode=Magnets': ['Magnets'],
  '/games/puzzles?mode=Rectangles': ['Rectangles'],
  '/games/puzzles?mode=Signpost': ['Signpost', 'Signposts'],
  '/games/puzzles?mode=Dominosa': ['Dominosa', 'Dominoes'],
  '/games/puzzles?mode=Fifteen': ['Fifteen', '15 Puzzle'],
  '/games/puzzles?mode=Cube': ['Rolling Cube'],
  '/games/puzzles?mode=Map': ['Map Colouring', 'Map Coloring'],
  '/games/puzzles?mode=Light%20Up': ['Light Up'],
  '/games/puzzles?mode=Palisade': ['Palisade'],
  '/games/puzzles?mode=Net': ['Net'],
};

String normalizeGameSearch(String value) => value
    .toLowerCase()
    .replaceAll('ё', 'е')
    .replaceAll('’', "'")
    .replaceAll(RegExp(r'[\s\-‐‑–—]+'), ' ')
    .trim();

/// Exact displayed names, curated aliases, localized name substrings, URLs.
int? gameSearchRank({
  required String route,
  required String name,
  required String query,
  List<String> translations = const [],
}) {
  final q = normalizeGameSearch(query);
  if (q.isEmpty) return 0;
  final displayed = normalizeGameSearch(name);
  if (displayed == q) return 0;
  if (gameSearchAliases[route]?.any((a) => normalizeGameSearch(a) == q) ??
      false) {
    return 1;
  }
  if (displayed.contains(q) ||
      translations.any((n) => normalizeGameSearch(n).contains(q))) {
    return 2;
  }
  if (normalizeGameSearch(Uri.decodeFull(route)).contains(q)) return 3;
  return null;
}
