import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'frame.dart';

/// Bundled first frames from a separate example deal, indexed by the same
/// parameter strings as the live ladder. Loading a preview never opens or
/// modifies the Tatham bridge's process-wide game.
class PuzzleSetupExamples {
  PuzzleSetupExamples._(this._data, this.palette);

  final Map<String, dynamic> _data;
  final List<List<int>> palette;

  static const directory = 'assets/puzzles/previews';

  static String asset(String mode) =>
      '$directory/${mode.toLowerCase().replaceAll(' ', '_')}.json.gz';

  static Future<PuzzleSetupExamples> load(
    String mode,
    AssetBundle bundle,
  ) async {
    final bytes = await bundle.load(asset(mode));
    return decode(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    );
  }

  static PuzzleSetupExamples decode(List<int> compressed) {
    final json = jsonDecode(
      utf8.decode(gzip.decode(compressed)),
    ) as Map<String, dynamic>;
    if (json['version'] != 1) {
      throw const FormatException('Unknown puzzle preview format');
    }
    final palette = (json['palette'] as List)
        .map((e) => (e as List).cast<int>())
        .toList(growable: false);
    return PuzzleSetupExamples._(
      json['boards'] as Map<String, dynamic>,
      palette,
    );
  }

  ({PuzzleFrame frame, ({int w, int h}) size})? forParams(String params) {
    final entry = _data[params] as List?;
    if (entry == null) return null;
    return (
      frame: PuzzleFrame.parse((entry[2] as String).split('\n')),
      size: (w: entry[0] as int, h: entry[1] as int),
    );
  }
}
