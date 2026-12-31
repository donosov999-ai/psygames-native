import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/l10n.dart';

/// 🔴 АНГЛИЙСКИХ ФРАЗ НЕТ НИ В ОДНОМ ЯЗЫКЕ.
///
/// Замер 31.12.2026: в десяти готовых языках 222 строки стояли по-английски,
/// в «Пересказе» по-английски были и три русские. Сборщик подставляет английский
/// молча, поэтому новая строка без перевода проходила все проверки.
///
/// Смотрим фразы от трёх английских слов: короче — это общие слова («Start»,
/// «Robot»), которые в немецком или французском пишутся так же.
void main() {
  // Имена головоломок: их не переводят, на многих языках они пишутся одинаково.
  const names = {
    'wwDoubleStatuePark',
    'wwQuadStatuePark',
    'wwNeptune',
    'worldKnotTwoRassi',
    'worldMixDoubleYin',
    'worldRegionDoubleChocoDeshon',
    'worldSudokuTicTacToe',
  };
  Map<String, dynamic> read(String lang) =>
      jsonDecode(File('assets/l10n/$lang.json').readAsStringSync()) as Map<String, dynamic>;
  final en = read('en');
  final word = RegExp(r"[A-Za-z][A-Za-z’']+");
  final phrases = [
    for (final e in en.entries)
      if (!names.contains(e.key) &&
          word.allMatches((e.value as String).replaceAll(RegExp(r'\{[^}]*\}'), '')).length >= 3)
        e.key,
  ];

  test('фраз для проверки достаточно', () => expect(phrases.length, greaterThan(3000)));

  for (final lang in [...L.locales, ...L.beta.keys]) {
    if (lang == 'en') continue;
    test('$lang: английских фраз нет', () {
      final own = read(lang);
      expect([for (final key in phrases) if (own[key] == en[key]) '$key: ${en[key]}'], isEmpty);
    });
  }
}
