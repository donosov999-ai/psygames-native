import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../cake_place/model.dart' as place;
import '../cake_sort/board.dart';
import 'culinary_roads.dart';

class CulinaryRoadHud extends StatelessWidget {
  const CulinaryRoadHud({
    super.key,
    required this.ink,
    required this.updated,
    this.sort,
    this.placeRoad,
  }) : assert((sort == null) != (placeRoad == null));

  final Color ink;
  final ValueChanged<VoidCallback> updated;
  final SliceSortRoad? sort;
  final CakePlaceRoad? placeRoad;

  Widget _text(String text, {String? id}) => Text(
    text,
    key: id == null ? null : ValueKey(id),
    textAlign: TextAlign.center,
    style: TextStyle(color: ink, fontWeight: FontWeight.w700),
  );

  Widget _action(String id, String label, VoidCallback? callback) => TextButton(
    key: ValueKey(id),
    onPressed: callback == null ? null : () => updated(callback),
    style: TextButton.styleFrom(foregroundColor: ink),
    child: Text(label),
  );

  Widget _dish({
    required String id,
    required List<int> plate,
    required CakeSkin skin,
    required int dish,
    required String label,
    required double size,
    required bool selected,
    bool legal = false,
    bool blocked = false,
    VoidCallback? onTap,
  }) => Semantics(
    button: onTap != null,
    selected: selected,
    child: GestureDetector(
      key: ValueKey(id),
      behavior: HitTestBehavior.opaque,
      onTap: onTap == null ? null : () => updated(onTap),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected
                    ? const Color(0xffffd27b)
                    : legal
                    ? const Color(0xff8fe2bd)
                    : Colors.white24,
                width: selected ? 2.5 : 1,
              ),
            ),
            child: blocked
                ? SizedBox.square(
                    dimension: size,
                    child: Icon(Icons.block, color: ink, size: size / 2),
                  )
                : CakePlateView(
                    plate: plate,
                    size: size,
                    skin: skin,
                    dish: dish,
                  ),
          ),
          _text(label),
        ],
      ),
    ),
  );

  Widget _sortHud(SliceSortRoad run, double width) {
    final cargo = run.carriedType;
    final source = run.sourcePlate;
    if (run.aimedGate case final lane? when cargo != null) {
      return _dish(
        id: 'runner-slice-transit',
        plate: [cargo],
        skin: run.skin,
        dish: source ?? 0,
        label: '${(source ?? 0) + 1} → ${lane + 1}',
        size: 46,
        selected: true,
      );
    }
    final size = min(60.0, (width - 16) / run.board.length);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _text(
          !run.board.hasAnyMove
              ? L.t('runnerCulinaryStuck')
              : switch ((source, cargo)) {
                  (null, _) => L.t('runnerSliceSelectPlate'),
                  (_, null) => L.t('runnerSliceSelectType'),
                  _ => L.t('runnerSliceDeliver'),
                },
          id: 'runner-slice-instruction',
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          textDirection: TextDirection.ltr,
          children: [
            for (final (i, plate) in run.board.plates.indexed)
              _dish(
                id: 'runner-slice-plate-$i',
                plate: plate,
                skin: run.skin,
                dish: i,
                label: '${i + 1}',
                size: size,
                selected: source == i,
                legal: run.canDeliver(i),
                onTap: !run.canEdit || plate.isEmpty
                    ? null
                    : () => run.selectPlate(i),
              ),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (source != null)
              for (final type in run.board.typesIn(source))
                _dish(
                  id: 'runner-slice-type-$type',
                  plate: [type],
                  skin: run.skin,
                  dish: source,
                  label: '${type + 1}',
                  size: 34,
                  selected: cargo == type,
                  onTap: run.canEdit ? () => run.carryType(type) : null,
                ),
            _action(
              'runner-slice-undo',
              L.t('btn_undo'),
              run.canUndo ? run.undoMove : null,
            ),
          ],
        ),
      ],
    );
  }

  Widget _placeHud(CakePlaceRoad run, double width) {
    final current = run.shown;
    if (run.aimedGate case final lane? when run.cargo != null) {
      return _dish(
        id: 'runner-place-transit',
        plate: run.cargo!,
        skin: CakeSkin.cake,
        dish: run.handSlot ?? 0,
        label: run.gates[lane],
        size: 50,
        selected: true,
      );
    }
    final cell = min(50.0, (width - 32) / run.level.cols);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _text(
          run.animating
              ? L.t('runnerPlaceGather')
              : run.game.lost
              ? L.t('cakePlaceFull')
              : L.t('runnerPlaceAddress'),
          id: 'runner-place-instruction',
        ),
        for (var r = 0; r < run.level.rows; r++)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            textDirection: TextDirection.ltr,
            children: [
              for (var c = 0; c < run.level.cols; c++)
                _dish(
                  id: 'runner-place-cell-${r * run.level.cols + c}',
                  plate: current.table[r * run.level.cols + c],
                  skin: CakeSkin.cake,
                  dish: r * run.level.cols + c,
                  label: run.cellLabel(r * run.level.cols + c),
                  size: cell,
                  selected: r == run.row,
                  legal: r == run.row && run.canDeliver(c),
                  blocked: run.level.blocked.contains(r * run.level.cols + c),
                  onTap: run.canEdit && !run.animating && !run.game.lost
                      ? () => run.selectRow(r)
                      : null,
                ),
            ],
          ),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (var slot = 0; slot < place.handSize; slot++)
              if (current.handPlate(slot) case final plate?)
                _dish(
                  id: 'runner-place-hand-$slot',
                  plate: plate,
                  skin: CakeSkin.cake,
                  dish: slot,
                  label: '${slot + 1}',
                  size: 41,
                  selected: run.handSlot == slot,
                  onTap: run.canEdit && !run.animating && !run.game.lost
                      ? () => run.selectHand(slot)
                      : null,
                ),
            _action(
              'runner-place-undo',
              L.t('btn_undo'),
              run.canUndo ? run.undoMove : null,
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, bounds) => switch (sort) {
      final run? => _sortHud(run, bounds.maxWidth),
      _ => _placeHud(placeRoad!, bounds.maxWidth),
    },
  );
}
