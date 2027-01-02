import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';
import 'model.dart';

class ChampionshipSearchScreen extends StatefulWidget {
  const ChampionshipSearchScreen({
    super.key,
    required this.state,
    required this.mode,
  });

  final SharedState state;
  final ChampionshipSearchMode mode;

  @override
  State<ChampionshipSearchScreen> createState() =>
      _ChampionshipSearchScreenState();
}

class _ChampionshipSearchScreenState extends State<ChampionshipSearchScreen> {
  late final _ladder = LevelLadder(
    gameId: widget.mode.gameId,
    store: SharedLevelStore(widget.state),
    maxLevel: championshipSearchLevels,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  late final _resume = ResumeStore(
    widget.state,
    widget.mode.gameId,
    1,
    profile: widget.state.activeProfile,
  );
  late ChampionshipSearchBoard _board;
  var _level = 1;
  var _ready = false;
  var _won = false;
  var _savingWin = false;
  var _errors = 0;
  int? _wrong;
  final _found = <int>{};
  Future<void> _writes = Future.value();

  bool get _pose => widget.mode == ChampionshipSearchMode.pose;
  String get _title => switch (widget.mode) {
    ChampionshipSearchMode.scene => L.t('champScenesTitle'),
    ChampionshipSearchMode.pose => L.t('champPoseTitle'),
    ChampionshipSearchMode.primes => L.t('champPrimeAddressesTitle'),
  };
  String get _rule => switch (widget.mode) {
    ChampionshipSearchMode.scene => L.t('champScenesRule'),
    ChampionshipSearchMode.pose => L.t('champPoseRule'),
    ChampionshipSearchMode.primes => L.t('champPrimeAddressesRule'),
  };

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _level = _completion.playingLevel;
      _board = championshipSearchBoard(widget.mode, _level);
      final draft = SpatialCourse.personal ? _resume.peek() : null;
      if (draft?['found'] case final List ids when draft?['level'] == _level) {
        final restored = ids.whereType<int>().toSet();
        if (restored.length == ids.length &&
            restored.length < _board.targets.length &&
            _board.targets.containsAll(restored)) {
          _found.addAll(restored);
          if (draft?['errors'] case final int errors when errors >= 0) {
            _errors = errors;
          }
        }
      }
      _ready = true;
    });
  }

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }

  void _save() {
    if (!SpatialCourse.personal) return;
    final snapshot = {
      'level': _level,
      'errors': _errors,
      'found': _found.toList(),
    };
    final clear = _won || (_found.isEmpty && _errors == 0);
    _writes = _writes
        .then((_) async {
          if (clear) {
            await _resume.clear();
          } else {
            await _resume.save(snapshot);
          }
        })
        .catchError((Object _) {});
  }

  void _start(int level) {
    if (_savingWin) return;
    _completion.reset();
    LessonUsed.reset();
    setState(() {
      _level = level;
      _board = championshipSearchBoard(widget.mode, level);
      _won = false;
      _errors = 0;
      _wrong = null;
      _found.clear();
    });
    _save();
  }

  void _pick(int index) {
    if (_won || _found.contains(index)) return;
    if (!_board.matches(index)) {
      setState(() {
        _wrong = index;
        _errors++;
      });
      _save();
      unawaited(_completion.rejectBoard());
      return;
    }
    setState(() {
      _wrong = null;
      _found.add(index);
      _won = _found.length == _board.targets.length;
      _savingWin = _won;
    });
    _save();
    if (_won) {
      unawaited(_finish());
    } else {
      _completion.editAccepted();
    }
  }

  Future<void> _finish() async {
    await _completion.saveInlineWin(stars: (3 - _errors).clamp(1, 3));
    if (mounted) setState(() => _savingWin = false);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _ready,
    rule: _rule,
    route: widget.mode.route,
    prepare: _start,
    nativeLesson: () => NativeSpatialLesson([
      (
        explanation: _rule,
        field: (_, side) {
          final example = championshipSearchBoard(widget.mode, 1);
          return SizedBox.square(
            dimension: side,
            child: _Board(
              board: example,
              pose: _pose,
              found: {example.targets.first},
            ),
          );
        },
      ),
    ]),
    levelPreview: (level) => SizedBox(
      height: 150,
      child: _Board(
        board: championshipSearchBoard(widget.mode, level),
        pose: _pose,
      ),
    ),
    game: GameShell(
      title: _title,
      onRules: () => showGameRules(context, title: _title, ruleText: _rule),
      hud: [
        spatialLevelHud(_level - 1, championshipSearchLevels),
        if (_ready)
          HudItem(
            label: L.t('label_found'),
            value: '${_found.length}/${_board.targets.length}',
            widthSample: '8/8',
            icon: Icons.center_focus_strong,
          ),
      ],
      levelMap: _ready && SpatialCourse.personal,
      playLevel: SpatialCourse.personal && !_savingWin
          ? (level) => SpatialCourse.play(context, _ladder, level, _start)
          : null,
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh_rounded,
          onPressed: () {
            if (_savingWin) return;
            _ladder.restoreAttemptLevel(_level);
            _start(_level);
          },
        ),
      ],
      toolbar: _completion.inlineResult(
        context,
        playNext: () {
          if (_level < championshipSearchLevels) {
            unawaited(SpatialCourse.play(context, _ladder, _level + 1, _start));
          } else {
            _ladder.restoreAttemptLevel(_level);
            _start(_level);
          }
        },
      ),
      field: (_, _) => !_ready
          ? const Center(child: CircularProgressIndicator())
          : _Board(
              board: _board,
              pose: _pose,
              found: _found,
              wrong: _wrong,
              onPick: _won ? null : _pick,
            ),
    ),
  );
}

class _Board extends StatelessWidget {
  const _Board({
    required this.board,
    required this.pose,
    this.found = const {},
    this.wrong,
    this.onPick,
  });

  final ChampionshipSearchBoard board;
  final bool pose;
  final Set<int> found;
  final int? wrong;
  final ValueChanged<int>? onPick;

  @override
  Widget build(BuildContext context) {
    final roles = GamePlaySurface.boardOf(context);
    final aurora = GamePlaySurface.usesCrystal(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        children: [
          SizedBox(
            height: 54,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  board.target.address == null
                      ? L.t('goalLabel')
                      : L.t('champPrimeAddressesGoal'),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 38,
                  height: 38,
                  decoration: aurora
                      ? BoxDecoration(
                          color: roles.cell,
                          border: Border.all(color: roles.boardLineStrong),
                          borderRadius: BorderRadius.circular(8),
                        )
                      : null,
                  padding: aurora ? const EdgeInsets.all(2) : null,
                  child: _Mark(
                    mark: board.target,
                    pose: pose,
                    ink: roles.onCell,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: LayoutBuilder(
                builder: (context, bounds) {
                  final side = (bounds.maxWidth / board.width).clamp(
                    0.0,
                    bounds.maxHeight / board.rows,
                  );
                  return SizedBox(
                    key: const Key('champ-search-board'),
                    width: side * board.width,
                    height: side * board.rows,
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Column(
                        children: [
                          for (var y = 0; y < board.rows; y++)
                            Expanded(
                              child: Row(
                                children: [
                                  for (var x = 0; x < board.width; x++)
                                    Expanded(
                                      child: _cell(roles, y * board.width + x),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cell(GameColors roles, int index) {
    final mark = board.marks[index];
    final done = found.contains(index);
    final rejected = wrong == index;
    final color = done
        ? roles.correct
        : rejected
        ? roles.wrong
        : roles.boardLine;
    final paper = Color.lerp(
      roles.cell,
      [roles.highlight, roles.reward, roles.selected][board.theme],
      .06 + .035 * mark.tint,
    );
    return Padding(
      padding: const EdgeInsets.all(1),
      child: Material(
        color: paper,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: color, width: done || rejected ? 2 : 1),
        ),
        child: InkWell(
          key: ValueKey('champ-search-cell-$index'),
          borderRadius: BorderRadius.circular(8),
          onTap: onPick == null || done ? null : () => onPick!(index),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: const EdgeInsets.all(5),
                child: _Mark(mark: mark, pose: pose, ink: roles.onCell),
              ),
              if (done || rejected)
                Align(
                  alignment: Alignment.bottomRight,
                  child: Icon(
                    done ? Icons.check : Icons.close,
                    color: color,
                    size: 13,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark({required this.mark, required this.pose, required this.ink});
  final SearchMark mark;
  final bool pose;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    if (mark.address case final number?) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.home_outlined, size: 16, color: ink),
            Text(
              '$number',
              style: TextStyle(color: ink, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      );
    }
    return CustomPaint(painter: _MarkPainter(mark, pose, ink));
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.mark, this.pose, this.ink);
  final SearchMark mark;
  final bool pose;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    if (side <= 0) return;
    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(side);
    final paint = Paint()
      ..color = ink
      ..strokeWidth = .07
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    if (pose) {
      canvas.drawCircle(const Offset(.5, .19), .09, paint);
      canvas.drawLine(const Offset(.5, .31), const Offset(.5, .63), paint);
      final leftArm = [.22, .44, .67][mark.kind % 3];
      final rightArm = [.23, .63][mark.kind ~/ 3];
      canvas.drawLine(const Offset(.5, .36), Offset(.17, leftArm), paint);
      canvas.drawLine(const Offset(.5, .36), Offset(.83, rightArm), paint);
      canvas.drawLine(
        const Offset(.5, .63),
        Offset(mark.variant.isEven ? .28 : .43, .88),
        paint,
      );
      canvas.drawLine(
        const Offset(.5, .63),
        Offset(mark.variant < 2 ? .73 : .57, .88),
        paint,
      );
    } else {
      final shape = Path();
      switch (mark.kind) {
        case 0:
          shape.addOval(const Rect.fromLTWH(.22, .22, .56, .56));
        case 1:
          shape.addRect(const Rect.fromLTWH(.24, .24, .52, .52));
        case 2:
          shape.moveTo(.5, .18);
          shape.lineTo(.82, .78);
          shape.lineTo(.18, .78);
          shape.close();
        case 3:
          shape.moveTo(.5, .16);
          shape.lineTo(.84, .5);
          shape.lineTo(.5, .84);
          shape.lineTo(.16, .5);
          shape.close();
        case 4:
          shape.addOval(const Rect.fromLTWH(.16, .28, .68, .44));
        case 5:
          shape.addRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(.2, .24, .6, .52),
              const Radius.circular(.16),
            ),
          );
      }
      canvas.drawPath(shape, paint);
      final dots = [
        const Offset(.39, .42),
        const Offset(.61, .42),
        const Offset(.39, .6),
        const Offset(.61, .6),
      ];
      canvas.drawCircle(
        dots[mark.variant],
        .045,
        paint..style = PaintingStyle.fill,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      oldDelegate.mark != mark ||
      oldDelegate.pose != pose ||
      oldDelegate.ink != ink;
}
