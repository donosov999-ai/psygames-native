import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/puzzle_cover_art.dart';
import '../../shell/resume_store.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';

/// Mode selection is a preference; only LevelLadder owns level and star credit.
T sortingCourseMode<T extends Enum>(
  SharedState? state,
  String family,
  List<T> modes,
) {
  final query = GamePreset.str('mode');
  final name = query.isNotEmpty
      ? query
      : GamePreset.isTransit || GamePreset.isWarmup
      ? ''
      : state?.get(SharedState.gamePreferenceKey('${family}_mode'));
  return modes.where((mode) => mode.name == name).firstOrNull ?? modes.first;
}

void selectSortingCourseMode(SharedState? state, String family, Enum mode) {
  if (state == null) return;
  unawaited(
    state.set(SharedState.gamePreferenceKey('${family}_mode'), mode.name),
  );
}

/// Each mode has one ladder, one source of credit and one saved attempt.
/// The game supplies only its board data, legal moves and completion predicate.
final class SortingRankedCourse {
  SortingRankedCourse(
    SharedState state, {
    required String gameId,
    required int count,
    required String cover,
  }) : _cover = PuzzleCoverArt.path(cover),
       _personal = !GamePreset.isTransit && !GamePreset.isWarmup,
       _resume = ResumeStore(state, gameId, 1),
       ladder = LevelLadder(
         gameId: gameId,
         store: SharedLevelStore(state),
         maxLevel: count,
       ) {
    completion = DiogenBoardCompletion(state, ladder);
  }

  final LevelLadder ladder;
  final ResumeStore _resume;
  final String _cover;
  final bool _personal;
  late final DiogenBoardCompletion completion;

  int get selectedIndex => completion.playingLevel - 1;
  bool get personal => _personal;

  Future<void> load() => ladder.load();

  List<dynamic> readBoard(int index) {
    if (!_personal) return const [];
    final data = _resume.peek();
    final payload = data?['board'];
    return data?['level'] == index + 1 && payload is List ? payload : const [];
  }

  void save(int boardIndex, List<Object?> board) {
    if (!_personal) return;
    if (board.isEmpty) {
      unawaited(_resume.clear());
    } else {
      unawaited(_resume.save({'level': boardIndex + 1, 'board': board}));
    }
  }

  Future<bool> finish(BuildContext context) async {
    if (_personal) unawaited(_resume.clear());
    return completion.win(context);
  }

  Widget home({
    required String title,
    required String rule,
    required Widget modePicker,
    required VoidCallback play,
    required ValueChanged<int> pick,
    VoidCallback? lesson,
  }) => GameShell(
    title: title,
    allowPause: false,
    onLesson: lesson,
    setupLadder: ladder,
    onSetupLevelChanged: () => pick(ladder.level),
    startAction: GameStartAction(
      key: const Key('sorting-ranked-start'),
      onTap: play,
    ),
    field: (context, height) => SetupScroll(
      height: height,
      shellOwnsStart: true,
      onStart: null,
      children: [
        modePicker,
        GameSetupLead.ranked(
          slug: ladder.gameId,
          icon: Icons.grid_view_outlined,
          art: _cover,
          ladder: ladder,
          onPick: pick,
        ),
        Text(rule, textAlign: TextAlign.center),
      ],
    ),
  );

  void lesson(
    BuildContext context, {
    required String title,
    required String rule,
    required String move,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: title,
          rule: rule,
          steps: [LessonStep(text: move)],
          board: (_, size, _) => SizedBox.square(
            dimension: size,
            child: Image.asset(
              _cover,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
          ),
        ),
      ),
    );
  }

  void dispose() => completion.dispose();

  static List<List<int>>? tuples(Object? data, int width) {
    if (data is! List) return null;
    final rows = <List<int>>[];
    for (final row in data) {
      if (row is! List || row.length != width || row.any((v) => v is! int)) {
        return null;
      }
      rows.add(row.cast<int>());
    }
    return rows;
  }

  static List<T> restoreHistory<T>(
    List<dynamic> values,
    T? Function(Object?) decode,
  ) {
    final history = <T>[];
    for (final value in values) {
      final board = decode(value);
      if (board == null) return [];
      history.add(board);
    }
    return history;
  }
}
