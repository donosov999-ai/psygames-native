import 'dart:convert';

import 'package:flutter/services.dart';

/// Всё, что есть в хабах: игра или режим → её последний уровень.
///
/// Файл снимает `test/hub_playlist_test.dart` с настоящих экранов (`WRITE=1`), руками он
/// не правится. Здесь нет ни «включено», ни порядка: что играть, решают настройки тропы,
/// а в каком порядке — генератор тропы.
class HubPlaylist {
  const HubPlaylist(this._last);

  static const asset = 'assets/hub_playlists.json';

  /// У лестницы без потолка уровней бесконечно, а тропе нужен конечный набор.
  static const openLevels = 20;

  final Map<String, int?> _last;

  Set<String> get routes => _last.keys.toSet();

  static Future<HubPlaylist> load() async =>
      decode(await rootBundle.loadString(asset));

  static HubPlaylist decode(String raw) {
    final data = jsonDecode(raw);
    if (data is! Map || data['version'] != 1 || data['games'] is! Map) {
      throw const FormatException('Unknown hub playlist');
    }
    return HubPlaylist((data['games'] as Map).cast<String, int?>());
  }

  /// Игра, которой в файле ещё нет, не пропадает: она идёт как лестница без потолка.
  List<int> levelsOf(String route) => [
    for (var level = 1; level <= (_last[route] ?? openLevels); level++) level,
  ];
}
