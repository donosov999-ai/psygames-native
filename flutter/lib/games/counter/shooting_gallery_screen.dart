import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../diogen/modal_course.dart';
import 'shooting_gallery.dart';
import '../diogen/modal_routes.dart';
import '../diogen/modal_entry.dart';
import '../spatial_hub/native_lesson.dart';

class ShootingGalleryScreen extends StatefulWidget {
  const ShootingGalleryScreen({super.key});

  static String get title =>
      L.t('diogenUiCounterShootingGalleryScreenShootingGallery');

  static void open(BuildContext context) {
    openDiogenMode(context, 'shooting_gallery');
  }

  @override
  State<ShootingGalleryScreen> createState() => _ShootingGalleryScreenState();
}

class _ShootingGalleryScreenState extends State<ShootingGalleryScreen>
    with DiogenModalCourse<ShootingGalleryScreen> {
  @override
  String get courseId => 'shooting_gallery';

  @override
  int get courseLevelCount => ShootingGallery.stages.length;

  @override
  bool get courseBoardSolved => ShootingGallery.stages[_stage].solves(_shots);

  @override
  void resetCourseBoard(int index) {
    _stage = index;
    _shots.clear();
  }

  var _stage = 0;
  final _shots = <int>{};

  @override
  Widget build(BuildContext context) {
    final board = ShootingGallery.stages[_stage];
    final total = board.total(_shots);
    final complete = _shots.length == board.size;
    final solved = complete && board.solves(_shots);
    final rules = L.t(
      'diogenUiCounterShootingGalleryScreenSelectExactlyOneCellPer',
    );
    final game = GameShell(
      title: ShootingGalleryScreen.title,
      hud: [courseLevelHud],
      onRules: () => showGameRules(
        context,
        title: ShootingGalleryScreen.title,
        ruleText: rules,
      ),
      levelMap: courseReady && coursePersonal,
      playLevel: courseReady && coursePersonal ? pickCourseLevel : null,
      toolbar: courseResult(context),
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: restartCourse,
        ),
      ],
      auxRow: AuxBar(
        children: [
          AuxAction(
            key: const ValueKey('gallery-clear'),
            icon: Icons.backspace_outlined,
            label: L.t('clear'),
            onPressed: _shots.isEmpty || solved
                ? null
                : () => editCourseBoard(_shots.clear),
          ),
        ],
      ),
      onBack: () => Navigator.of(context).pop(),
      field: (context, height) {
        final colors = GamePlaySurface.boardOf(context);
        return CenteredGameField(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: LayoutBuilder(
            builder: (context, bounds) {
              // On short windows keep the board and score together. For a
              // dense board allow scrolling instead of shrinking the targets.
              final width = math.min(
                bounds.maxWidth,
                (height - 111).clamp(board.size * 44.0, 460.0),
              );
              final rim = board.size >= 7 ? 6.0 : 11.0;
              final gap = board.size >= 7 ? 3.0 : 6.0;
              final cell =
                  (width - rim * 2 - (board.size - 1) * gap) / board.size;
              return Center(
                child: SizedBox(
                  width: width,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ScorePanel(
                        target: board.target,
                        total: total,
                        colors: colors,
                        solved: solved,
                      ),
                      const SizedBox(height: 8),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: colors.cellAlt,
                          border: Border.all(color: colors.boardLineStrong),
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(rim),
                          child: GridView.count(
                            crossAxisCount: board.size,
                            mainAxisSpacing: gap,
                            crossAxisSpacing: gap,
                            childAspectRatio: cell / math.max(44, cell),
                            physics: const NeverScrollableScrollPhysics(),
                            padding: EdgeInsets.zero,
                            shrinkWrap: true,
                            children: [
                              for (final (index, number)
                                  in board.values.indexed)
                                _cell(board, index, number, colors, solved),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 9),
                      Text(
                        '${L.t('label_selected')} ${_shots.length}/${board.size}',
                        textAlign: TextAlign.center,
                      ),
                      if (complete)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            L.t(
                              solved
                                  ? 'diogenUiCounterShootingGalleryScreenBestPossibleTotalFound'
                                  : 'diogenUiCounterShootingGalleryScreenTryToGetCloser',
                            ),
                            key: ValueKey(
                              solved ? 'gallery-solved' : 'gallery-improve',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: solved ? colors.correct : colors.onCell,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
    return courseShell(
      context,
      game,
      rule: rules,
      teaching: DiogenModeTeaching(
        preview: _galleryPreview(board: board, shots: Set.of(_shots)),
        lesson: shootingGalleryLesson,
      ),
    );
  }

  Widget _cell(
    ShootingGallery board,
    int index,
    int number,
    GameColors colors,
    bool solved,
  ) {
    final selected = _shots.contains(index);
    final available = selected || board.canSelect(_shots, index);
    final focusColor = solved ? colors.correct : colors.selected;
    final paper = selected
        ? Color.lerp(colors.cell, focusColor, .24)!
        : available
        ? colors.cell
        : Color.lerp(colors.cell, colors.cellAlt, .6)!;
    final rings = selected
        ? focusColor
        : Color.lerp(paper, colors.boardLineStrong, available ? .55 : .23)!;
    final ink = available
        ? colors.onCell
        : Color.lerp(colors.onCell, paper, .28)!;
    return Semantics(
      selected: selected,
      child: TextButton(
        key: ValueKey('gallery-cell-$index'),
        style: TextButton.styleFrom(
          backgroundColor: paper,
          disabledBackgroundColor: paper,
          foregroundColor: ink,
          disabledForegroundColor: ink,
          padding: EdgeInsets.zero,
          minimumSize: Size.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          side: BorderSide(
            color: selected ? focusColor : colors.boardLine,
            width: selected ? 1.8 : 1,
          ),
        ),
        onPressed: available && !solved
            ? () => editCourseBoard(() {
                if (!_shots.remove(index)) _shots.add(index);
              })
            : null,
        child: LayoutBuilder(
          builder: (context, bounds) {
            final edge = bounds.biggest.shortestSide;
            return CustomPaint(
              painter: _TargetRings(rings, paper),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Center(
                    child: Text(
                      '$number',
                      style: TextStyle(
                        fontSize: (edge * .32).clamp(13, 28).toDouble(),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (selected)
                    PositionedDirectional(
                      top: 3,
                      end: 3,
                      child: ExcludeSemantics(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: focusColor,
                            shape: BoxShape.circle,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Icon(
                              Icons.check_rounded,
                              size: (edge * .17).clamp(9, 15).toDouble(),
                              color: colors.onStrong,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TargetRings extends CustomPainter {
  const _TargetRings(this.ink, this.paper);
  final Color ink, paper;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final edge = size.shortestSide;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final scale in [.41, .32]) {
      canvas.drawCircle(center, edge * scale, line..color = ink);
    }
    canvas.drawCircle(
      center,
      edge * .24,
      Paint()..color = Color.lerp(paper, ink, .12)!,
    );
  }

  @override
  bool shouldRepaint(_TargetRings oldDelegate) =>
      ink != oldDelegate.ink || paper != oldDelegate.paper;
}

class _ScorePanel extends StatelessWidget {
  const _ScorePanel({
    required this.target,
    required this.total,
    required this.colors,
    required this.solved,
  });

  final int target, total;
  final GameColors colors;
  final bool solved;

  @override
  Widget build(BuildContext context) {
    Widget metric(String title, int value, {IconData? icon}) => Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            ExcludeSemantics(child: Icon(icon, size: 21, color: colors.onCell)),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.onCell),
                ),
                Text(
                  '$value',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: solved && icon == null
                        ? colors.correct
                        : colors.onCell,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return DecoratedBox(
      key: const Key('gallery-total'),
      decoration: BoxDecoration(
        color: colors.cell,
        border: Border.all(color: colors.boardLine),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
        child: Row(
          children: [
            metric(
              L.t('runnerCounterTarget'),
              target,
              icon: Icons.track_changes,
            ),
            SizedBox(
              height: 34,
              child: VerticalDivider(width: 1, color: colors.boardLine),
            ),
            metric(L.t('runnerCounterSum'), total),
          ],
        ),
      ),
    );
  }
}

NativeSpatialLesson shootingGalleryLesson() {
  final board = ShootingGallery.stages.first;
  return NativeSpatialLesson([
    (
      explanation: L.t('diogenTeachGallerySelect'),
      field: (_, _) => _galleryPreview(
        board: board,
        shots: const {1},
        focus: 1,
        showTotal: true,
      ),
    ),
    (
      explanation: L.t('diogenTeachGalleryConflict'),
      field: (_, _) => _galleryPreview(
        board: board,
        shots: const {1},
        focus: 2,
        rejected: true,
        showTotal: true,
      ),
    ),
    (
      explanation: L.t('diogenTeachGalleryAdd'),
      field: (_, _) => _galleryPreview(
        board: board,
        shots: const {1, 6},
        focus: 6,
        showTotal: true,
      ),
    ),
  ]);
}

Widget _galleryPreview({
  required ShootingGallery board,
  required Set<int> shots,
  int? focus,
  bool rejected = false,
  bool showTotal = false,
}) => Center(
  child: FittedBox(
    fit: BoxFit.scaleDown,
    child: SizedBox(
      width: 300,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _GalleryBoard(
            board: board,
            shots: shots,
            focus: focus,
            rejected: rejected,
          ),
          if (showTotal)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '${L.t('runnerCounterSum')} ${board.total(shots)} / ${board.target}',
                key: const Key('gallery-example-total'),
              ),
            ),
        ],
      ),
    ),
  ),
);

class _GalleryBoard extends StatelessWidget {
  const _GalleryBoard({
    required this.board,
    required this.shots,
    this.focus,
    this.rejected = false,
  });

  final ShootingGallery board;
  final Set<int> shots;
  final int? focus;
  final bool rejected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final theme = Theme.of(context);
      final colors = GamePlaySurface.boardOf(context);
      final width = math.min(490.0, constraints.maxWidth);
      final cellWidth = (width - (board.size - 1) * 3) / board.size;
      return Align(
        child: SizedBox(
          width: width,
          child: GridView.count(
            crossAxisCount: board.size,
            mainAxisSpacing: 3,
            crossAxisSpacing: 3,
            childAspectRatio: cellWidth / math.max(44, cellWidth),
            physics: const NeverScrollableScrollPhysics(),
            shrinkWrap: true,
            children: [
              for (final (index, number) in board.values.indexed)
                _cell(index, number, theme, colors),
            ],
          ),
        ),
      );
    },
  );

  Widget _cell(int index, int number, ThemeData theme, GameColors colors) {
    final selected = shots.contains(index);
    final highlight = index == focus;
    final struck = highlight && rejected;
    final ring = struck
        ? colors.wrong
        : highlight || selected
        ? colors.selected
        : colors.boardLineStrong;
    final paper = struck
        ? colors.wrongFill
        : selected
        ? Color.lerp(colors.cell, colors.selected, .24)!
        : colors.cell;
    return DecoratedBox(
      key: ValueKey('gallery-example-cell-$index'),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: highlight || selected ? ring : colors.boardLine,
          width: highlight ? 2.5 : 1,
        ),
      ),
      child: CustomPaint(
        painter: _TargetRings(ring.withValues(alpha: .72), paper),
        child: Center(
          child: Text(
            '$number',
            style: theme.textTheme.titleMedium?.copyWith(
              color: struck ? colors.wrongInk : colors.onCell,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}
