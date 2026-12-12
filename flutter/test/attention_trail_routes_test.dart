import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/inventory.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';

void main() {
  test('every trail mode has a registered native route', () {
    for (final source in attentionSources) {
      final path = HybridApp.routeOf(source.route);
      expect(path, isNotNull, reason: source.route);
      expect(HybridApp.native.containsKey(path), isTrue, reason: source.route);
    }
  });
}
