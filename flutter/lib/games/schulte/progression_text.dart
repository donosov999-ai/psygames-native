import 'dart:convert';

import 'package:flutter/services.dart';

import '../../shell/l10n.dart';

/// Game-specific strings are bundled with Schulte and survive web dictionary regeneration.
class SchulteProgressionText {
  static Map<String, dynamic> _strings = const {};

  static Future<void> load() async {
    if (_strings.isNotEmpty) return;
    final raw = await rootBundle.loadString(
      'assets/l10n/schulte_progression.json',
    );
    _strings = jsonDecode(raw) as Map<String, dynamic>;
  }

  static String get(String key) {
    final locale = _strings[L.locale] as Map<String, dynamic>?;
    final english = _strings['en'] as Map<String, dynamic>?;
    final own = (locale?[key] ?? english?[key] ?? key) as String;
    return L.module('schulte_progression', {key: own})[key]!;
  }
}
