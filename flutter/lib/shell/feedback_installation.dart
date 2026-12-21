import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const feedbackAuthorBackendEnabled = bool.fromEnvironment(
  'PSYGAMES_FEEDBACK_AUTHOR_V1',
);

typedef FeedbackCredential = ({String key, String scope});

/// One reply capability per installation, independent of interface profiles.
/// The sandbox marker prevents reinstallation from adopting an old iOS
/// Keychain item. Only the marker lives in preferences, outside SharedState.
class FeedbackInstallation {
  FeedbackInstallation({
    required this.readScope,
    required this.writeScope,
    required this.readVault,
    required this.writeVault,
    this.randomHex = _secureHex,
  });

  static const scopeName = 'bugfix_feedback_installation_scope_v1';
  static const _vaultName = 'psygames.bugfix.installation.v1';
  static const _vault = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );
  static final instance = FeedbackInstallation(
    readScope: () async =>
        (await SharedPreferences.getInstance()).getString(scopeName),
    writeScope: (scope) async =>
        (await SharedPreferences.getInstance()).setString(scopeName, scope),
    readVault: () => _vault.read(key: _vaultName),
    writeVault: (value) => _vault.write(key: _vaultName, value: value),
  );

  final Future<String?> Function() readScope, readVault;
  final Future<bool> Function(String) writeScope;
  final Future<void> Function(String) writeVault;
  final String Function(int) randomHex;
  Future<FeedbackCredential?>? _creating;

  static final _slotPattern = RegExp(r'^[0-9a-f]{32}$');
  static final _keyPattern = RegExp(r'^[0-9a-f]{64}$');

  static String _secureHex(int length) {
    final random = Random.secure();
    return List.generate(
      length,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  Future<FeedbackCredential?> read() async {
    try {
      final scope = await readScope();
      if (scope == null || !_slotPattern.hasMatch(scope)) return null;
      final parts = (await readVault())?.split(':');
      if (parts == null ||
          parts.length != 2 ||
          parts.first != scope ||
          !_keyPattern.hasMatch(parts.last)) {
        return null;
      }
      return (scope: scope, key: parts.last);
    } catch (_) {
      return null;
    }
  }

  Future<FeedbackCredential?> getOrCreate() =>
      _creating ??= _getOrCreate().whenComplete(() => _creating = null);

  Future<FeedbackCredential?> _getOrCreate() async {
    try {
      final scope = await readScope();
      final stored = await readVault();
      if (scope != null && _slotPattern.hasMatch(scope)) {
        final parts = stored?.split(':');
        if (parts != null &&
            parts.length == 2 &&
            parts.first == scope &&
            _keyPattern.hasMatch(parts.last)) {
          return (scope: scope, key: parts.last);
        }
      }
      // Change the scope with the key. An offline row prepared under the old
      // scope must not be silently attached to a replacement capability.
      final fresh = (scope: randomHex(16), key: randomHex(32));
      if (!_slotPattern.hasMatch(fresh.scope) ||
          !_keyPattern.hasMatch(fresh.key)) {
        return null;
      }
      await writeVault('${fresh.scope}:${fresh.key}');
      if (!await writeScope(fresh.scope)) return null;
      return fresh;
    } catch (_) {
      return null;
    }
  }
}
