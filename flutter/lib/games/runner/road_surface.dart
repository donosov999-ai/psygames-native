import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart';

/// Tangent-space relief for the actual 3D materials, not an overlay on the UI.
/// One small tile per surface; the GPU repeats it and calculates lighting.
Texture2D makeRunnerNormal({required bool water}) {
  const size = 128;
  final pixels = Uint8List(size * size * 4);
  double height(double u, double v) {
    if (water) {
      return .015 * math.sin((3 * u + 8 * v) * math.pi * 2) +
          .022 * math.sin((6 * u - 3 * v) * math.pi * 2) +
          .011 * math.sin((2 * u + 12 * v) * math.pi * 2);
    }
    final row = (v * 4).floor();
    final column = (u * 3 + (row.isEven ? 0 : .5)) % 1;
    final side = (v * 4) % 1;
    final edge = math.min(
      math.min(column, 1 - column),
      math.min(side, 1 - side),
    );
    final bevel = (edge * 12).clamp(0.0, 1.0);
    return bevel * .026 +
        .002 * math.sin((u * 19 + v * 17) * math.pi * 2) +
        .002 * math.cos((u * 31 - v * 22) * math.pi * 2);
  }

  const step = 1 / size;
  int channel(double n) => (127.5 * (n + 1)).round().clamp(0, 255);
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      final u = x * step, v = y * step;
      final dx = (height(u - step, v) - height(u + step, v)) / (step * 2);
      final dy = (height(u, v - step) - height(u, v + step)) / (step * 2);
      final divisor = math.sqrt(dx * dx + dy * dy + 1);
      final i = (y * size + x) * 4;
      pixels[i] = channel(dx / divisor);
      pixels[i + 1] = channel(dy / divisor);
      pixels[i + 2] = channel(1 / divisor);
      pixels[i + 3] = 255;
    }
  }
  return Texture2D.fromPixels(
    pixels,
    size,
    size,
    content: TextureContent.normal,
  );
}
