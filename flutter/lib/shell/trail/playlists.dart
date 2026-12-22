import 'dart:convert';

typedef PlaylistRow = Map<String, Object?>;

/// Authored game data only. It has no player, progression cursor, or ordering
/// between games. The chooser can consume an in-memory or exported bundle.
final class TrailPlaylists {
  TrailPlaylists({
    required this.idField,
    required Map<String, List<PlaylistRow>> sources,
    List<PlaylistRow> opening = const [],
  }) : sources = Map.unmodifiable({
         for (final entry in sources.entries)
           entry.key: List<PlaylistRow>.unmodifiable(
             entry.value.map(Map<String, Object?>.unmodifiable),
           ),
       }),
       opening = List.unmodifiable(
         opening.map(Map<String, Object?>.unmodifiable),
       ) {
    if (idField != 'id' && idField != 'taskId') {
      throw const FormatException('Unknown task ID field');
    }
    if (this.sources.isEmpty || this.sources.keys.any((key) => key.isEmpty)) {
      throw const FormatException('No game sources');
    }
    final ids = <String>{};
    for (final row in [
      ...this.opening,
      ...this.sources.values.expand((x) => x),
    ]) {
      final id = row[idField];
      final route = row['route'];
      final level = row['gameLevel'];
      if (id is! String ||
          id.isEmpty ||
          route is! String ||
          !route.startsWith('/games/') ||
          level is! int ||
          level < 1) {
        throw const FormatException('Invalid playlist task');
      }
      if (!ids.add(id)) throw StateError('Duplicate playlist task: $id');
    }
  }

  final String idField;
  final Map<String, List<PlaylistRow>> sources;
  final List<PlaylistRow> opening;

  String encode() =>
      '${const JsonEncoder.withIndent('  ').convert({'version': 1, 'idField': idField, 'sources': sources, 'opening': opening})}\n';

  static TrailPlaylists decode(String raw) {
    final data = jsonDecode(raw);
    if (data is! Map<String, Object?> ||
        data['version'] != 1 ||
        data['idField'] is! String ||
        data['sources'] is! Map<String, Object?> ||
        data['opening'] is! List) {
      throw const FormatException('Unknown game playlist format');
    }
    List<PlaylistRow> rows(Object? value) {
      if (value is! List || value.any((row) => row is! PlaylistRow)) {
        throw const FormatException('Playlist must contain task objects');
      }
      return value.cast<PlaylistRow>();
    }

    return TrailPlaylists(
      idField: data['idField'] as String,
      sources: {
        for (final entry in (data['sources'] as Map<String, Object?>).entries)
          entry.key: rows(entry.value),
      },
      opening: rows(data['opening']),
    );
  }
}
