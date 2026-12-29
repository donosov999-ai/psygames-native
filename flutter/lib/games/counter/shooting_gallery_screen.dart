import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../diogen/modal_course.dart';
import 'shooting_gallery.dart';
import '../diogen/modal_routes.dart';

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
    final theme = Theme.of(context);
    final total = board.total(_shots);
    final complete = _shots.length == board.size;
    final solved = complete && board.solves(_shots);
    final game = GameShell(
      title: ShootingGalleryScreen.title,
      hud: [courseLevelHud],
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
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => CenteredGameField.list(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            L.t('diogenUiCounterShootingGalleryScreenSelectExactlyOneCellPer'),
          ),
          const SizedBox(height: 10),
          Text(
            '${L.t('runnerCounterTarget')} ${board.target}   ·   ${L.t('runnerCounterSum')} $total',
            style: theme.textTheme.titleMedium,
            key: const Key('gallery-total'),
          ),
          Text('${L.t('label_selected')} ${_shots.length}/${board.size}'),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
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
                        _cell(board, index, number, theme),
                    ],
                  ),
                ),
              );
            },
          ),
          if (complete)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  solved
                      ? L.t(
                          'diogenUiCounterShootingGalleryScreenBestPossibleTotalFound',
                        )
                      : L.t(
                          'diogenUiCounterShootingGalleryScreenTryToGetCloser',
                        ),
                  key: ValueKey(solved ? 'gallery-solved' : 'gallery-improve'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ),
          if (_shots.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => setState(_shots.clear),
                child: Text(L.t('clear')),
              ),
            ),
        ],
      ),
    );
    return courseShell(context, game);
  }

  Widget _cell(ShootingGallery board, int index, int number, ThemeData theme) {
    final selected = _shots.contains(index);
    final enabled = selected || board.canSelect(_shots, index);
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        key: ValueKey('gallery-cell-$index'),
        style: OutlinedButton.styleFrom(
          backgroundColor: selected ? theme.colorScheme.primaryContainer : null,
          foregroundColor: selected
              ? theme.colorScheme.onPrimaryContainer
              : null,
          padding: const EdgeInsets.all(3),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          side: BorderSide(
            color: selected
                ? theme.colorScheme.primary
                : theme.colorScheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        onPressed: enabled
            ? () => editCourseBoard(() {
                if (!_shots.remove(index)) _shots.add(index);
              })
            : null,
        child: FittedBox(fit: BoxFit.scaleDown, child: Text('$number')),
      ),
    );
  }
}
