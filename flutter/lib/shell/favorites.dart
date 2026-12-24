import 'dart:convert';

import 'shared_state.dart';

/// Служебные параметры шага запуска, которые НЕ входят в закладку: зарядка,
/// автостарт, транзит чужой лестницы/тропы и его задачи, настройка из хаба.
/// Звезда держит точный обычный вход в игру, а не тот шаг, откуда её нажали.
const Set<String> favoriteTransientParams = {
  'wu', 'progress', 'auto', 'quiet', 'calm',
  'ladderGame', 'ladderLevel', 'ladderRun',
  'trailTask', 'sudokuTrailIntro', 'sudokuCountingTrail', 'hubLevelSetup',
  // Лёгкие поля головоломок — уровни общей карты, отдельного входа у них нет.
  'puzzleSizeLadder',
};

/// Точный обычный вход открытой игры для избранного: путь адреса и параметры
/// режима без служебных флагов шага ([favoriteTransientParams]). `lvl` остаётся —
/// это обычная ступень игры. `null` — сохранять нечего (адреса нет).
({String route, Map<String, String> params})? favoriteEntry(
  String? currentRoute,
  Map<String, String> launchParams,
) {
  if (currentRoute == null) return null;
  final uri = Uri.tryParse(currentRoute);
  if (uri == null || uri.path.isEmpty) return null;
  final params = <String, String>{
    ...uri.queryParameters,
    ...launchParams,
  }..removeWhere((key, _) => favoriteTransientParams.contains(key));
  return _onOneMap(uri.path, params);
}

/// Прежние входы «Полегче» и «Судоку Тэтхэма»: их поля теперь уровни общей карты.
/// Номер прежней ступени на карте значит другое, поэтому `lvl` вместе с ней уходит.
({String route, Map<String, String> params}) _onOneMap(
  String route,
  Map<String, String> params,
) {
  final target = switch ((route, params['mode'])) {
    ('/games/sudoku', 'classic') => ('/games/sudoku-classic', null),
    ('/games/sudoku', 'junior-size') => ('/games/sudoku', 'junior'),
    ('/games/cats', 'sizes') => ('/games/cats', null),
    ('/games/puzzles', 'Solo') => ('/games/sudoku-classic', null),
    _ => null,
  };
  if (target == null) return (route: route, params: params);
  return (
    route: target.$1,
    params: {
      for (final e in params.entries)
        if (e.key != 'mode' && e.key != 'lvl') e.key: e.value,
      'mode': ?target.$2,
    },
  );
}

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
        if (e.key == 'puzzleSizeLadder') continue;
        if (e.key is String && e.value is String) params[e.key as String] = e.value as String;
      }
    }
    final entry = _onOneMap(route, params);
    return FavoriteGame(route: entry.route, params: entry.params, addedAt: addedAt);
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
      final games = [
        for (final row in list) ?FavoriteGame.fromJson(row),
      ]..sort((a, b) => b.addedAt.compareTo(a.addedAt));
      final seen = <String>{};
      return [for (final game in games) if (seen.add(game.id)) game];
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
