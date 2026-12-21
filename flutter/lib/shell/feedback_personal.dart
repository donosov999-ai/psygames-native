import 'app_update.dart';
import 'feedback_installation.dart';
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

/// Read only replies for this installation, without creating a key just to poll.
Future<PersonalFeedback> fetchPersonalFeedback(
  SharedState state,
  String appVersion, {
  SupabaseRpc? rpc,
  FeedbackInstallation? installation,
}) async {
  // A test RPC is explicitly injected; the real backend stays off until its
  // report sanitization and reply contract are rolled out together.
  if (rpc == null && !feedbackAuthorBackendEnabled) {
    return const PersonalFeedback.empty();
  }
  final vault = installation ?? FeedbackInstallation.instance;
  final credential = await vault.read();
  if (credential == null) return const PersonalFeedback.empty();
  final client = rpc ?? SupabaseRpc(state);
  final result = await client.call('psygames_bugfix_my_reports', {
    'p_author_key': credential.key,
    'p_limit': 60,
  });
  if (!result.ok || await vault.read() != credential) {
    return const PersonalFeedback.empty();
  }
  final rows = _rows(result.data);
  return PersonalFeedback(
    dialog: rows,
    fixed: [
      for (final row in rows)
        if (_isFixed(row, appVersion)) row,
    ],
  );
}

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
