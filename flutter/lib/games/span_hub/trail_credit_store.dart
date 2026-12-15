import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../picture_pairs/model.dart';
import 'trail_credit_source.dart';

/// Source adapter for the shell's ApplySourceCredit callback. The shell owns
/// serialization and retry; this writes only one source task's best stars.
Future<void> applySpanSourceCredit(
  SharedState state,
  String profile,
  SpanShellSourceKey source,
  int stars,
) async {
  if (profile.isEmpty ||
      stars < 1 ||
      stars > 3 ||
      !spanCreditSources.values.any((row) => row.shellKey == source)) {
    throw StateError('Invalid Span source credit');
  }
  final level = PairsCommonStep.levelForKey(source.sourceLevelId);
  if (level == null) throw StateError('Missing source board');
  final store = SharedLevelStore(state, profile: profile);
  final existing = await store.readStars(source.gameId);
  if ((existing[level] ?? 0) >= stars) return;
  await store.writeStars(source.gameId, {...existing, level: stars});
}
