import 'dart:collection';

part 'order_boards.dart';
part 'archive_boards.dart';
part 'load_boards.dart';

sealed class WorkshopBoard {
  const WorkshopBoard();

  int get actionCount;
  bool get won;
  Object get position;
  WorkshopBoard? play(int action);

  /// Search actual reachable states. The level bank uses only small layouts,
  /// so the same search can drive a shortest replay in the lesson.
  List<int>? solve() {
    final seen = <Object>{position};
    final queue = Queue<({WorkshopBoard board, List<int> path})>()
      ..add((board: this, path: const []));
    while (queue.isNotEmpty) {
      final entry = queue.removeFirst();
      if (entry.board.won) return entry.path;
      for (var action = 0; action < entry.board.actionCount; action++) {
        final next = entry.board.play(action);
        if (next != null && seen.add(next.position)) {
          queue.add((board: next, path: [...entry.path, action]));
        }
      }
    }
    return null;
  }
}

bool _valid(int index, int length) => index >= 0 && index < length;

List<T> _replace<T>(List<T> items, int index, T value) =>
    List.unmodifiable([...items.take(index), value, ...items.skip(index + 1)]);

int _max(List<int> values) => values.reduce((a, b) => a > b ? a : b);

String _letter(int index) => String.fromCharCode(65 + index);
