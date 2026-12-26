import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart';

/// A metal airframe or rocket wake as consecutive elliptical sections along Z.
/// A section is (depth, horizontal radius, vertical radius, vertical center).
MeshGeometry orbitLoft(
  List<(double, double, double, double)> sections, {
  int sides = 12,
}) {
  final positions = <double>[];
  final uv = <double>[];
  final indices = <int>[];
  for (final (row, (z, rx, ry, y)) in sections.indexed) {
    for (var i = 0; i < sides; i++) {
      final theta = i * math.pi * 2 / sides;
      positions.addAll([math.cos(theta) * rx, y + math.sin(theta) * ry, z]);
      uv.addAll([i / sides, row / (sections.length - 1)]);
      if (row + 1 >= sections.length) continue;
      final a = row * sides + i, b = row * sides + (i + 1) % sides;
      indices.addAll([a, b, a + sides, b, b + sides, a + sides]);
    }
  }
  for (var i = 1; i < sides - 1; i++) {
    final end = (sections.length - 1) * sides;
    indices.addAll([0, i + 1, i, end, end + i, end + i + 1]);
  }
  return MeshGeometry.fromArrays(
    positions: Float32List.fromList(positions),
    texCoords: Float32List.fromList(uv),
    indices: indices,
  );
}

/// Swept XZ polygon with a beveled top and a solid underside.
MeshGeometry orbitWing(double side) {
  const outline = [
    (.27, -.19),
    (.61, -.77),
    (1.94, .57),
    (1.85, .93),
    (1.12, 1.16),
    (.46, .84),
    (.29, .59),
  ];
  final points = side > 0 ? outline : outline.reversed.toList();
  final positions = <double>[];
  final indices = <int>[];
  final layers = [(0.0, 1.0), (.105, .93), (.15, .82)];
  for (final (layer, (y, scale)) in layers.indexed) {
    for (final (i, (x, z)) in points.indexed) {
      positions.addAll([
        side * (.78 + (x - .78) * scale),
        y - x * .08,
        z * scale,
      ]);
      if (layer + 1 >= layers.length) continue;
      final a = layer * points.length + i;
      final b = layer * points.length + (i + 1) % points.length;
      indices.addAll([
        a,
        a + points.length,
        b,
        b,
        a + points.length,
        b + points.length,
      ]);
    }
  }
  final top = (layers.length - 1) * points.length;
  for (var i = 1; i < points.length - 1; i++) {
    indices.addAll([0, i, i + 1, top, top + i + 1, top + i]);
  }
  return MeshGeometry.fromArrays(
    positions: Float32List.fromList(positions),
    indices: indices,
  );
}

/// Broken station pipe: a beveled annular sector in XY with actual thickness.
MeshGeometry orbitSector(
  double start,
  double span, {
  double radius = 7.6,
  double width = .95,
  double depth = 1.1,
}) {
  final positions = <double>[];
  final indices = <int>[];
  const steps = 10;
  final cross = [
    (radius, -.5),
    (radius + width, -.5),
    (radius + width, .5),
    (radius, .5),
  ];
  for (var i = 0; i <= steps; i++) {
    final theta = start + span * i / steps;
    for (final (r, z) in cross) {
      positions.addAll([r * math.cos(theta), r * math.sin(theta), depth * z]);
    }
    if (i == steps) continue;
    for (var edge = 0; edge < 4; edge++) {
      final a = i * 4 + edge, b = i * 4 + (edge + 1) % 4;
      indices.addAll([a, b, a + 4, b, b + 4, a + 4]);
    }
  }
  indices.addAll([0, 2, 1, 0, 3, 2, 40, 41, 42, 40, 42, 43]);
  return MeshGeometry.fromArrays(
    positions: Float32List.fromList(positions),
    indices: indices,
  );
}

/// A banded atmosphere sampled on a real sphere and lit by the scene light.
Texture2D orbitPlanetSurface() {
  const w = 512, h = 256;
  final data = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    final v = y / h;
    for (var x = 0; x < w; x++) {
      final u = x / w * math.pi * 2;
      final shear =
          .65 * math.sin(3 * u + v * 7) + .24 * math.sin(8 * u - v * 5);
      final bands =
          .48 +
          .20 * math.sin(v * 79 + shear) +
          .14 * math.sin(v * 42 + shear * .6) +
          .1 * math.cos(v * 164 + shear * 3) +
          .06 * math.sin(v * 235 + 12 * u);
      final offset = (y * w + x) * 4;
      data[offset] = (29 + 125 * bands).round().clamp(0, 255);
      data[offset + 1] = (65 + 142 * bands).round().clamp(0, 255);
      data[offset + 2] = (103 + 133 * bands).round().clamp(0, 255);
      data[offset + 3] = 255;
    }
  }
  return Texture2D.fromPixels(data, w, h);
}
