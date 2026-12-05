import 'dart:convert';

import 'package:flutter/services.dart';

import 'model.dart';

Future<CakeLevelSet> loadCakeLevelBank() async {
  final data = await rootBundle.load('assets/levels/cake_sort.json');
  final text = utf8.decode(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
  return CakeLevelSet.fromJsonString(text);
}
