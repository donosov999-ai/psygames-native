import 'dart:async';

import 'package:flutter/material.dart';

import 'friends_model.dart';
import 'friends_screen.dart';
import 'game_colors.dart';
import 'game_shell.dart';
import 'l10n.dart';
import 'leaderboard.dart';
import 'level_ladder.dart';
import 'web_theme.dart';

/// Значение доски подписью: уровень, секунды или длина ряда.
String rankValue(RankBoard b, num v) => b.id.endsWith('_level')
    ? '${L.t('label_level_short')} ${v.round()}'
    : b.lower
    ? '${v.toStringAsFixed(1)} ${L.t('secShort')}'
    : '${v.round()}';

/// Место среди друзей; круга нет или связи нет — приглашение сравниться.
String _friendPlace(RankTable? t) => t?.mine != null && t!.rows.length > 1
    ? L.f('ranksFriendPlace', {'n': '${t.mine!.place}'})
    : L.t('ranksCompare');

Future<void> openLeaderboard(BuildContext context, String gameId, {bool value = false}) {
  final frame = GameShell.auroraFrameOf(context) ?? Theme.of(context);
  return Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => Theme(data: frame, child: LeaderboardScreen(gameId: gameId, value: value))),
  );
}

/// Карточка на экране игры. Рекорда ещё нет — карточки нет.
class RankHomeCard extends StatefulWidget {
  const RankHomeCard({super.key, required this.ladder});
  final LevelLadder ladder;

  @override
  State<RankHomeCard> createState() => _RankHomeCardState();
}

class _RankHomeCardState extends State<RankHomeCard> {
  num? _own;
  RankTable? _friends;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(RankHomeCard old) {
    super.didUpdateWidget(old);
    if (old.ladder.gameId == widget.ladder.gameId) return;
    _own = null;
    _friends = null;
    unawaited(_load());
  }

  Future<void> _load() async {
    final id = widget.ladder.gameId;
    final service = Leaderboard.instance, game = rankGames[id];
    if (service == null || game == null) return;
    bool here() => mounted && widget.ladder.gameId == id;
    final own = await service.ownLevel(game.level, widget.ladder);
    if (!here() || own == null) return;
    setState(() {
      _own = own;
      _friends = service.cachedFriends(game.level);
    });
    final fresh = await service.friends(game.level);
    if (here() && fresh != null) setState(() => _friends = fresh);
  }

  @override
  Widget build(BuildContext context) => _own == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 12),
          child: RankSummaryCard(
            key: const Key('rank-home-card'),
            title: L.t('ranksMyBest'),
            value: '${_own!.round()}',
            place: _friendPlace(_friends),
            onOpen: () => unawaited(openLeaderboard(context, widget.ladder.gameId)),
          ),
        );
}

/// Карточка на итоге: ждёт, пока рекорд записан, и показывает место, как только оно известно.
class _RankResult extends StatefulWidget {
  const _RankResult({required this.board, required this.accept, required this.onOpen});
  final RankBoard board;
  final bool Function(RankRecord) accept;
  final VoidCallback onOpen;

  @override
  State<_RankResult> createState() => _RankResultState();
}

class _RankResultState extends State<_RankResult> {
  Leaderboard? _service;
  RankRecord? _record;
  RankTable? _friends;

  @override
  void initState() {
    super.initState();
    _service = Leaderboard.instance;
    _service?.lastRecord.addListener(_onRecord);
    _take();
  }

  @override
  void dispose() {
    _service?.lastRecord.removeListener(_onRecord);
    super.dispose();
  }

  void _onRecord() {
    if (mounted) setState(_take);
  }

  void _take() {
    final service = _service, r = service?.lastRecord.value;
    if (service == null || r == null || r.board != widget.board.id || !widget.accept(r)) return;
    _record = r;
    _friends = service.cachedFriends(widget.board);
    unawaited(
      service.friends(widget.board).then((t) {
        if (mounted && t != null) setState(() => _friends = t);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = _record, service = _service;
    if (r == null || service == null) return const SizedBox.shrink();
    final best = r.improved ? r.value : service.own(widget.board) ?? r.value;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: RankSummaryCard(
        key: const Key('rank-result-card'),
        title: r.improved ? L.t('ranksNewBest') : L.t('personalBest'),
        value: rankValue(widget.board, best),
        previous: r.improved && r.previous != null ? L.f('ranksWas', {'n': rankValue(widget.board, r.previous!)}) : null,
        place: _friendPlace(_friends),
        onOpen: widget.onOpen,
      ),
    );
  }
}

/// Итог пройденного уровня. [open] останавливает автопереход, пока открыта таблица.
class RankLevelResultCard extends StatelessWidget {
  const RankLevelResultCard({super.key, required this.ladder, required this.level, required this.open});
  final LevelLadder ladder;
  final int level;
  final void Function(Future<void> Function() show) open;

  @override
  Widget build(BuildContext context) {
    final game = rankGames[ladder.gameId];
    if (game == null || Leaderboard.instance == null) return const SizedBox.shrink();
    return _RankResult(
      board: game.level,
      // Рекорд прошлой партии не выдаётся за этот итог: победа должна быть записана за этот уровень.
      accept: (r) => r.value == level && LevelLadder.lastWin.value?.level == level && LevelLadder.lastWin.value?.gameId == ladder.gameId,
      onOpen: () => open(() => openLeaderboard(context, ladder.gameId)),
    );
  }
}

/// Итог партии, которая сравнивается величиной («Свободно» 5×5).
class RankValueResultCard extends StatelessWidget {
  const RankValueResultCard({super.key, required this.gameId});
  final String gameId;

  @override
  Widget build(BuildContext context) {
    final board = rankGames[gameId]?.value;
    if (board == null || Leaderboard.instance == null) return const SizedBox.shrink();
    return _RankResult(
      board: board,
      accept: (_) => true,
      onOpen: () => unawaited(openLeaderboard(context, gameId, value: true)),
    );
  }
}

const _gold = GameColors.rankGold;

/// Карточка на экране результата и на экране игры: свой рекорд, место среди друзей, вход в таблицу.
class RankSummaryCard extends StatelessWidget {
  const RankSummaryCard({super.key, required this.title, required this.value, this.previous, required this.place, this.onOpen});
  final String title, value, place;
  final String? previous;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final web = WebTheme.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    return Material(
      color: web.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: web.border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: _gold.withValues(alpha: .16), shape: BoxShape.circle),
                child: const Icon(Icons.emoji_events_rounded, color: _gold, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: web.textSecondary)),
                    Text.rich(
                      TextSpan(
                        text: value,
                        children: [
                          if (previous != null)
                            TextSpan(
                              text: '   $previous',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: web.textSecondary),
                            ),
                        ],
                      ),
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: web.text),
                    ),
                    Text(place, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: web.text)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: primary, size: 28),
            ],
          ),
        ),
      ),
    );
  }
}

/// Экран таблицы: «Друзья / Все», «Уровень / величина», свой ряд прибит внизу, когда он не виден сверху.
class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key, required this.gameId, this.value = false});
  final String gameId;
  final bool value;

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  static const _seen = 8;
  late final RankGame _game = rankGames[widget.gameId]!;
  late final Leaderboard? _service = Leaderboard.instance;
  late bool _value = widget.value && _game.value != null;
  bool _all = false, _loading = true;
  RankTable? _table;
  int _request = 0;

  RankBoard get _board => _value ? _game.value! : _game.level;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final service = _service, request = ++_request, board = _board;
    if (service == null) return;
    final table = _all ? await service.everyone(board) : await service.friends(board);
    if (!mounted || request != _request) return;
    setState(() {
      _table = table;
      _loading = false;
    });
  }

  void _pick(VoidCallback change) {
    setState(() {
      change();
      _loading = true;
      _table = null;
    });
    unawaited(_load());
  }

  Future<void> _invite() async {
    final service = _service;
    if (service == null) return;
    enterFriends();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          body: SafeArea(child: FriendsScreen(state: service.state, onBack: () => Navigator.of(context).pop())),
        ),
      ),
    );
    if (mounted) _pick(() {});
  }

  @override
  Widget build(BuildContext context) => GameShell(
    title: L.t('ranksTitle'),
    allowPause: false,
    allowFavorite: false,
    levelMap: false,
    onBack: () => Navigator.of(context).pop(),
    field: (context, height) => SizedBox(height: height, child: _body(context)),
  );

  Widget _body(BuildContext context) {
    final web = WebTheme.of(context);
    final own = _service?.own(_board);
    final mine = _table?.mine ?? (own == null ? null : RankRow(0, '', own, me: true));
    final rows = _table?.rows ?? const <RankRow>[];
    // Одинокий свой ряд — ещё не сравнение: говорим, что круг пуст.
    final alone = !_loading && rows.every((r) => r.me);
    final pinned = mine != null && (_table == null || mine.place == 0 || mine.place > _seen);
    final message = _loading
        ? null
        : _table == null
        ? L.t('ranksOffline')
        : !alone
        ? null
        : _all
        ? L.t('ranksEmpty')
        : L.t('friendsViewNoFriends');
    final value = _game.value;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            L.t(_game.nameKey),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: web.text),
          ),
          const SizedBox(height: 10),
          if (_service?.childMode != true) ...[
            _Segment(
              id: 'rank-who',
              items: [(L.t('friendsTitle'), Icons.group_rounded), (L.t('ranksEveryone'), Icons.public_rounded)],
              on: _all ? 1 : 0,
              onPick: (i) => _pick(() => _all = i == 1),
            ),
            const SizedBox(height: 8),
          ],
          if (value != null) ...[
            _Segment(
              id: 'rank-what',
              items: [
                (L.t('level'), Icons.flag_rounded),
                value.lower ? (L.t('ranksTime'), Icons.timer_outlined) : (L.t('ranksSpan'), Icons.pin_outlined),
              ],
              on: _value ? 1 : 0,
              onPick: (i) => _pick(() => _value = i == 1),
            ),
            const SizedBox(height: 4),
          ],
          const SizedBox(height: 8),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    key: const Key('rank-list'),
                    padding: EdgeInsets.zero,
                    children: [
                      for (final r in rows) _RankLine(row: r, value: rankValue(_board, r.score)),
                      if (message != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
                          child: Text(
                            message,
                            key: const Key('rank-message'),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 16, height: 1.35, color: web.textSecondary),
                          ),
                        ),
                      if (_table == null)
                        Center(
                          child: TextButton.icon(
                            key: const Key('rank-retry'),
                            onPressed: () => _pick(() {}),
                            icon: const Icon(Icons.refresh_rounded),
                            label: Text(L.t('retry')),
                          ),
                        ),
                    ],
                  ),
          ),
          if (!_loading && pinned) ...[
            Divider(height: 16, color: web.border),
            _RankLine(key: const Key('rank-mine'), row: mine, value: rankValue(_board, mine.score), offline: _table == null),
          ],
          if (!_all)
            OutlinedButton.icon(
              key: const Key('rank-invite'),
              onPressed: () => unawaited(_invite()),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                foregroundColor: web.text,
                side: BorderSide(color: web.border),
              ),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: Text(L.t('ranksInvite'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({required this.id, required this.items, required this.on, required this.onPick});
  final String id;
  final List<(String, IconData)> items;
  final int on;
  final ValueChanged<int> onPick;

  static const _fill = GameColors.rankTab, _ink = GameColors.onRankTab;

  @override
  Widget build(BuildContext context) {
    final web = WebTheme.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: web.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: web.border),
      ),
      child: Row(
        children: [
          for (final (i, item) in items.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == on,
                child: GestureDetector(
                  key: Key('$id-$i'),
                  behavior: HitTestBehavior.opaque,
                  onTap: i == on ? null : () => onPick(i),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: i == on ? _fill : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(item.$2, size: 20, color: i == on ? _ink : web.textSecondary),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            item.$1,
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: i == on ? _ink : web.text),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RankLine extends StatelessWidget {
  const _RankLine({super.key, required this.row, required this.value, this.offline = false});
  final RankRow row;
  final String value;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final web = WebTheme.of(context);
    final medal = switch (row.place) { 1 => _gold, 2 => GameColors.rankSilver, 3 => GameColors.rankBronze, _ => null };
    final place = row.place > 0 ? '${row.place}' : offline ? '—' : '${Leaderboard.topLimit}+';
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: row.me ? Color.alphaBlend(_gold.withValues(alpha: .22), web.surface) : web.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: row.me ? _gold : web.border, width: row.me ? 2 : 1),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: medal == null
                ? Text(
                    place,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: web.text),
                  )
                : Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: medal, shape: BoxShape.circle),
                    child: Text(
                      place,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white),
                    ),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              row.me ? L.t('pairsDuelYou') : row.name.replaceAll('_', ' '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 16, fontWeight: row.me ? FontWeight.w800 : FontWeight.w600, color: web.text),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: web.text,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
