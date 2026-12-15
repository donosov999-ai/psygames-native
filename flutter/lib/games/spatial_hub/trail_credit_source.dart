// Spatial source matching for the shared trail contract. No progress writes.
typedef SpatialSourceKey = ({
  String gameId,
  String modeId,
  String sourceLevelId,
  String version,
  String? params,
  Object? seed,
});

typedef SpatialCreditRow = ({
  String trailTaskId,
  String route,
  SpatialSourceKey source,
  int? personalLevel,
  String? trailOnlyReason,
});

const spatialBankFiles = {
  '/games/dots-connect': 'dots_connect',
  '/games/one-line': 'one_line',
  '/games/traffic-jam': 'traffic_jam',
};

List<SpatialCreditRow> spatialCreditSources({
  required List<Map<String, dynamic>> trail,
  required Map<String, dynamic> tathamModes,
  required Map<String, List<Map<String, dynamic>>> banks,
  required String navigatorVersion,
  required List<String> navigatorModes,
  required int navigatorLevels,
  required String tathamVersion,
}) {
  final ids = <String>{};
  final shared = <SpatialSourceKey>{};
  return [
    for (final row in trail)
      _register(
        _source(
          row,
          tathamModes,
          banks,
          navigatorVersion,
          navigatorModes,
          navigatorLevels,
          tathamVersion,
        ),
        ids,
        shared,
      ),
  ];
}

SpatialCreditRow _register(
  SpatialCreditRow row,
  Set<String> ids,
  Set<SpatialSourceKey> shared,
) {
  if (!ids.add(row.trailTaskId) ||
      (row.trailOnlyReason == null && !shared.add(row.source))) {
    throw FormatException('Duplicate spatial identity: ${row.trailTaskId}');
  }
  return row;
}

SpatialCreditRow _source(
  Map<String, dynamic> row,
  Map<String, dynamic> tatham,
  Map<String, List<Map<String, dynamic>>> banks,
  String navigatorVersion,
  List<String> navigatorModes,
  int navigatorLevels,
  String tathamVersion,
) {
  final id = row['id'] as String;
  final route = Uri.parse(row['route'] as String);
  final game = route.pathSegments.last.replaceAll('-', '_');
  final mode =
      route.queryParameters['mode'] ?? row['kind'] as String? ?? 'standard';
  final seed = row['seed'];
  final params = row['params'] as String?;
  SpatialCreditRow entry({
    String? gameId,
    String? sourceId,
    required String version,
    int? level,
    String? reason,
  }) => (
    trailTaskId: id,
    route: route.toString(),
    source: (
      gameId: gameId ?? game,
      modeId: mode,
      sourceLevelId: sourceId ?? id,
      version: version,
      params: params,
      seed: seed,
    ),
    personalLevel: level,
    trailOnlyReason: reason,
  );

  if (spatialBankFiles[route.path] case final bank?) {
    final prefix = '${route.pathSegments.last}/';
    if (!id.startsWith(prefix)) {
      throw FormatException('Invalid bank identity: $id');
    }
    final boardId = id.substring(prefix.length);
    final matches = banks[bank]!.indexed
        .where((e) => e.$2['id'] == boardId)
        .toList();
    final version = row['fingerprint'];
    if (matches.length != 1 || version is! String || version.isEmpty) {
      throw FormatException('Unresolved spatial bank board: $id');
    }
    return entry(
      sourceId: boardId,
      version: version,
      level: matches.single.$1 + 1,
    );
  }

  if (route.path == '/games/puzzles') {
    final steps = (tatham[mode] as Map?)?['steps'] as List?;
    if (steps == null ||
        params == null ||
        seed is! int ||
        seed <= 0 ||
        id !=
            'tatham/${Uri.encodeComponent(mode)}/${Uri.encodeComponent(params)}#$seed') {
      throw FormatException('Invalid spatial Tatham identity: $id');
    }
    final matches = steps.indexed
        .where((e) => e.$2['params'] == params && e.$2['seed'] == seed)
        .toList();
    if (matches.length > 1) {
      throw FormatException('Ambiguous Tatham source: $id');
    }
    final personal = row['intro'] != true && matches.length == 1;
    return entry(
      gameId: 'puzzles_${mode.toLowerCase().replaceAll(RegExp(r'\s+'), '_')}',
      sourceId: '$params#$seed',
      version: tathamVersion,
      level: personal ? matches.single.$1 + 1 : null,
      reason: personal ? null : 'noExactPersonalSeed',
    );
  }

  if (route.path == '/games/navigator') {
    final level = row['level'] as int;
    if (level < 1 ||
        level > navigatorLevels ||
        seed != 'navigator-$level' ||
        mode != navigatorModes[(level - 1) % navigatorModes.length] ||
        id != 'navigator/$mode/$level') {
      throw FormatException('Unexpected Navigator deal: $id');
    }
    return entry(
      sourceId: '$mode/$seed',
      version: navigatorVersion,
      level: level,
    );
  }

  if (route.path == '/games/mental-rotation') {
    return entry(version: 'fixed-rotation-v1', reason: 'personalMixedOrRandom');
  }
  if (route.path == '/games/spatial-lab' ||
      route.path == '/games/trail-making') {
    return entry(
      gameId: game == 'spatial_lab' ? '${game}_$mode' : game,
      version: 'spatial-trail-fixed-v1',
      reason: 'personalRandom',
    );
  }
  throw FormatException('Unknown spatial route: ${route.path}');
}

/// The shared shell supplies a proven, unassisted win in either direction.
/// This matcher requires the full game-owned identity and actual earned stars.
SpatialCreditRow? matchSpatialCredit(
  Iterable<SpatialCreditRow> rows, {
  required SpatialSourceKey source,
  required bool earnedWin,
  required int stars,
  String? trailTaskId,
}) {
  if (!earnedWin || stars < 1 || stars > 3) return null;
  return rows
      .where(
        (row) =>
            row.trailOnlyReason == null &&
            row.source == source &&
            (trailTaskId == null || row.trailTaskId == trailTaskId),
      )
      .singleOrNull;
}
