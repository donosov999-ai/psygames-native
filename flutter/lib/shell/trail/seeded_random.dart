import 'dart:math' show Random;

import '../js_compat.dart';

/// Adapter for game engines whose deals take a dart:math Random. Authored
/// tasks use the application's explicit seeded stream, independent of the
/// Dart runtime's own Random sequence.
class TrailSeededRandom implements Random {
  TrailSeededRandom(String seed) : _rng = createRng(seed);
  final Rng _rng;

  @override
  double nextDouble() => _rng();

  @override
  int nextInt(int max) {
    if (max < 1 || max > 0x100000000) {
      throw RangeError.range(max, 1, 0x100000000, 'max');
    }
    return (_rng() * max).floor();
  }

  @override
  bool nextBool() => _rng() < .5;
}
