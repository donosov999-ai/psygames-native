import 'playing_affinity.dart';
import 'sessions.dart';
import 'training_history.dart' show Wall, localDateKey;

/// Day bucket for the activity graph, independent of advancement and rewards.
class StatsActivityDay {
  const StatsActivityDay(
    this.date,
    this.seconds,
    this.qualified,
    this.incomplete,
  );

  final DateTime
  date; // Calendar date, expressed as UTC midnight (not an instant).
  final double seconds;
  final bool qualified;
  final bool incomplete;

  String get key => localDateKey(date);
}

List<StatsActivityDay> statsActivityDays(
  Iterable<Session> sessions, {
  required String profile,
  required bool scopeAll,
  required int now,
  required Wall wall,
}) {
  final today = wall(now);
  final end = DateTime.utc(today.year, today.month, today.day);
  final week = [
    for (var ago = 6; ago >= 0; ago--) end.subtract(Duration(days: ago)),
  ];
  final slotByDay = {
    for (var i = 0; i < week.length; i++) localDateKey(week[i]): i,
  };
  final seconds = List<double>.filled(week.length, 0);
  final qualified = List<bool>.filled(week.length, false);
  final incomplete = List<bool>.filled(week.length, false);

  for (final session in sessions) {
    final owner = session['profile_id'];
    if (!scopeAll && owner != profile) continue;
    final game = session['game_type'];
    if (game is! String || game.isEmpty) continue;
    final stamp = jsDateParse(session['timestamp']);
    if (!stamp.isFinite || stamp > now) continue;
    final slot = slotByDay[localDateKey(wall(stamp.toInt()))];
    if (slot == null) continue;

    // The tick is the existing weekly-rhythm qualification, never inferred
    // from a rounded bar length or from whether a level was passed.
    final practice = owner is String && playedPractice(session, owner);
    qualified[slot] = qualified[slot] || practice;
    final elapsed = jsNumField(session, 'time_seconds');
    if (elapsed.isFinite && elapsed > 0 && elapsed <= 86400) {
      seconds[slot] += elapsed;
    } else {
      incomplete[slot] = true;
    }
  }
  return List.unmodifiable([
    for (var i = 0; i < week.length; i++)
      StatsActivityDay(week[i], seconds[i], qualified[i], incomplete[i]),
  ]);
}
