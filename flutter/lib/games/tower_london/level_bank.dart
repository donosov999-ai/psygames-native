import 'dart:convert';

import 'package:flutter/services.dart';

import 'model.dart';

Future<TolLevelSet> loadTowerLondonLevelBank() async {
  final bytes = await rootBundle.load('assets/levels/tower_london.json');
  final text = utf8.decode(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes));
  return TolLevelSet.fromJsonString(text);
}
