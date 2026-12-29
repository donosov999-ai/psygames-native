import 'dart:convert';

import 'package:flutter/services.dart';

import 'model.dart';

const dotsModeKeys = <String>[
  'classicLabel',
  'dotsBlockFill',
  'dotsMultiFill',
  'dotsBlockFillRules',
  'dotsMultiFillRules',
];

enum DotsMode {
  classic(
    '/games/dots-connect',
    'dots_connect',
    'dotsConnect',
    'dotsConnectIntroDesc',
  ),
  blockFill(
    '/games/dots-connect?mode=block-fill',
    'dots_block_fill',
    'dotsBlockFill',
    'dotsBlockFillRules',
  ),
  multiFill(
    '/games/dots-connect?mode=multi-fill',
    'dots_multi_fill',
    'dotsMultiFill',
    'dotsMultiFillRules',
  );

  const DotsMode(this.route, this.levelKey, this.titleKey, this.rulesKey);
  final String route;
  final String levelKey;
  final String titleKey;
  final String rulesKey;

  static const progression = [blockFill, multiFill, classic];

  String get difficultyKey => switch (this) {
    blockFill => 'easy',
    multiFill => 'medium',
    classic => 'hard',
  };

  bool get fillsFromStarts => this != classic;
}

/// One authored bank for the passive home and the actual game. Do not retain
/// the asset future across different widget-test callers.
Future<DotsLevelSet> loadDotsLevelBank([
  DotsMode mode = DotsMode.classic,
]) async {
  final asset = mode.fillsFromStarts ? 'path_fill' : 'dots_connect';
  final data = await rootBundle.load('assets/levels/$asset.json');
  final text = utf8.decode(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
  if (!mode.fillsFromStarts) return DotsLevelSet.fromJsonString(text);
  final bank = jsonDecode(text) as Map<String, dynamic>;
  final entry =
      bank[Uri.parse(mode.route).queryParameters['mode']]
          as Map<String, dynamic>;
  return DotsLevelSet.fromJson(entry);
}
