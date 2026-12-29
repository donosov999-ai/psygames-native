import 'dart:convert';

import '../../shell/shared_state.dart';
import 'board.dart';
import 'challenges.dart';

class BlockDailyRound {
  const BlockDailyRound(this.day, this.version, this.board);
  final int day, version;
  final BlockBoard board;

  static const bankVersion = 1;

  // Encode local civil dates as UTC midnights, without DST or timezone offsets.
  static int dayOf(DateTime local) => DateTime.utc(
    local.year,
    local.month,
    local.day,
  ).difference(DateTime.utc(1970)).inDays;

  DateTime get date => DateTime.utc(1970).add(Duration(days: day));

  BlockChallenge get task => switch (version) {
    1 => blockDailyV1[day % blockDailyV1.length],
    _ => throw StateError('Unknown daily block bank'),
  };

  static BlockDailyRound today(DateTime local) {
    final day = dayOf(local);
    final task = blockDailyV1[day % blockDailyV1.length];
    return BlockDailyRound(day, bankVersion, task.start(BlockMode.daily));
  }

  BlockDailyRound withBoard(BlockBoard next) =>
      BlockDailyRound(day, version, next);

  Map<String, Object?> toJson() => {
    'day': day,
    'bank': version,
    'board': board.toJson(),
  };

  static BlockDailyRound? restore(Object? value) {
    if (value is! Map || value['day'] is! int || value['bank'] != 1) {
      return null;
    }
    final day = value['day'] as int;
    if (day < -719162 || day > 2932896) return null;
    final board = BlockBoard.restore(BlockMode.daily, value['board']);
    return board == null ? null : BlockDailyRound(day, 1, board);
  }
}

/// One local write records the solved date and removes its unfinished board.
class BlockDailyStore {
  BlockDailyStore(this.state);
  final SharedState state;

  static final _key = SharedState.gamePreferenceKey('block_puzzles_daily');
  static Future<void> _writes = Future.value();

  Map<String, Object?> _read() {
    try {
      return (jsonDecode(state.get(_key) ?? '{}') as Map)
          .cast<String, Object?>();
    } on FormatException {
      return {};
    } on TypeError {
      return {};
    }
  }

  Set<int> _wins(Map<String, Object?> data) {
    final wins = data['wins'];
    return wins is List ? wins.whereType<int>().toSet() : {};
  }

  bool completed(int day) => _wins(_read()).contains(day);

  BlockDailyRound open(DateTime local) {
    final data = _read();
    final draft = BlockDailyRound.restore(data['draft']);
    if (draft != null &&
        !_wins(data).contains(draft.day) &&
        !draft.task.finished(draft.board)) {
      return draft;
    }
    return BlockDailyRound.today(local);
  }

  Future<bool> save(BlockDailyRound round) {
    final write = _writes.then((_) async {
      final data = _read();
      final wins = _wins(data);
      if (wins.contains(round.day)) return false;
      final won = round.task.won(round.board);
      if (won) wins.add(round.day);
      final existing = BlockDailyRound.restore(data['draft']);
      final draft = won && existing?.day == round.day
          ? null
          : won
          ? existing
          : round;
      await state.set(
        _key,
        jsonEncode({
          if (draft != null) 'draft': draft.toJson(),
          'wins': wins.toList(),
        }),
      );
      return won;
    });
    _writes = write.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return write;
  }
}
