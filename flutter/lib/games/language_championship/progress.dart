import '../../shell/shared_state.dart';
import '../../shell/game_preset.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';

/// A cursor is the number of completed rounds in one material bank.
class LanguageSeriesProgress {
  const LanguageSeriesProgress(this.state, this.series);

  final SharedState state;
  final String series;

  String get _key =>
      SharedState.gamePreferenceKey('language_series_v1_$series');

  int read(int length) =>
      (int.tryParse(state.get(_key) ?? '') ?? 0).clamp(0, length);

  Future<void> save(int completed) => state.set(_key, '$completed');

  bool get transient => GamePreset.isTransit || GamePreset.isWarmup;

  Future<LevelLadder> ladder(int length) async {
    final store = SharedLevelStore(state);
    final id = 'language_series_$series';
    // Migrate the old first-unsolved cursor without inventing earned stars.
    final completed = read(length);
    if (!transient &&
        completed > 0 &&
        await store.readInt('$id.level') == null) {
      final unlocked = (completed + 1).clamp(1, length);
      await store.writeInt('$id.level', unlocked);
      await store.writeInt('$id.best', unlocked);
    }
    final ladder = LevelLadder(gameId: id, store: store, maxLevel: length);
    await ladder.load();
    return ladder;
  }

  Future<void> record(
    LevelLadder ladder,
    int completed,
    int length, {
    int errors = 0,
  }) async {
    if (completed == 0) {
      if (!transient) {
        await save(0);
        await ladder.setLevel(1);
      }
      return;
    }
    ladder.restoreAttemptLevel(completed);
    await ladder.win(
      errors: errors,
      stars: errors == 0 ? 3 : 2,
      emitOutcome: transient,
    );
    if (!transient && completed > read(length)) await save(completed);
  }
}
