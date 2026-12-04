import 'dart:convert';

import 'catalog.dart';
import 'playlist_fields.dart';
import 'profiles.dart';
import 'shared_state.dart';

/// Ordered discovery lists. They do not grant, restrict, or change progress.
class ProfileCatalogPlaylist {
  const ProfileCatalogPlaylist(this.start, this.next);

  final List<String> start;
  final List<String> next;

  Iterable<String> get routes => [...start, ...next];

  static ProfileCatalogPlaylist? read(SharedState state, [Catalog? catalog]) {
    final id = state.activeProfile;
    final raw = state.get(PlaylistFields.storageKey);
    if (raw != null) {
      try {
        final saved = jsonDecode(raw);
        final profiles = saved is Map ? saved[PlaylistFields.profiles] : null;
        final profile = profiles is Map ? profiles[id] : null;
        final custom = _parse(
          profile is Map ? profile[PlaylistFields.catalog] : null,
          catalog,
        );
        if (custom != null) return custom;
      } on FormatException {
        // A corrupt saved file must not erase the bundled playlist.
      }
    }
    return factory(id, catalog);
  }

  static ProfileCatalogPlaylist? factory(String id, [Catalog? catalog]) =>
      _parse(Profiles.current.catalogPlaylists[id], catalog);

  static ProfileCatalogPlaylist? _parse(Object? value, Catalog? catalog) {
    if (value is! Map) return null;
    final seen = <String>{};
    List<String> parse(Object? list) => list is! List
        ? const []
        : [
            for (final route in list.whereType<String>())
              if (route.startsWith('/games/') &&
                  (catalog == null || entryFor(catalog, route) != null) &&
                  seen.add(route))
                route,
          ];
    final start = parse(value[PlaylistFields.start]);
    if (start.isEmpty) return null;
    return ProfileCatalogPlaylist(start, parse(value[PlaylistFields.next]));
  }

  /// Personal mode aliases share a catalogue card without changing its launch URL.
  static String cardRoute(String route) => switch (route) {
    '/games/picture-pairs?pairsMode=kids' ||
    '/games/picture-pairs?pairsMode=levels' => '/games/picture-pairs',
    _ => route,
  };

  static CatalogEntry? entryFor(Catalog catalog, String route) {
    final match = cardRoute(route);
    for (final entry in catalog.entries) {
      if (!entry.hub && entry.route == match) return entry;
    }
    return null;
  }

  String launchFor(String card) =>
      routes.where((r) => cardRoute(r) == card).firstOrNull ?? card;
}
