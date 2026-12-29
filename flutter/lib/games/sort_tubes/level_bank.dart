import 'dart:convert';

import 'package:flutter/services.dart';

import 'board.dart';
import 'model.dart';

/// The shared starting ladder and any game-specific expert levels.
Future<({TubeLevelSet bank, List<PieceColor> palette})> loadTubeLevelBank({
  TubeSkin? skin,
}) async {
  Future<Map<String, dynamic>> read(String name) async {
    final bytes = await rootBundle.load('assets/levels/$name.json');
    final data = bytes.buffer.asUint8List(
      bytes.offsetInBytes,
      bytes.lengthInBytes,
    );
    return jsonDecode(utf8.decode(data)) as Map<String, dynamic>;
  }

  final files = await Future.wait([
    read('sort_tubes'),
    if (skin == TubeSkin.water) read('water_sort_expert'),
    if (skin == TubeSkin.nuts) read('nut_sort_expert'),
  ]);
  return (
    bank: TubeLevelSet([
      for (final file in files) ...TubeLevelSet.fromJson(file).levels,
    ]),
    palette: [
      for (final item in [
        ...files.first['palette'] as List,
        if (files.length > 1) ...?files.last['extraPalette'] as List?,
      ])
        PieceColor.fromJson(item as Map<String, dynamic>),
    ],
  );
}
