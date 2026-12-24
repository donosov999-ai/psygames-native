import 'dart:async';

import 'package:flutter/foundation.dart';

import 'friends_service.dart';
import 'level_ladder.dart';
import 'shared_state.dart';
import 'supabase_rpc.dart';

/// ТАБЛИЦА РЕКОРДОВ (задача 0bcb1141, вид утверждён Денисом 24.12.2026).
///
/// Сервер прежний — `psygames_submit_score` и `psygames_leaderboard_top` веба (`leaderboard.ts`), круг —
/// `psygames_friends_top`. Уровень идёт на доску `<игра>_level` из общего [LevelLadder.lastWin], поэтому
/// зарядка, шаг тропы, разбор и показанное решение сюда не попадают: лестница их не засчитывает.
///
/// Доска одной величины: `lower` — меньше лучше (время).
class RankBoard {
  const RankBoard(this.id, {this.lower = false, this.min = 1, this.max = 200});
  final String id;
  final bool lower;
  final double min, max;

  bool better(num a, num b) => lower ? a < b : a > b;
}

/// Игра пилота: доска уровня и, где партию можно сравнить напрямую, доска величины.
class RankGame {
  const RankGame(this.level, {this.nameKey = '', this.value});
  final RankBoard level;
  final String nameKey;
  final RankBoard? value;
}

const schulteTimeBoard = RankBoard('schulte_table_5x5', lower: true, min: 3, max: 180);
const nBackBoard = RankBoard('n_back', max: 30);
const digitSpanBoard = RankBoard('digit_span', max: 12);

/// Новая игра подключается строкой: ключ — `gameId` её лестницы.
const rankGames = <String, RankGame>{
  'schulte_table': RankGame(RankBoard('schulte_table_level'), nameKey: 'schulteTable', value: schulteTimeBoard),
  'n_back': RankGame(RankBoard('n_back_level'), nameKey: 'nBack'),
  'digit_span': RankGame(RankBoard('digit_span_level'), nameKey: 'digitSpan', value: digitSpanBoard),
  // Другая подача — другая задача, своя доска: ряд целиком легче, чем по одной цифре.
  'digit_span_all': RankGame(RankBoard('digit_span_all_level'), nameKey: 'digitSpan'),
  'digit_span_voice': RankGame(RankBoard('digit_span_voice_level'), nameKey: 'digitSpan'),
};

class RankRow {
  const RankRow(this.place, this.name, this.score, {this.me = false});
  final int place;
  final String name;
  final num score;
  final bool me;
}

/// Готовая таблица: ряды и свой ряд. `mine.place == 0` — ниже полученной верхушки, точное место неизвестно.
class RankTable {
  const RankTable(this.rows, this.mine);
  final List<RankRow> rows;
  final RankRow? mine;
}

/// Последний рекорд этого запуска — для карточки итога.
typedef RankRecord = ({String board, num value, num? previous, bool improved});

class Leaderboard {
  Leaderboard(this.state, {SupabaseRpc? rpc}) : rpc = rpc ?? SupabaseRpc(state);

  /// Ставит оболочка на запуске; в пробах игр её нет — карточек и запросов тоже нет.
  static Leaderboard? instance;

  static Leaderboard bind(SharedState state, {SupabaseRpc? rpc}) {
    unbind();
    final board = Leaderboard(state, rpc: rpc);
    LevelLadder.lastWin.addListener(board._onWin);
    return instance = board;
  }

  static void unbind([SharedState? state]) {
    final old = instance;
    if (old == null || (state != null && !identical(old.state, state))) return;
    LevelLadder.lastWin.removeListener(old._onWin);
    instance = null;
  }

  /// Больше сервер не отдаёт: `least(p_limit, 50)` в `psygames_leaderboard_top`.
  static const topLimit = 50;
  static const _nameKey = 'psygames_leaderboard_player_name';

  final SharedState state;
  final SupabaseRpc rpc;
  final lastRecord = ValueNotifier<RankRecord?>(null);
  final Map<String, List<FriendScore>> _friends = {};
  final Map<String, Future<bool>> _sending = {};

  /// Детский профиль: результат остаётся на устройстве, общая таблица не показывается.
  bool get childMode => state.activeProfile == 'kids';

  static String bestKey(RankBoard b) => 'psygames_leaderboard_personal_best_${b.id}';
  static String _sentKey(RankBoard b) => 'psygames_leaderboard_sent_${b.id}';

  num? own(RankBoard b) => num.tryParse(state.get(bestKey(b)) ?? '');

  /// Лучший пройденный уровень: запись или звёзды — их пишет только засчитанная победа. Достигнутый уровень
  /// (`best`) не годится: его поднимает и «уровень сложнее» без победы.
  Future<num?> ownLevel(RankBoard b, LevelLadder ladder) async {
    final stars = (await ladder.stars()).keys;
    if (stars.isNotEmpty) await _remember(b, stars.reduce((x, y) => x > y ? x : y));
    return own(b);
  }

  Future<RankRecord?> _remember(RankBoard b, num value) async {
    if (!value.isFinite || value < b.min || value > b.max) return null;
    final previous = own(b);
    final improved = previous == null || b.better(value, previous);
    if (improved) await state.set(bestKey(b), '$value');
    return (board: b.id, value: value, previous: previous, improved: improved);
  }

  void _onWin() {
    final win = LevelLadder.lastWin.value;
    final game = win == null ? null : rankGames[win.gameId];
    if (win == null || game == null) return;
    unawaited(record(game.level, win.level));
  }

  /// Засчитанный результат: сначала на устройство, потом на сервер.
  Future<void> record(RankBoard b, num value) async {
    final r = await _remember(b, value);
    if (r == null) return;
    lastRecord.value = r;
    await sync(b);
  }

  /// Отправить лучший результат, если сервер его ещё не принял (не было сети, старый прогресс).
  Future<bool> sync(RankBoard b) => _sending[b.id] ??= _send(b).whenComplete(() {
    // Не стрелкой: `remove` вернул бы это же ожидание, и отправка ждала бы сама себя.
    _sending.remove(b.id);
  });

  Future<bool> _send(RankBoard b) async {
    if (childMode) return false;
    while (true) {
      final best = own(b);
      if (best == null || state.get(_sentKey(b)) == '$best') return best != null;
      final r = await rpc.call('psygames_submit_score', {
        'p_game_id': b.id,
        'p_player_id': await playerIdOf(state),
        'p_score': best,
      });
      final data = r.data;
      if (!r.ok || data is! Map || data['ok'] != true) return false;
      if (data['player_name'] case final String name when name.isNotEmpty) await state.set(_nameKey, name);
      await state.set(_sentKey(b), '$best');
    }
  }

  RankTable _table(RankBoard b, Iterable<({String name, num score, bool me})> source, {required bool complete}) {
    final mine = own(b);
    final rows = [
      for (final r in source)
        if (r.score.isFinite && (!r.me || mine == null)) r,
      if (mine != null) (name: '', score: mine, me: true),
    ];
    // При равном счёте свой ряд — после тех, кто пришёл раньше.
    final order = [for (final (i, r) in rows.indexed) (i, r)]
      ..sort((x, y) {
        final c = b.lower ? x.$2.score.compareTo(y.$2.score) : y.$2.score.compareTo(x.$2.score);
        return c != 0 ? c : x.$1.compareTo(y.$1);
      });
    final ranked = <RankRow>[
      for (final (i, r) in order.indexed) RankRow(i + 1, r.$2.name, r.$2.score, me: r.$2.me),
    ];
    final i = ranked.indexWhere((r) => r.me);
    if (i < 0) return RankTable(ranked, null);
    if (!complete && i == ranked.length - 1 && i >= topLimit) {
      return RankTable(ranked.sublist(0, i), RankRow(0, '', ranked[i].score, me: true));
    }
    return RankTable(ranked, ranked[i]);
  }

  RankTable _friendTable(RankBoard b, List<FriendScore> rows) =>
      _table(b, [for (final r in rows) (name: r.name, score: r.score, me: r.isMe)], complete: true);

  /// Круг друзей без запроса — то, что уже получено в этом запуске.
  RankTable? cachedFriends(RankBoard b) => switch (_friends[b.id]) {
    final rows? => _friendTable(b, rows),
    null => null,
  };

  /// `null` — сервер не ответил.
  Future<RankTable?> friends(RankBoard b) async {
    await sync(b);
    final rows = await FriendsService(state, rpc).top(b.id);
    if (rows == null) return null;
    _friends[b.id] = rows;
    return _friendTable(b, rows);
  }

  /// `null` — сервер не ответил.
  Future<RankTable?> everyone(RankBoard b) async {
    await sync(b);
    final top = rpc.call('psygames_leaderboard_top', {'p_game_id': b.id, 'p_limit': topLimit});
    // Имя спрашиваем заново: ник могли закрепить после последней отправки, и свой ряд задвоился бы.
    final who = await rpc.call('psygames_anon_name', {'p_player_id': await playerIdOf(state)});
    if (who.ok && who.data is String) await state.set(_nameKey, who.data! as String);
    final r = await top;
    if (!r.ok || r.data is! List) return null;
    final name = state.get(_nameKey);
    final rows = [
      for (final x in r.data! as List)
        if (x is Map && num.tryParse('${x['score']}') != null)
          (name: '${x['player_name'] ?? ''}', score: num.parse('${x['score']}'), me: name != null && x['player_name'] == name),
    ];
    return _table(b, rows, complete: rows.length < topLimit);
  }
}
