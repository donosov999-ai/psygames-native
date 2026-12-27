String normalizeGameSearch(String value) => value
    .toLowerCase()
    .replaceAll('\u0451', '\u0435')
    .replaceAll('’', "'")
    .replaceAll(RegExp(r'[\s\-‐‑–—]+'), ' ')
    .trim();

/// Exact displayed names, curated aliases, localized name substrings, URLs.
int? gameSearchRank({
  required String route,
  required String name,
  required String query,
  List<String> translations = const [],
  List<String> aliases = const [],
}) {
  final q = normalizeGameSearch(query);
  if (q.isEmpty) return 0;
  final displayed = normalizeGameSearch(name);
  if (displayed == q) return 0;
  if (aliases.any((a) => normalizeGameSearch(a) == q)) {
    return 1;
  }
  if (displayed.contains(q) ||
      translations.any((n) => normalizeGameSearch(n).contains(q))) {
    return 2;
  }
  if (normalizeGameSearch(route).contains(q)) return 3;
  // An address copied from navigation may contain percent escapes, whereas a
  // typed search can contain the corresponding plain text.
  var decodedQuery = q;
  if (query.contains('%')) {
    try {
      decodedQuery = normalizeGameSearch(Uri.decodeFull(query));
    } on FormatException {
      // Incomplete percent escapes typed in the search box are ordinary text.
    } on ArgumentError {
      // An invalid escape can also be reported as an invalid argument.
    }
  }
  if (normalizeGameSearch(Uri.decodeFull(route)).contains(decodedQuery)) return 3;
  return null;
}
