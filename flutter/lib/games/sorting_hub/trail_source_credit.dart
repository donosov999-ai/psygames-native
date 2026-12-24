import 'dart:convert';

import 'package:crypto/crypto.dart';

String sortingBoardFingerprint(Object value) => sha256
    .convert(utf8.encode(jsonEncode(canonicalSortingBoard(value))))
    .toString();

/// Preserve the published fingerprint, including JS integer-key order.
Object? canonicalSortingBoard(Object? value) {
  if (value is List) {
    return value.map(canonicalSortingBoard).toList(growable: false);
  }
  if (value is Map<String, Object?>) {
    int? index(String key) {
      final n = int.tryParse(key);
      return n != null && n >= 0 && n < 0xffffffff && '$n' == key ? n : null;
    }

    final keys = value.keys.toList()
      ..sort((a, b) {
        final i = index(a), j = index(b);
        if (i != null && j != null) return i.compareTo(j);
        if (i != null) return -1;
        if (j != null) return 1;
        return a.compareTo(b);
      });
    return {for (final key in keys) key: canonicalSortingBoard(value[key])};
  }
  if (value is double &&
      value == value.roundToDouble() &&
      value.abs() <= 9007199254740991) {
    return value.toInt();
  }
  return value;
}

/// Sorting's source identity, for the shared trail generator and credit API.
/// A level number identifies a stock row only within a mode and version.
typedef SortingStockRef = ({
  String gameId,
  String modeId,
  int sourceLevelId,
  String sourceVersion,
});

enum SortingTrailBank {
  goods('goods-sort', 'goods_sort', 'mix/narrow', 'goods_sort_trail.json', {
    'set': 'mix',
    'layout': 'narrow',
  }),
  water('water-sort', 'water_sort', 'water', 'sort_tubes.json', {
    'skin': 'water',
  }),
  balls('ball-sort', 'ball_sort', 'balls', 'sort_tubes.json', {
    'skin': 'balls',
  }),
  cake(
    'cake-sort',
    'cake_sort',
    'cake',
    'cake_sort_trail.json',
    {'skin': 'cake'},
    personalAsset: 'cake_sort.json',
  ),
  tower('tower-london', 'tower_london', 'stock', 'tower_london.json', {
    'rounds': 'stock',
  });

  const SortingTrailBank(
    this.slug,
    this.gameId,
    this.modeId,
    this.asset,
    this.params, {
    this.personalAsset,
  });

  final String slug;
  final String gameId;
  final String modeId;
  /// Доски тропы.
  final String asset;

  /// Личная лестница, если она уже не совпадает с досками тропы. Победа переносится между
  /// ними только там, где доска одна и та же.
  final String? personalAsset;
  final Map<String, String> params;

  String get route => '/games/$slug';

  /// One stock queue for the shared generator. This source only enumerates
  /// the bank's own rows. The shell handles ordering across banks and pins.
  List<Map<String, Object?>> authoredTasks(
    Map<String, Object?> catalog, {
    required String Function(Object payload) fingerprint,
  }) {
    final rows = catalog['levels'];
    if (rows is! List || rows.isEmpty) {
      throw FormatException('Missing sorting bank rows: $asset');
    }
    final tasks = <Map<String, Object?>>[];
    for (var level = 1; level <= rows.length; level++) {
      final source = stockRef(
        actualMode: modeId,
        catalog: catalog,
        level: level,
        fingerprint: fingerprint,
      );
      if (source == null) {
        throw FormatException('Invalid stock row: $slug/$level');
      }
      tasks.add({
        'taskId': '$slug/$level',
        'route': route,
        'gameLevel': level,
        'params': params,
        'boardSha256': source.sourceVersion,
      });
    }
    return List.unmodifiable(tasks);
  }

  /// The caller supplies the actual bank and mode captured at round start,
  /// and the shared fingerprint of canonical JSON. Never use the current
  /// profile's settings to reconstruct a completed game.
  SortingStockRef? stockRef({
    required String actualMode,
    required Map<String, Object?> catalog,
    required int level,
    required String Function(Object payload) fingerprint,
  }) {
    if (actualMode != modeId || level < 1) return null;
    final rows = catalog['levels'];
    if (rows is! List || level > rows.length) return null;
    final row = rows[level - 1];
    if (row is! Map || row['level'] != level) return null;
    final rounds = catalog['rounds'];
    final payload = switch (this) {
      goods when catalog['set'] == 'mix' && row['cells'] is List => row,
      water || balls when row['field'] is Map => row,
      cake when row['plates'] is List => row,
      tower when rounds is int && rounds > 0 && row['puzzles'] is List => {
        'rounds': rounds,
        'row': row,
      },
      _ => null,
    };
    if (payload == null) return null;
    final version = fingerprint(payload);
    if (!SortingTrailSourceCredit._sha256.hasMatch(version)) {
      throw FormatException('Invalid source fingerprint: $slug/$level');
    }
    return (
      gameId: gameId,
      modeId: modeId,
      sourceLevelId: level,
      sourceVersion: version,
    );
  }
}

/// Exact mapping for an authored task. Progress reads, writes and event
/// validation belong to the shell. Legacy stars have no source version.
class SortingTrailSourceCredit {
  const SortingTrailSourceCredit._(this.trailTaskId, this.source);

  final String trailTaskId;
  final SortingStockRef source;

  static final _sha256 = RegExp(r'^[a-f0-9]{64}$');

  /// Read the existing candidate map. An unknown or custom board has no
  /// shared source and should be handled as trail-only by the caller.
  static SortingTrailSourceCredit? fromTask(Map<String, Object?> row) {
    final bank = SortingTrailBank.values
        .where((bank) => bank.route == row['route'])
        .firstOrNull;
    final id = row['taskId'];
    final level = row['gameLevel'];
    final version = row['boardSha256'];
    final params = row['params'];
    if (bank == null ||
        id is! String ||
        level is! int ||
        level < 1 ||
        id != '${bank.slug}/$level' ||
        version is! String ||
        !_sha256.hasMatch(version) ||
        params is! Map ||
        params.length != bank.params.length ||
        bank.params.entries.any((entry) => params[entry.key] != entry.value)) {
      return null;
    }
    return SortingTrailSourceCredit._(id, (
      gameId: bank.gameId,
      modeId: bank.modeId,
      sourceLevelId: level,
      sourceVersion: version,
    ));
  }

  bool matchesVerifiedSource(SortingStockRef? verifiedWin) =>
      verifiedWin == source;
}
