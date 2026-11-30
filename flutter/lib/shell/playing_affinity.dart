import 'dart:convert';
import 'dart:math' as math;

import 'catalog.dart';
import 'sessions.dart';
import 'shared_state.dart';

const _retention = Duration(days: 42);
const _launchGap = Duration(seconds: 90);
const _maxLaunches = 256;
const _prefix = 'psygames_play_affinity_v1_';

Map<String, Object?> _map(Object? raw) =>
    raw is Map ? Map<String, Object?>.from(raw) : const {};

/// Route decorations (difficulty, home entry, auto-start) do not create a new
/// favourite. Named modes retain their own key.
String affinityRoute(Uri uri) {
  final path = uri.path.replaceFirst(RegExp(r'\.html$'), '');
  final mode = uri.queryParameters['mode'];
  return mode == null || mode.isEmpty
      ? path
      : Uri(path: path, queryParameters: {'mode': mode}).toString();
}

List<(String, int)> _launches(String? raw, int now) {
  try {
    return [
      for (final x in jsonDecode(raw ?? '[]') as List)
        if (x is List &&
            x.length == 2 &&
            x[0] is String &&
            x[1] is int &&
            (x[1] as int) <= now &&
            now - (x[1] as int) <= _retention.inMilliseconds)
          (x[0] as String, x[1] as int),
    ];
  } catch (_) {
    return const [];
  }
}

Future<void> rememberGameLaunch(
  SharedState state,
  Uri route, {
  DateTime? now,
}) async {
  if (!route.path.startsWith('/games/') ||
      route.queryParameters['wu'] == '1' ||
      route.queryParameters['auto'] == '1') {
    return;
  }
  final key = '$_prefix${state.activeProfile}';
  final stamp = (now ?? DateTime.now()).millisecondsSinceEpoch;
  final name = affinityRoute(route);
  final previous = _launches(state.get(key), stamp);
  if (previous.any(
    (e) => e.$1 == name && stamp - e.$2 < _launchGap.inMilliseconds,
  )) {
    return;
  }
  final next = [
    ...previous,
    (name, stamp),
  ].reversed.take(_maxLaunches).toList().reversed;
  await state.set(
    key,
    jsonEncode([
      for (final e in next) [e.$1, e.$2],
    ]),
  );
}

bool playedPractice(Session s, String profile) {
  if (s['profile_id'] != profile ||
      s['game_type'] is! String ||
      (s['game_type'] as String).isEmpty ||
      !(s['time_seconds'] is num && (s['time_seconds'] as num) > 0)) {
    return false;
  }
  final d = _map(s['details']);
  return d['lesson'] != true &&
      d['solver_used'] != true &&
      d['skipped'] != true &&
      d['user_skip'] != true &&
      d['abandoned'] != true;
}

class PlayingAffinity {
  PlayingAffinity.from(SharedState state, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final cutoff = current.subtract(_retention);
    final profile = state.activeProfile;
    for (final (route, _) in _launches(
      state.get('$_prefix$profile'),
      current.millisecondsSinceEpoch,
    )) {
      _routes.update(route, (n) => n + 1, ifAbsent: () => 1);
      final path = Uri.tryParse(route)?.path;
      if (path != null) _paths.update(path, (n) => n + 1, ifAbsent: () => 1);
    }
    final days = <(String, int), int>{};
    for (final s in readSessions(state, const {})) {
      if (!playedPractice(s, profile) ||
          s['warmup_id'] != null ||
          s['session_tag'] == 'warmup') {
        continue;
      }
      final date = DateTime.tryParse('${s['timestamp']}')?.toLocal();
      if (date == null || date.isBefore(cutoff) || date.isAfter(current)) {
        continue;
      }
      final id = s['game_type'] as String;
      final day = (id, date.year * 10000 + date.month * 100 + date.day);
      // One burst of automatic levels should not displace several visits.
      if ((days[day] ?? 0) >= 3) continue;
      days.update(day, (n) => n + 1, ifAbsent: () => 1);
      _games.update(id, (n) => n + 1, ifAbsent: () => 1);
    }
  }

  final _routes = <String, int>{};
  final _paths = <String, int>{};
  final _games = <String, int>{};

  int score(String route, [String? gameId]) {
    final uri = Uri.tryParse(route);
    if (uri == null) return 0;
    final exact = uri.queryParameters.containsKey('mode')
        ? _routes[affinityRoute(uri)] ?? 0
        : _paths[uri.path] ?? 0;
    // Saved sessions fill in earlier visits without double counting new rounds.
    final id = gameId ?? uri.path.split('/').last.replaceAll('-', '_');
    return math.max(exact, _games[id] ?? 0);
  }

  Map<String, int> hubs(Catalog catalog) {
    final out = <String, int>{};
    final entries = {for (final e in catalog.entries) e.route: e};
    for (final hub in catalog.hubMembership.entries) {
      out[hub.key] = hub.value.fold(
        0,
        (int top, route) => math.max(top, score(route, entries[route]?.id)),
      );
    }
    for (final game in catalog.entries) {
      final hub = game.hubRoute;
      if (game.hub || hub == null) continue;
      final hit = score(game.route, game.id);
      out.update(hub, (n) => math.max(n, hit), ifAbsent: () => hit);
    }
    return out;
  }

  /// A single accidental tap does not reorder anything. Ties are always the
  /// current profile’s approved order, not the order of the storage map.
  static List<T> promote<T>(List<T> defaults, int Function(T) score) {
    final copy = [
      for (final (i, item) in defaults.indexed)
        (i: i, item: item, points: score(item)),
    ];
    copy.sort((a, b) {
      final byScore = (b.points >= 2 ? b.points : 0).compareTo(
        a.points >= 2 ? a.points : 0,
      );
      return byScore == 0 ? a.i.compareTo(b.i) : byScore;
    });
    return [for (final e in copy) e.item];
  }
}
