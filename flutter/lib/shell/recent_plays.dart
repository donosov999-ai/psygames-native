import 'package:flutter/material.dart';

import '../games/counting_hub/groups.dart' show numberRunFreeRoute;
import '../games/sum_mixed/route.dart';
import 'catalog.dart';
import 'catalog_kit.dart';
import 'hub_screen.dart' show hubIcon;
import 'l10n.dart';
import 'sessions.dart';
import 'shared_state.dart';

/// One history for both tabs. Menu visits, recommendations and launches are
/// deliberately not inputs; some real boards record a zero duration.
class RecentPlays {
  RecentPlays._(
    this.latest,
    this.mostPlayed,
    this.favourite,
    this.activity,
    this.comeback,
  );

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
    final personalCounts = <String, int>{};
    for (final row in rows) {
      final route = row.entry.route;
      ranked.putIfAbsent(route, () => row.entry);
      counts.update(route, (n) => n + 1, ifAbsent: () => 1);
      if (row.warmup) continue;
      personal.putIfAbsent(route, () => row.entry);
      personalCounts.update(route, (n) => n + 1, ifAbsent: () => 1);
    }
    CatalogEntry? favourite;
    var maxPlays = 0;
    for (final entry in personal.values) {
      final n = personalCounts[entry.route]!;
      if (n <= maxPlays) continue;
      favourite = entry;
      maxPlays = n;
    }
    final byFrequency = ranked.values.indexed.toList()
      ..sort((a, b) {
        final count = counts[b.$2.route]!.compareTo(counts[a.$2.route]!);
        return count != 0 ? count : a.$1.compareTo(b.$1);
      });
    return RecentPlays._(
      ranked.values.take(limit).toList(),
      byFrequency.take(4).map((item) => item.$2).toList(),
      favourite,
      {
        for (final (index, route) in ranked.keys.indexed)
          route: (recency: ranked.length - index, rounds: counts[route]!),
      },
      _comeback(rows),
    );
  }

  /// Куда звать после перерыва: игра, в которой за последние сутки занятий больше всего
  /// партий, поровну — более свежая. Шаги зарядки не в счёт: их выбрал не человек.
  /// [last] — последнее занятие вообще, от него считается тишина.
  static ({CatalogEntry entry, DateTime last})? _comeback(
    List<({CatalogEntry entry, double at, int order, bool warmup})> rows,
  ) {
    final own = rows.where((row) => !row.warmup);
    if (own.isEmpty) return null;
    final since = own.first.at - const Duration(hours: 24).inMilliseconds;
    final counts = <String, int>{};
    for (final row in own) {
      if (row.at < since) break;
      counts.update(row.entry.route, (n) => n + 1, ifAbsent: () => 1);
    }
    var best = own.first;
    for (final row in own) {
      if ((counts[row.entry.route] ?? 0) > counts[best.entry.route]!) best = row;
    }
    return (
      entry: best.entry,
      last: DateTime.fromMillisecondsSinceEpoch(rows.first.at.toInt()),
    );
  }

  final List<CatalogEntry> latest;
  final List<CatalogEntry> mostPlayed;
  final CatalogEntry? favourite;
  final Map<String, ({int recency, int rounds})> activity;
  final ({CatalogEntry entry, DateTime last})? comeback;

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
    required this.kit,
    required this.onOpen,
    this.frequent = false,
  });

  final List<CatalogEntry> games;
  final CatalogKit kit;
  final ValueChanged<String> onOpen;
  final bool frequent;

  String? _iconFile(CatalogEntry game) {
    final byRoute = kit.icons['byRoute'] as Map?;
    // A mode can have its own artwork. Use the base game's icon only when it
    // doesn't, so a direct entry never turns into a generic shortcut.
    return (byRoute?[game.route] as String?) ??
        kit.iconFile(game) ??
        (byRoute?[Uri.tryParse(game.route)?.path] as String?);
  }

  String _caption(CatalogEntry game) => switch (game.nameKey) {
    'digitSpan' when L.locale == 'ru' => L.t('label_digits_numbers'),
    'nBack' ||
    'mnemonics' ||
    'wordPairs' => game.name.split(RegExp('[:：]')).first.trim(),
    _ => game.name,
  };

  Widget _shortcut(BuildContext context, CatalogEntry game, double width) {
    final theme = Theme.of(context);
    final file = _iconFile(game);
    final fallback = ColoredBox(
      color: theme.colorScheme.secondaryContainer,
      child: Icon(
        hubIcon(game.icon),
        color: theme.colorScheme.onSecondaryContainer,
        size: 24,
      ),
    );
    void open() => onOpen(game.route);
    return SizedBox(
      width: width,
      child: Semantics(
        key: ValueKey('${frequent ? 'most-played' : 'recent'}-${game.route}'),
        label: game.name,
        button: true,
        onTap: open,
        excludeSemantics: true,
        child: Tooltip(
          message: game.name,
          child: InkWell(
            onTap: open,
            borderRadius: BorderRadius.circular(11),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Column(
                children: [
                  SizedBox.square(
                    dimension: 48,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: file == null
                          ? fallback
                          : Image.asset(
                              'assets/game_icons/$file',
                              fit: BoxFit.cover,
                              excludeFromSemantics: true,
                              errorBuilder: (_, _, _) => fallback,
                            ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _caption(game),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (games.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            frequent ? L.t('homeMostPlayed') : L.t('homeRecentlyPlayed'),
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 8.0;
              // At phone widths below 340 pt (32 pt gutters), show the three
              // newest games without wrapping or hiding them off-screen.
              final slots = !frequent && constraints.maxWidth < 308 ? 3 : 4;
              final width = (constraints.maxWidth - (slots - 1) * gap) / slots;
              return Row(
                spacing: gap,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final game in games.take(slots))
                    _shortcut(context, game, width),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
