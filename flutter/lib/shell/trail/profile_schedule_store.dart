import 'dart:convert';

import '../shared_state.dart';

/// A profile's choices and the part of the journey that must not move.
/// Start from null choices (hub defaults) or the installed route's prefix.
class TrailProfileScheduleState {
  TrailProfileScheduleState({
    Iterable<String>? selectedGames,
    Iterable<String> offModes = const [],
    this.levelsPerGame,
    Iterable<String> protectedPrefix = const [],
  }) : selectedGames = selectedGames == null
           ? null
           : Set.unmodifiable(selectedGames),
       offModes = Set.unmodifiable(offModes),
       protectedPrefix = List.unmodifiable(protectedPrefix) {
    if ((this.selectedGames?.isEmpty ?? false) ||
        (this.selectedGames?.any((id) => id.isEmpty) ?? false)) {
      throw ArgumentError.value(selectedGames, 'selectedGames');
    }
    if (levelsPerGame != null && levelsPerGame! < 1) {
      throw ArgumentError.value(levelsPerGame, 'levelsPerGame');
    }
    if (this.protectedPrefix.any((id) => id.isEmpty) ||
        this.protectedPrefix.toSet().length != this.protectedPrefix.length) {
      throw ArgumentError.value(protectedPrefix, 'protectedPrefix');
    }
  }

  final Set<String>? selectedGames;

  /// Режимы (адреса), которые игрок выключил по одному внутри включённой игры.
  final Set<String> offModes;
  final int? levelsPerGame;
  final List<String> protectedPrefix;

  /// The new settings keep the old route through the protected prefix.
  TrailProfileScheduleState withChoices({
    required Iterable<String>? selectedGames,
    required int? levelsPerGame,
    Iterable<String> offModes = const [],
    Iterable<String>? protectedPrefix,
  }) => TrailProfileScheduleState(
    selectedGames: selectedGames,
    offModes: offModes,
    levelsPerGame: levelsPerGame,
    protectedPrefix: protectedPrefix ?? this.protectedPrefix,
  );

  /// Pin positions by ID before launching an attempt. Replays don't shrink
  /// the prefix. Never accept a stale list that would move a reached task.
  TrailProfileScheduleState protectThrough(List<String> route, int index) {
    RangeError.checkValidIndex(index, route);
    if (!_keepsPrefix(route)) {
      throw StateError('Route moved a reached trail task');
    }
    if (index < protectedPrefix.length) return this;
    return TrailProfileScheduleState(
      selectedGames: selectedGames,
      offModes: offModes,
      levelsPerGame: levelsPerGame,
      protectedPrefix: route.take(index + 1),
    );
  }

  bool _keepsPrefix(List<String> ids) {
    if (ids.length < protectedPrefix.length) return false;
    for (var index = 0; index < protectedPrefix.length; index++) {
      if (ids[index] != protectedPrefix[index]) return false;
    }
    return true;
  }

  String _encode() => jsonEncode({
    'games': selectedGames?.toList(),
    if (offModes.isNotEmpty) 'off': offModes.toList(),
    'levelsPerGame': levelsPerGame,
    'reached': protectedPrefix,
  });

  static TrailProfileScheduleState _decode(String raw) {
    final data = jsonDecode(raw);
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid trail schedule');
    }
    final games = data['games'];
    final off = data['off'] ?? const <String>[];
    final levels = data['levelsPerGame'];
    final reached = data['reached'];
    if ((games != null && (games is! List || games.any((v) => v is! String))) ||
        off is! List ||
        off.any((v) => v is! String) ||
        (levels != null && levels is! int) ||
        reached is! List ||
        reached.any((v) => v is! String)) {
      throw const FormatException('Invalid trail schedule fields');
    }
    try {
      return TrailProfileScheduleState(
        selectedGames: (games as List?)?.cast<String>(),
        offModes: off.cast<String>(),
        levelsPerGame: levels as int?,
        protectedPrefix: reached.cast<String>(),
      );
    } on ArgumentError {
      throw const FormatException('Invalid trail schedule values');
    }
  }
}

/// The settings and pinned route are replaced in one SharedState record.
/// Stars, unfinished attempts and personal-game saves use their own stores.
class TrailProfileScheduleStore {
  const TrailProfileScheduleStore(this.state, {required this.hub});

  final SharedState state;
  final String hub;

  static const _prefix = 'psygames_trail_schedule_v1_';

  String _key(String profile) =>
      '$_prefix${base64Url.encode(utf8.encode(jsonEncode([hub, profile])))}';

  /// Самый длинный пройденный порядок этой тропы среди профилей.
  List<String> longestReached() {
    var longest = const <String>[];
    for (final key in state.keys.where((key) => key.startsWith(_prefix))) {
      try {
        final scope = jsonDecode(utf8.decode(base64Url.decode(key.substring(_prefix.length))));
        if (scope is! List || scope.first != hub) continue;
        final reached = TrailProfileScheduleState._decode(state.get(key)!).protectedPrefix;
        if (reached.length > longest.length) longest = reached;
      } on FormatException {
        // Чужая или битая запись порядка не даёт.
      }
    }
    return longest;
  }

  TrailProfileScheduleState? read(String profile) {
    final raw = state.get(_key(profile));
    return raw == null ? null : TrailProfileScheduleState._decode(raw);
  }

  /// The originating settings surface may not mutate a different profile
  /// after a profile switch. Reject stale writes that would shrink a journey.
  Future<bool> save(String profile, TrailProfileScheduleState value) async {
    if (state.activeProfile != profile) return false;
    final previous = read(profile);
    if (previous != null && !previous._keepsPrefix(value.protectedPrefix)) {
      throw StateError('Cannot replace or shorten the reached trail route');
    }
    await state.set(_key(profile), value._encode());
    return true;
  }

  /// Reconcile only the snapshot the settings screen actually read. The
  /// controller decides which reached-but-unplayed slots can be unpinned.
  Future<bool> reconcile(
    String profile,
    TrailProfileScheduleState previous,
    TrailProfileScheduleState value,
  ) async {
    if (state.activeProfile != profile) return false;
    final stored = read(profile);
    if (stored != null && stored._encode() != previous._encode()) {
      throw StateError('The trail changed before its settings were saved');
    }
    await state.set(_key(profile), value._encode());
    return true;
  }
}
