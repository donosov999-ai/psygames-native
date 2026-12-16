import 'level_ladder.dart';
import 'shared_state.dart';

export 'shared_state.dart' show decodeLevelStars, encodeLevelStars;

/// Хранилище уровней ПОВЕРХ общей памяти — то самое место, где сходятся
/// перенесённая игра и игра, открытая в WebView.
///
/// 🔴 ИМЕНА КЛЮЧЕЙ БЕРУТСЯ У ВЕБ-СТОРОНЫ, А НЕ ПРИДУМЫВАЮТСЯ ЗАНОВО.
/// Лестница внутри себя зовёт ключи «игра.level» и «игра.best», а на диске они
/// обязаны лежать как `psygames_<игра>_level___shared__` — ровно так их пишет
/// frontend/src/hooks/usePersistentLevel.ts. Разойдутся имена — прогресс
/// разъедется молча: обе половины будут работать, показывая разные уровни.
///
/// С 17.12.2026 прогресс общий для всех тренировочных профилей: `_profile`
/// остаётся только для обратной совместимости сигнатуры, на ключи не влияет.
class SharedLevelStore implements LevelStore, StarsStore {
  SharedLevelStore(this.state, {String? profile})
      : _profile = profile;   // ignore: prefer_initializing_formals — поле приватное, параметр именованный

  final SharedState state;

  /// Задаётся только в пробах. В приложении профиль берётся из общей памяти
  /// КАЖДЫЙ раз, а не запоминается при создании: человек меняет профиль на ходу,
  /// и запомненное имя писало бы уровни в чужой ключ до перезапуска.
  final String? _profile;

  String get profile => SharedState.progressProfile(_profile ?? state.activeProfile);

  /// «dots_connect.level» → psygames_dots_connect_level___shared__
  String _map(String key) {
    final dot = key.lastIndexOf('.');
    if (dot < 0) return '${SharedState.prefix}${key}_$profile';
    final game = key.substring(0, dot);
    final what = key.substring(dot + 1);
    return '${SharedState.prefix}${game}_${what}_$profile';
  }

  @override
  Future<int?> readInt(String key) async {
    final raw = state.get(_map(key));
    if (raw == null) return null;
    return int.tryParse(raw);
  }

  @override
  Future<void> writeInt(String key, int value) async => state.set(_map(key), '$value');

  /// Звёзды — `psygames_<игра>_stars___shared__` JSON `{уровень: звёзды}`, как `levelStars.ts` веба.
  @override
  Future<Map<int, int>> readStars(String gameId) async => decodeLevelStars(state.get(_map('$gameId.stars')));

  @override
  Future<void> writeStars(String gameId, Map<int, int> stars) async =>
      state.set(_map('$gameId.stars'), encodeLevelStars(stars));
}
