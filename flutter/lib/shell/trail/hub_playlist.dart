import 'dart:convert';

import 'package:flutter/services.dart';

import '../level_transition.dart';
import 'hub_roster.dart';

/// Шаг, который тропа строит сама: в хабе он есть, а подобранного задания для него нет.
typedef PlaylistStep = ({
  String id,
  String game,
  String route,
  int level,
  String label,
});

/// Что в тропе уже есть: адрес игры в хабе, адрес самого задания (у режимов он свой) и
/// уровень игры. `level: null` — задание не является уровнем лестницы.
typedef TrailCover = ({String game, String route, int? level});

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

  static Future<HubPlaylist> load() async {
    // Байтами, как HubCardRoster.loadCatalog: loadString хранит Future прошлой пробы,
    // и в следующей он уже не завершается.
    final data = await rootBundle.load(asset);
    return decode(
      utf8.decode(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      ),
    );
  }

  static HubPlaylist decode(String raw) {
    final data = jsonDecode(raw);
    if (data is! Map || data['version'] != 1 || data['games'] is! Map) {
      throw const FormatException('Unknown hub playlist');
    }
    return HubPlaylist((data['games'] as Map).cast<String, int?>());
  }

  /// Всё, чего в тропе ещё нет: игры и режимы хаба без заданий целиком, а у игр с
  /// подобранными заданиями — недостающие уровни. Одно правило на все тропы.
  ///
  /// Недостающий уровень — тот, которого нет ни в одном режиме игры: он приходит в каждый
  /// режим, который тропа уже играет. У лестницы без потолка (`null`) сравнивать не с чем,
  /// её отбор остаётся за разделом.
  ///
  /// Шаги дописываются в конец каталога: пройденное не сдвигается, место в непройденной
  /// части даёт генератор тропы.
  static Future<List<PlaylistStep>> stepsFor(
    HubTrailRoster roster,
    Iterable<TrailCover> covered,
  ) async => (await load()).missingFrom(roster, covered);

  List<PlaylistStep> missingFrom(
    HubTrailRoster roster,
    Iterable<TrailCover> covered,
  ) {
    final have = <String, Set<int?>>{};
    final variants = <String, Set<String>>{};
    for (final (:game, :route, :level) in covered) {
      (have[game] ??= {}).add(level);
      (variants[game] ??= {}).add(route);
    }
    return [
      for (final game in roster.routes)
        if (!have.containsKey(game))
          for (final level in levelsOf(game)) ?_step(roster, game, game, level)
        else if (_last[game] != null && !have[game]!.contains(null))
          for (final level in levelsOf(game))
            if (!have[game]!.contains(level))
              for (final route in variants[game]!)
                ?_step(roster, game, route, level),
    ];
  }

  static PlaylistStep? _step(
    HubTrailRoster roster,
    String game,
    String route,
    int level,
  ) => LevelTransition.resolve(route) == null
      ? null
      : (
          id: 'playlist/v1$route/$level',
          game: game,
          route: route,
          level: level,
          label: roster.labelOf(game)!,
        );

  /// Игра, которой в файле ещё нет, не пропадает: она идёт как лестница без потолка.
  List<int> levelsOf(String route) => [
    for (var level = 1; level <= (_last[route] ?? openLevels); level++) level,
  ];
}
