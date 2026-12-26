import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../find_differences/model.dart' as fd;
import '../find_differences/screen.dart' show findDifferenceSprites;
import '../kids_find/screen.dart' show FindItemPainter;
import '../monster_traits/model.dart' show Trait;
import '../monster_traits/screen.dart' show MonsterPainter, traitLabel;
import '../set_game/screen.dart' show SetCardPainter;
import 'monster_trait_road.dart';
import 'proofreading_road.dart';
import 'proofreading_road_hud.dart';
import 'queens_placement_road.dart';
import 'queens_placement_road_hud.dart';
import 'search_board_roads.dart';
import 'set_search_road.dart';
import 'submarines_road.dart';
import 'submarines_road_hud.dart';

const runnerSetFeatureKeys = [
  'runnerSetFeature_circle',
  'runnerSetFeature_square',
  'runnerSetFeature_triangle',
  'runnerSetFeature_solid',
  'runnerSetFeature_striped',
  'runnerSetFeature_open',
  'runnerSetFeature_red',
  'runnerSetFeature_green',
  'runnerSetFeature_purple',
];

class SearchBoardHud extends StatelessWidget {
  const SearchBoardHud({
    super.key,
    required this.run,
    required this.ink,
    required this.updated,
  });

  final SearchBoardRoad run;
  final Color ink;
  final ValueChanged<VoidCallback> updated;

  Widget _label(String text, {String? id, double size = 13}) => Text(
    text,
    key: id == null ? null : ValueKey(id),
    textAlign: TextAlign.center,
    style: TextStyle(color: ink, fontWeight: FontWeight.w700, fontSize: size),
  );

  Widget _letterRow(double width) => SizedBox(
    width: width,
    child: Row(
      textDirection: TextDirection.ltr,
      children: [
        for (var c = 0; c < run.columnCount; c++)
          Expanded(child: _label(String.fromCharCode(65 + c), size: 12)),
      ],
    ),
  );

  Widget _odd(OddFindRoad road, double width) {
    final boardWidth = math.min(210.0, width);
    final side = boardWidth / road.columnCount;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _label(
          '${L.t('round')}: ${math.min(road.score + 1, road.possible)}/'
          '${road.possible} · ${L.t('errors')}: ${road.errors}',
          id: 'runner-odd-stats',
        ),
        _letterRow(boardWidth),
        for (var row = 0; row < road.rowCount; row++)
          GestureDetector(
            key: ValueKey('runner-odd-row-$row'),
            behavior: HitTestBehavior.opaque,
            onTap: !road.canEdit || road.reviewing
                ? null
                : () => updated(() => road.selectRow(row)),
            child: Row(
              textDirection: TextDirection.ltr,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var col = 0; col < road.columnCount; col++)
                  Container(
                    width: side,
                    height: side * .79,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: road.selectedRow == row
                          ? const Color(0xffd7e6f7)
                          : const Color(0xffedf2fa),
                      border: Border.all(
                        color: road.wrongAt == road.cellAt(row, col)
                            ? const Color(0xffc3444d)
                            : road.reviewing &&
                                  road.matchesCell(road.cellAt(row, col))
                            ? const Color(0xff257b4e)
                            : const Color(0xffbecad9),
                        width:
                            road.wrongAt == road.cellAt(row, col) ||
                                (road.reviewing &&
                                    road.matchesCell(road.cellAt(row, col)))
                            ? 2.5
                            : 1,
                      ),
                    ),
                    child: CustomPaint(
                      size: Size.square(side * .75),
                      painter: FindItemPainter(
                        road.board.items[road.cellAt(row, col)],
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _scene(DifferencesRoad road, double width, {required bool original}) {
    final ratio = width / DifferencesRoad.width;
    final bandHeight = DifferencesRoad.height / road.rowCount * ratio;
    final List<fd.Shape> art = original ? road.original : road.comparison;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _letterRow(width),
        Container(
          width: width,
          height: DifferencesRoad.height * ratio,
          decoration: BoxDecoration(
            color: const Color(0xffdfe8f3),
            borderRadius: BorderRadius.circular(8),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              for (var row = 0; row < road.rowCount; row++)
                Positioned(
                  left: 0,
                  right: 0,
                  top: row * bandHeight,
                  height: bandHeight,
                  child: GestureDetector(
                    key: original ? null : ValueKey('runner-diff-row-$row'),
                    behavior: HitTestBehavior.opaque,
                    onTap: original || !road.canEdit || road.reviewing
                        ? null
                        : () => updated(() => road.selectRow(row)),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: row == road.selectedRow
                            ? const Color(0xffbecfec)
                            : null,
                        border: const Border(
                          bottom: BorderSide(color: Color(0xffb9c8dc)),
                        ),
                      ),
                    ),
                  ),
                ),
              for (final (i, shape) in art.indexed)
                Positioned(
                  left: (shape.x - shape.size / 2) * ratio,
                  top: (shape.y - shape.size / 2) * ratio,
                  child: IgnorePointer(
                    child: Container(
                      width: shape.size * ratio,
                      height: shape.size * ratio,
                      decoration:
                          !original &&
                              (road.found.contains(i) || road.wrongAt == i)
                          ? BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: road.wrongAt == i
                                    ? const Color(0xffc14453)
                                    : const Color(0xff2c9365),
                                width: 2,
                              ),
                            )
                          : null,
                      child: Transform.rotate(
                        angle: shape.rot * math.pi / 180,
                        child: Icon(
                          findDifferenceSprites[shape.sprite],
                          size: shape.size * .8 * ratio,
                          color: const Color(0xff38527d),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _differences(DifferencesRoad road, double width) {
    final panelWidth = math.min(236.0, (width - 8) / 2);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _label(
          '${L.t('round')}: ${road.round}/${road.possible} · '
          '${L.t('label_found')}: ${road.found.length}/${road.params.diffCount} · '
          '${road.remaining.ceil()} ${L.t('secShort')}',
          id: 'runner-diff-stats',
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          textDirection: TextDirection.ltr,
          children: [
            _scene(road, panelWidth, original: true),
            const SizedBox(width: 8),
            _scene(road, panelWidth, original: false),
          ],
        ),
      ],
    );
  }

  Widget _set(SetSearchRoad road, double width) {
    final boardWidth = math.min(width, 260.0);
    final cellWidth = boardWidth / road.columnCount;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _label(
          L.f('runnerSetProgress', {
            'r': '${road.round}',
            'n': '${road.possible}',
            'p': '${road.picked.length}',
            'e': '${road.errors}',
          }),
          id: 'runner-set-progress',
        ),
        _letterRow(boardWidth),
        for (var row = 0; row < road.rowCount; row++)
          GestureDetector(
            key: ValueKey('runner-set-row-$row'),
            behavior: HitTestBehavior.opaque,
            onTap: road.canEdit && !road.reviewing
                ? () => updated(() => road.selectRow(row))
                : null,
            child: Row(
              textDirection: TextDirection.ltr,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var column = 0; column < road.columnCount; column++)
                  SizedBox(
                    key: ValueKey(
                      'runner-set-card-${road.cellAt(row, column)}',
                    ),
                    width: cellWidth,
                    height: 52,
                    child: _setCard(road, row, column),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _setCard(SetSearchRoad road, int row, int column) {
    final id = road.cellAt(row, column);
    final picked = road.picked.contains(id);
    final active = road.selectedRow == row;
    final card = road.table[id];
    return Semantics(
      label:
          '${road.cellName(row, column)}. ${L.f('runnerSetCard', {'n': '${card.count}', 's': L.t('runnerSetFeature_${card.shape}'), 'c': L.t('runnerSetFeature_${card.color}'), 'f': L.t('runnerSetFeature_${card.fill}')})}',
      selected: picked,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(
              color: picked
                  ? switch (road.lastRight) {
                      true => const Color(0xff278057),
                      false => const Color(0xffa93952),
                      null => const Color(0xffb68629),
                    }
                  : active
                  ? const Color(0xff7893c3)
                  : const Color(0xffbbc8da),
              width: picked ? 2.5 : 1,
            ),
            color: active ? const Color(0xffd9e7fa) : const Color(0xfff5f6fb),
            borderRadius: BorderRadius.circular(7),
          ),
          child: CustomPaint(painter: SetCardPainter(card)),
        ),
      ),
    );
  }

  Widget _traits(MonsterTraitRoad road, double width) {
    final side = math.min(width / road.columnCount, 69.0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _label(
          '${L.t('mtFind')} ${traitLabel(road.deal.trait, road.deal.value)}',
          id: 'runner-traits-target',
          size: 15,
        ),
        _letterRow(side * road.columnCount),
        for (var row = 0; row < road.rowCount; row++)
          GestureDetector(
            key: ValueKey('runner-traits-row-$row'),
            behavior: HitTestBehavior.opaque,
            onTap: road.canEdit
                ? () => updated(() => road.selectRow(row))
                : null,
            child: Row(
              textDirection: TextDirection.ltr,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var col = 0; col < road.columnCount; col++)
                  _monsterCell(road, row, col, side),
              ],
            ),
          ),
        if (road.selected.isNotEmpty)
          TextButton(
            key: const ValueKey('runner-traits-clear'),
            style: TextButton.styleFrom(foregroundColor: ink),
            onPressed: road.canEdit ? () => updated(road.clearMarks) : null,
            child: Text(L.t('mtClear')),
          ),
      ],
    );
  }

  Widget _monsterCell(MonsterTraitRoad road, int row, int col, double side) {
    final id = road.cellAt(row, col);
    final m = road.deal.cards[id];
    final picked = road.selected.contains(id);
    return Semantics(
      key: ValueKey('runner-traits-card-$id'),
      label: [
        road.cellName(row, col),
        traitLabel(Trait.color, m.color),
        traitLabel(Trait.body, m.body),
        traitLabel(Trait.eyes, m.eyes),
      ].join(' · '),
      selected: picked,
      child: Container(
        margin: const EdgeInsets.all(2),
        width: side - 4,
        height: side - 4,
        decoration: BoxDecoration(
          color: road.selectedRow == row
              ? const Color(0xffd6e7fa)
              : const Color(0xffeceffa),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            width: picked ? 3 : 1,
            color: picked ? const Color(0xff9f7022) : const Color(0xffbdc8dd),
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: const EdgeInsets.all(4),
              child: CustomPaint(painter: MonsterPainter(m)),
            ),
            if (picked)
              const Align(
                alignment: Alignment.topRight,
                child: Icon(
                  Icons.check_circle,
                  color: Color(0xff52637b),
                  size: 16,
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => switch (run) {
      final OddFindRoad road => _odd(road, box.maxWidth),
      final DifferencesRoad road => _differences(road, box.maxWidth),
      final SetSearchRoad road => _set(road, box.maxWidth),
      final MonsterTraitRoad road => _traits(road, box.maxWidth),
      final ProofreadingRoad road => ProofreadingRoadHud(
        run: road,
        ink: ink,
        updated: updated,
      ),
      final SubmarinesRoad road => SubmarinesRoadHud(
        run: road,
        ink: ink,
        updated: updated,
      ),
      final QueensPlacementRoad road => QueensPlacementRoadHud(
        run: road,
        ink: ink,
        updated: updated,
      ),
      _ => const SizedBox.shrink(),
    },
  );
}
