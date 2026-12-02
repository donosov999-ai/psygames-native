import 'package:flutter/material.dart';

import '../games/counting_hub/groups.dart' show numberRunFreeRoute;
import '../games/sum_mixed/route.dart';
import 'catalog.dart';
import 'hub_screen.dart' show hubIcon;
import 'l10n.dart';
import 'sessions.dart';
import 'shared_state.dart';

/// One history for both tabs. Menu visits, recommendations and launches are
/// deliberately not inputs; some real boards record a zero duration.
class RecentPlays {
  RecentPlays._(this.latest, this.favourite);

  factory RecentPlays.read(
    SharedState state,
    Catalog catalog, {
    int limit = 4,
  }) {
    String id(String value) => value.toLowerCase().replaceAll('-', '_');
    final games = <String, CatalogEntry>{};
    final modes = <(String, String), CatalogEntry>{};
    // Prefer the actual game over a card from another hub with the same path.
    for (final entry in catalog.entries.where((e) => !e.hub)) {
      final uri = Uri.tryParse(entry.route);
      if (uri == null || !uri.path.startsWith('/games/')) continue;
      final slug = id(uri.pathSegments.last);
      final type = id(entry.sessionType ?? entry.id ?? slug);
      final mode = uri.queryParameters['mode']?.toLowerCase();
      if (mode != null) {
        modes.putIfAbsent((slug, mode), () => entry);
        modes.putIfAbsent((type, mode), () => entry);
      } else {
        games.putIfAbsent(type, () => entry);
        games.putIfAbsent(slug, () => entry);
        if (entry.id case final key?) games.putIfAbsent(id(key), () => entry);
      }
    }
    // Modes that have a direct launch but aren't standalone catalogue cards.
    for (final (type, mode, route, key) in const [
      ('anagrams', 'all', '/games/anagrams?mode=all', 'anagramAllWords'),
      ('anagrams', 'cross', '/games/anagrams?mode=cross', 'anagramCrossword'),
      ('anagrams', 'square', '/games/anagrams?mode=square', 'anagramSquare'),
      (
        'spatial_lab',
        'sixteen',
        '/games/spatial-lab?mode=sixteen',
        'spatialSixteen',
      ),
      (
        'spatial_lab',
        'netslide',
        '/games/spatial-lab?mode=netslide',
        'spatialNetslide',
      ),
      ('number_run', 'journey', numberRunFreeRoute, 'numberRun'),
      ('sum_mixed', '', sumMixedRoute, 'suiteModeMixed'),
    ]) {
      final parent =
          games[type] ?? (type == 'sum_mixed' ? games['counter'] : null);
      if (parent == null) continue;
      final child = CatalogEntry(
        route: route,
        nameKey: key,
        descKey: parent.descKey,
        icon: parent.icon,
      );
      if (mode.isEmpty) {
        games.putIfAbsent(type, () => child);
      } else {
        modes.putIfAbsent((type, mode), () => child);
        if (type == 'anagrams') games.putIfAbsent('${type}_$mode', () => child);
      }
    }

    final profile = state.activeProfile;
    final rows = <({CatalogEntry entry, double at, int order, bool warmup})>[];
    for (final session in readSessions(state, const {
      'word_mnemonics': 'mnemonics',
      'number_mnemonics': 'mnemonics',
    })) {
      if (session['profile_id'] != profile) continue;
      final type = session['game_type'];
      final at = jsDateParse(session['timestamp']);
      if (type is! String || !at.isFinite) continue;
      final details = session['details'];
      if (details is Map &&
          [
            'lesson',
            'solver_used',
            'answers_revealed',
            'skipped',
            'user_skip',
            'abandoned',
          ].any((key) => details[key] == true)) {
        continue;
      }
      final game = id(type);
      final mode = _savedMode(game, session['mode']);
      final exact = mode != null ? modes[(game, mode)] : null;
      // All Tatham reports share one bucket. An unrecognised mode is not Unruly.
      final entry = exact ?? (game == 'puzzles' ? null : games[game]);
      if (entry == null) continue;
      final warmup =
          session['warmup_id'] != null ||
          session['session_tag'] == 'warmup' ||
          details is Map &&
              (details['warmup_owner'] != null ||
                  details['warmup_progress'] == true);
      rows.add((entry: entry, at: at, order: rows.length, warmup: warmup));
    }
    rows.sort((a, b) {
      final time = b.at.compareTo(a.at);
      // The local journal appends new rounds; keep that order on equal dates.
      return time != 0 ? time : b.order.compareTo(a.order);
    });

    final ranked = <String, CatalogEntry>{};
    final personal = <String, CatalogEntry>{};
    final counts = <String, int>{};
    for (final row in rows) {
      final route = row.entry.route;
      ranked.putIfAbsent(route, () => row.entry);
      if (row.warmup) continue;
      personal.putIfAbsent(route, () => row.entry);
      counts.update(route, (n) => n + 1, ifAbsent: () => 1);
    }
    CatalogEntry? favourite;
    var maxPlays = 0;
    for (final entry in personal.values) {
      final n = counts[entry.route]!;
      if (n <= maxPlays) continue;
      favourite = entry;
      maxPlays = n;
    }
    return RecentPlays._(ranked.values.take(limit).toList(), favourite);
  }

  final List<CatalogEntry> latest;
  final CatalogEntry? favourite;

  static String? _savedMode(String game, Object? raw) {
    if (raw is! String) return null;
    final mode = raw.trim().toLowerCase();
    if (game != 'sudoku') return mode;
    // Both Flutter and WebView append the step or legacy difficulty.
    final family = mode.split('-').first;
    if (const {
      'junior',
      'towers',
      'unequal',
      'killer',
      'free',
    }.contains(family)) {
      return family;
    }
    // Free mode writes a grid size such as 6x6 or 9x9.
    if (RegExp(r'^\d+x\d+$').hasMatch(mode)) return 'free';
    return mode;
  }
}

class RecentPlaysStrip extends StatelessWidget {
  const RecentPlaysStrip({
    super.key,
    required this.games,
    required this.onOpen,
  });

  final List<CatalogEntry> games;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    if (games.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            L.t('homeRecentlyPlayed'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final game in games)
                ActionChip(
                  key: ValueKey('recent-${game.route}'),
                  avatar: Icon(hubIcon(game.icon), size: 16),
                  label: Text(
                    game.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  tooltip: game.name,
                  onPressed: () => onOpen(game.route),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
