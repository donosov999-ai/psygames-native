import 'dart:convert';

import 'package:flutter/services.dart';

import 'model.dart';

/// One authored bank for the passive home and the actual game. Do not retain
/// the asset future across different widget-test callers.
Future<DotsLevelSet> loadDotsLevelBank() async {
  final data = await rootBundle.load('assets/levels/dots_connect.json');
  final text = utf8.decode(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
  return DotsLevelSet.fromJsonString(text);
}
