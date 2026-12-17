import 'dart:convert';

import 'shared_state.dart';

/// Одна запись избранного: маршрут игры плюс параметры выбранного режима.
/// Хранится глобально, а не по профилю — как и весь прогресс.
class FavoriteGame {
  const FavoriteGame({required this.route, required this.params, required this.addedAt});

  final String route;
  final Map<String, String> params;
  final int addedAt;

  String get id => '$route?${Uri(queryParameters: params).query}';

  Map<String, Object?> toJson() => {
    'route': route,
    'params': params,
    'addedAt': addedAt,
  };

  static FavoriteGame? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final route = raw['route'];
    final addedAt = raw['addedAt'];
    if (route is! String || route.isEmpty || addedAt is! int) return null;
    final params = <String, String>{};
    if (raw['params'] is Map) {
      for (final e in (raw['params'] as Map).entries) {
        if (e.key is String && e.value is String) params[e.key as String] = e.value as String;
      }
    }
    return FavoriteGame(route: route, params: params, addedAt: addedAt);
  }
}

class FavoritesStore {
  FavoritesStore(this.state);

  final SharedState state;
  static const key = 'psygames_favorites_v1';

  List<FavoriteGame> load() {
    final raw = state.get(key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List;
      return [
        for (final row in list) ?FavoriteGame.fromJson(row),
      ]..sort((a, b) => b.addedAt.compareTo(a.addedAt));
    } catch (_) {
      return const [];
    }
  }

  bool contains(String route, Map<String, String> params) {
    final id = FavoriteGame(route: route, params: params, addedAt: 0).id;
    return load().any((g) => g.id == id);
  }

  Future<void> toggle(String route, Map<String, String> params) async {
    final id = FavoriteGame(route: route, params: params, addedAt: 0).id;
    final current = load();
    if (current.any((g) => g.id == id)) {
      await _save(current.where((g) => g.id != id).toList());
      return;
    }
    await _save([
      ...current,
      FavoriteGame(route: route, params: params, addedAt: DateTime.now().millisecondsSinceEpoch),
    ]);
  }

  Future<void> _save(List<FavoriteGame> games) async {
    await state.set(key, jsonEncode([for (final g in games) g.toJson()]));
  }
}
