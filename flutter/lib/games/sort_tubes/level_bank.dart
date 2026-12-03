import 'dart:convert';

import 'package:flutter/services.dart';

import 'board.dart';
import 'model.dart';

/// The levels and palette used by all three tube games and their homes.
Future<({TubeLevelSet bank, List<PieceColor> palette})> loadTubeLevelBank() async {
  final bytes = await rootBundle.load('assets/levels/sort_tubes.json');
  final text = utf8.decode(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes));
  final data = jsonDecode(text) as Map<String, dynamic>;
  return (
    bank: TubeLevelSet.fromJson(data),
    palette: [
      for (final item in data['palette'] as List)
        PieceColor.fromJson(item as Map<String, dynamic>),
    ],
  );
}
