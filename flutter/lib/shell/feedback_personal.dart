import 'app_update.dart';
import 'shared_state.dart';
import 'supabase_rpc.dart';

class PersonalFeedback {
  const PersonalFeedback({required this.dialog, required this.fixed});
  const PersonalFeedback.empty() : dialog = const [], fixed = const [];

  final List<Map<String, Object?>> dialog;
  final List<Map<String, Object?>> fixed;
  bool get isEmpty => dialog.isEmpty && fixed.isEmpty;
}

List<Map<String, Object?>> _rows(Object? data) => [
  for (final row in data is List ? data : const [])
    if (row is Map && row['id'] is String) row.cast<String, Object?>(),
];

/// Личный контур по приватному ключу автора (контракт bugfix README §PsyGames,
/// 21.12.2026). Один вызов psygames_bugfix_my_reports; старые RPC по
/// device/profile/person сняты с публичного доступа. Ключ хранит веб-половина в
/// общей памяти на активный профиль; без ключа — пусто без сети, чужую историю
/// по меткам не читаем. Ошибка сети — тоже пусто: блок личного просто не рисуется.
Future<PersonalFeedback> fetchPersonalFeedback(
  SharedState state,
  String appVersion, {
  SupabaseRpc? rpc,
}) async {
  // A test RPC is explicitly injected; the real backend stays off until its
  // report sanitization and reply contract are rolled out together.
  if (rpc == null && !const bool.fromEnvironment('PSYGAMES_FEEDBACK_AUTHOR_V1')) {
    return const PersonalFeedback.empty();
  }
  final profile = state.activeProfile;
  if (profile.isEmpty) return const PersonalFeedback.empty();
  final key = state.get('psygames_bugfix_author_key_$profile')?.trim() ?? '';
  if (!_isAuthorKey(key)) return const PersonalFeedback.empty();
  final client = rpc ?? SupabaseRpc(state);
  final result = await client.call('psygames_bugfix_my_reports', {
    'p_author_key': key,
    'p_limit': 60,
  });
  if (!result.ok) return const PersonalFeedback.empty();
  final rows = _rows(result.data);
  return PersonalFeedback(
    dialog: rows,
    fixed: [for (final row in rows) if (_isFixed(row, appVersion)) row],
  );
}

bool _isAuthorKey(String key) => RegExp(r'^[0-9a-f]{64}$').hasMatch(key);

/// Починка, уже доехавшая до установленной версии: есть заметка и версия не новее
/// приложения (semver-числа, как `isNewer` веба).
bool _isFixed(Map<String, Object?> row, String appVersion) {
  final version = row['fixed_in_version'];
  final note = row['fix_note'];
  return version is String &&
      version.isNotEmpty &&
      note is String &&
      note.trim().isNotEmpty &&
      !AppUpdate.isNewer(version, appVersion);
}
