import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 🔴 ДВА РЕЖИМА ЭКРАНА У КАЖДОЙ ИГРЫ — решение Дениса 06.12.2026.
///
/// Стандартный (с каркасом: шапка, шапочка, показатели, нижняя панель) и полный
/// экран (поле на весь экран, без шапки). Выбор делает человек значком в шапке
/// или пунктом паузы, и он запоминается ДЛЯ КАЖДОЙ ИГРЫ ОТДЕЛЬНО.
///
/// По умолчанию — то, что объявила игра ([GameShell.fieldOnly]): полный экран у
/// «Числового забега» и «Гимнастики для глаз», стандартный у остальных.
///
/// Игра режим не хранит и не рисует: она только объявляет, умеет ли жить без
/// шапки. Всё остальное — здесь и в [GameShell].
class GameScreenMode {
  GameScreenMode._();

  /// Меняется при каждом переключении: [GameShell] перестраивается по нему.
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  static final Map<String, bool> _chosen = {};
  static SharedPreferences? _prefs;

  static String _key(String id) => 'psygames_screen_fullscreen_$id';

  /// Игра = путь маршрута без параметров, кроме режима: у «Судоку» и его вариантов
  /// (`?mode=killer`) выбор свой, у одного и того же экрана с разной раздачей — общий.
  static String? idOf(String? route) {
    if (route == null || route.isEmpty) return null;
    final uri = Uri.tryParse(route);
    if (uri == null) return route;
    final mode = uri.queryParameters['mode'];
    return mode == null ? uri.path : '${uri.path}?mode=$mode';
  }

  /// Подгрузить сохранённые выборы. Без неё работает режим по умолчанию.
  static Future<void> ensureLoaded() async {
    if (_prefs != null) return;
    _prefs = await SharedPreferences.getInstance();
    changes.value++;
  }

  /// Выбор человека для игры; `null` — не выбирал, берётся умолчание игры.
  static bool? choice(String? id) {
    if (id == null) return null;
    return _chosen[id] ?? _prefs?.getBool(_key(id));
  }

  static void set(String id, {required bool fullscreen}) {
    _chosen[id] = fullscreen;
    _prefs?.setBool(_key(id), fullscreen);
    changes.value++;
  }

  @visibleForTesting
  static void debugReset() {
    _chosen.clear();
    _prefs = null;
  }
}
