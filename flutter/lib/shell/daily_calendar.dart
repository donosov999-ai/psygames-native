import 'dart:async';

/// Calendar dates identify a daily puzzle, not the time spent playing it.
/// A paused game keeps its current puzzle; the next local day still arrives.
DateTime currentPuzzleDay() => DateTime.now();

Timer nextPuzzleDay(void Function() onNewDay) {
  final now = currentPuzzleDay();
  final midnight = DateTime(now.year, now.month, now.day + 1);
  return Timer(midnight.difference(now), onNewDay);
}
