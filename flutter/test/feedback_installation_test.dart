import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/feedback_installation.dart';

void main() {
  test(
    'one concurrent initialization, then both consumers read the same vault',
    () async {
      String? scope;
      String? secret;
      var writes = 0;
      final installation = FeedbackInstallation(
        readScope: () async => scope,
        readVault: () async => secret,
        writeScope: (value) async {
          scope = value;
          return true;
        },
        writeVault: (value) async {
          writes++;
          secret = value;
        },
      );
      expect(await installation.read(), isNull);
      final pair = await Future.wait([
        installation.getOrCreate(),
        installation.getOrCreate(),
      ]);
      expect(pair.first, isNotNull);
      expect(pair.first, pair.last);
      expect(await installation.read(), pair.first);
      expect(scope, hasLength(32));
      expect(secret, '$scope:${pair.first!.key}');
      expect(writes, 1);
      // Keychain can outlive an app installation, but old credentials cannot.
      scope = null;
      expect(await installation.read(), isNull);
      final fresh = await installation.getOrCreate();
      expect(fresh, isNotNull);
      expect(fresh!.key, isNot(pair.first!.key));
      expect(fresh.scope, isNot(pair.first!.scope));
      expect(writes, 2);
    },
  );

  test(
    'vault unavailable or installation marker not saved: fail closed',
    () async {
      final unavailable = FeedbackInstallation(
        readScope: () async => null,
        writeScope: (_) async => false,
        readVault: () async => throw StateError('unavailable'),
        writeVault: (_) async => throw StateError('unavailable'),
      );
      expect(await unavailable.read(), isNull);
      expect(await unavailable.getOrCreate(), isNull);
      final markerFailed = FeedbackInstallation(
        readScope: () async => null,
        writeScope: (_) async => false,
        readVault: () async => null,
        writeVault: (_) async {},
      );
      expect(await markerFailed.getOrCreate(), isNull);
    },
  );
}
