import '../games/diogen/modal_catalog.dart';
import 'catalog.dart';
import 'profile_catalog_playlist.dart';
import 'profiles.dart';
import 'recent_plays.dart';
import 'shared_state.dart';

enum CatalogOrder { recent, alphabet, frequent, recommended }

/// View preferences only. This never changes access, levels or saved games.
abstract final class CatalogOptions {
  static const orderParam = 'catalogOrder';
  static const profileParam = 'catalogProfile';

  static String key(SharedState state, String setting) =>
      'psygames_catalog_${setting}_v1_${state.activeProfile}';

  static CatalogOrder? parseOrder(String? value) {
    for (final order in CatalogOrder.values) {
      if (value == order.name) return order;
    }
    return null;
  }

  static CatalogOrder order(SharedState state) =>
      parseOrder(state.get(key(state, 'order'))) ??
      (ProfileCatalogPlaylist.read(state) == null
          ? CatalogOrder.recent
          : CatalogOrder.recommended);

  static bool profileOnly(SharedState state) {
    final chosen = state.get(key(state, 'scope'));
    if (chosen != null) return chosen == 'profile';
    // Standard starts with the full catalogue. The owner can still choose
    // its starter selection from the same dropdown.
    return state.activeProfile != 'free' && ProfileSelection(state).restricted;
  }
}

class ProfileSelection {
  ProfileSelection(SharedState state, [Catalog? catalog])
    : playlist = ProfileCatalogPlaylist.read(state, catalog),
      _ids = _read(
        Profiles.current.byId(state.activeProfile)?.raw['allowed_games'],
      );

  final Set<String>? _ids;
  final ProfileCatalogPlaylist? playlist;
  bool get restricted => playlist != null || (_ids?.isNotEmpty ?? false);

  static Set<String>? _read(Object? raw) =>
      raw is List ? raw.whereType<String>().toSet() : null;

  bool includes(String route, [String? id]) {
    if (playlist case final list?) {
      final parent = diogenModeByRoute[route]?.parent;
      return list.routes.any((r) {
        final card = ProfileCatalogPlaylist.cardRoute(r);
        return r == route || card == route || card == parent;
      });
    }
    if (!restricted) return true;
    if (_ids!.contains(id)) return true;
    final uri = Uri.tryParse(route);
    if (uri == null || uri.pathSegments.isEmpty) return false;
    return _ids.contains(uri.pathSegments.last.replaceAll('-', '_'));
  }
}

/// Use the same recorded rounds for recency, frequency, Home and the game
/// shortcuts. Opening a menu or preview does not move a game up the list.
class CatalogRanking {
  CatalogRanking(SharedState state, Catalog catalog)
    : _activity = RecentPlays.read(state, catalog).activity;

  final Map<String, ({int recency, int rounds})> _activity;

  int score(CatalogOrder order, Iterable<String> routes) {
    final keys = routes.toSet();
    var value = 0;
    for (final row in _activity.entries) {
      if (!keys.contains(row.key) &&
          !keys.contains(Uri.tryParse(row.key)?.path)) {
        continue;
      }
      if (order == CatalogOrder.frequent) {
        value += row.value.rounds;
      } else if (row.value.recency > value) {
        value = row.value.recency;
      }
    }
    return value;
  }

  List<T> sort<T>(
    List<T> baseline,
    CatalogOrder order, {
    required String Function(T) title,
    required Iterable<String> Function(T) routes,
  }) {
    if (order == CatalogOrder.recommended) return baseline;
    String alpha(T item) =>
        title(item).toLowerCase().replaceAll('\u0451', '\u0435');
    final keyed = [
      for (final (index, item) in baseline.indexed)
        (
          index: index,
          item: item,
          score: order == CatalogOrder.alphabet
              ? 0
              : score(order, routes(item)),
        ),
    ];
    keyed.sort((a, b) {
      final primary = order == CatalogOrder.alphabet
          ? alpha(a.item).compareTo(alpha(b.item))
          : b.score.compareTo(a.score);
      return primary == 0 ? a.index.compareTo(b.index) : primary;
    });
    return [for (final row in keyed) row.item];
  }
}
