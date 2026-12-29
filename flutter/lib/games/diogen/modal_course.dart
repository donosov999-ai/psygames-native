import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../spatial_hub/spatial_hud.dart';
import 'board_completion.dart';
import 'modal_entry.dart';

/// Existing puzzle variants opened in a native route can share the ladder and
/// board result without keeping a second row of numbered stage selectors.
mixin DiogenModalCourse<T extends StatefulWidget> on State<T> {
  String get courseId;
  int get courseLevelCount;
  void resetCourseBoard(int index);
  bool get courseBoardSolved => false;

  LevelLadder? _courseLadder;
  LevelLadder? _parentLadder;
  DiogenBoardCompletion? _courseCompletion;
  int _roundLevel = 1;
  bool _recorded = false;
  bool get courseReady => _courseLadder != null;
  HudItem get courseLevelHud =>
      spatialLevelHud(_roundLevel - 1, courseLevelCount);
  bool get coursePersonal => !GamePreset.isTransit && !GamePreset.isWarmup;

  Widget courseShell(
    BuildContext context,
    GameShell game, {
    String? rule,
    required DiogenModeTeaching teaching,
  }) => diogenModeEntry(
    context,
    id: courseId,
    ladder: _courseLadder,
    game: game,
    rule: rule,
    teaching: teaching,
    prepare: (level) => _dealCourse(level),
  );

  @override
  void initState() {
    super.initState();
    _parentLadder = LevelLadder.current;
    unawaited(_openCourse());
  }

  Future<void> _openCourse() async {
    final state =
        context.getInheritedWidgetOfExactType<DiogenModeScope>()?.state ??
        await SharedState.open();
    if (!mounted) return;
    final ladder = LevelLadder(
      gameId: courseId,
      store: SharedLevelStore(state),
      maxLevel: courseLevelCount,
    );
    await ladder.load();
    if (!mounted) return;
    setState(() {
      _courseLadder = ladder;
      _courseCompletion = DiogenBoardCompletion(state, ladder);
      _dealCourse(_courseCompletion!.playingLevel);
    });
  }

  Future<void> pickCourseLevel(int level) async {
    final ladder = _courseLadder;
    if (ladder == null || !coursePersonal) return;
    await ladder.pick(level);
    if (!mounted) return;
    setState(() => _dealCourse(ladder.level));
  }

  void restartCourse() {
    final course = _courseCompletion;
    if (course == null) return;
    course.ladder.restoreAttemptLevel(_roundLevel);
    setState(() => _dealCourse(_roundLevel));
  }

  void _dealCourse(int level) {
    _roundLevel = level;
    _recorded = false;
    _courseCompletion!.reset();
    resetCourseBoard(level - 1);
  }

  void courseEditAccepted() => _courseCompletion?.editAccepted();

  void editCourseBoard(VoidCallback change) {
    if (!courseReady || _recorded) return;
    setState(change);
    courseEditAccepted();
    if (courseBoardSolved) unawaited(confirmCourseWin());
  }

  Future<void> confirmCourseWin() async {
    final course = _courseCompletion;
    if (course == null || _recorded) return;
    _recorded = true;
    await course.saveInlineWin(stars: 3);
    if (mounted && identical(course, _courseCompletion)) setState(() {});
  }

  Widget? courseResult(BuildContext context) => _courseCompletion?.inlineResult(
    context,
    playNext: () => unawaited(
      pickCourseLevel((_roundLevel + 1).clamp(1, courseLevelCount)),
    ),
  );

  @override
  void dispose() {
    _courseCompletion?.dispose();
    if (_courseLadder != null && LevelLadder.current == _courseLadder) {
      _parentLadder?.activateForCurrentScreen();
    }
    super.dispose();
  }
}
