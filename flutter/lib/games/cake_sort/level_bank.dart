import 'dart:convert';

import 'package:flutter/services.dart';

import 'model.dart';

/// Доски тропы — отдельным файлом (24.12.2026): опубликованный шаг закреплён отпечатком
/// доски, а личная лестница с 18-го уровня переснята. Файлы `_trail` — снимок до пересъёмки.
Future<CakeLevelSet> loadCakeLevelBank({bool trail = false}) async {
  final data = await rootBundle.load('assets/levels/cake_sort${trail ? '_trail' : ''}.json');
  final text = utf8.decode(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
  return CakeLevelSet.fromJsonString(text);
}
