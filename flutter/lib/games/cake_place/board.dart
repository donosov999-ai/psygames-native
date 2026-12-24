import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../cake_sort/board.dart';
import 'model.dart';

const double _gap = 6;

/// Сторона клетки стола и тарелки в руке: стол и ряд руки вместе влезают в поле.
({double cell, double hand}) placeSizes(double width, double height, int cols, int rows) {
  final byWidth = (width - _gap * (cols + 1)) / cols;
  // Рука — ещё один ряд той же высоты плюс отступ между ней и столом.
  final byHeight = (height - _gap * (rows + 4)) / (rows + 1);
  final cell = math.max(0.0, math.min(116.0, math.min(byWidth, byHeight)));
  return (cell: cell, hand: math.max(0.0, math.min(cell, (width - _gap * 6) / handSize)));
}

/// Стол «Расстановки» и рука под ним. Ставят перетаскиванием или двумя тапами.
class PlaceTable extends StatelessWidget {
  const PlaceTable({
    super.key,
    required this.game,
    required this.height,
    required this.selected,
    this.onSelect,
    this.onPlace,
  });

  final PlaceGame game;
  final double height;

  /// Какая тарелка руки выбрана.
  final int? selected;
  final void Function(int slot)? onSelect;
  final void Function(int slot, int cell)? onPlace;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final level = game.level;
        final size = placeSizes(c.maxWidth, height, level.cols, level.rows);
        return SizedBox(
          width: c.maxWidth,
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var r = 0; r < level.rows; r++)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var k = 0; k < level.cols; k++)
                      Padding(
                        padding: const EdgeInsets.all(_gap / 2),
                        child: _cell(context, r * level.cols + k, size.cell),
                      ),
                  ],
                ),
              const SizedBox(height: _gap * 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var s = 0; s < handSize; s++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: _gap),
                      child: _handPlate(context, s, size.hand),
                    ),
                ],
              ),
            ],
          ),
        );
      });

  Widget _cell(BuildContext context, int cell, double size) {
    final scheme = Theme.of(context).colorScheme;
    final key = ValueKey('place-cell-$cell');
    if (game.level.blocked.contains(cell)) {
      return SizedBox(
        key: key,
        width: size,
        height: size,
        child: Icon(Icons.block, size: size * 0.4, color: scheme.outline),
      );
    }
    final plate = game.table[cell];
    Widget view(bool aimed) => AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: plate.isEmpty ? scheme.surfaceContainerHighest.withValues(alpha: 0.55) : null,
            border: plate.isEmpty || aimed
                ? Border.all(color: aimed ? scheme.primary : scheme.outline, width: aimed ? 3 : 1.5)
                : null,
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
            child: plate.isEmpty
                ? const SizedBox.shrink()
                : CakePlateView(
                    key: ValueKey(plate.join(',')),
                    plate: plate, size: size, skin: CakeSkin.cake, dish: cell,
                  ),
          ),
        );
    final place = onPlace;
    if (place == null) return KeyedSubtree(key: key, child: view(false));
    return DragTarget<int>(
      key: key,
      onWillAcceptWithDetails: (d) => game.canPlace(d.data, cell),
      onAcceptWithDetails: (d) => place(d.data, cell),
      builder: (context, over, _) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: selected == null ? null : () => place(selected!, cell),
        child: view(over.isNotEmpty),
      ),
    );
  }

  Widget _handPlate(BuildContext context, int slot, double size) {
    final key = ValueKey('place-hand-$slot');
    final plate = game.handPlate(slot);
    if (plate == null) return SizedBox(key: key, width: size, height: size);
    final picked = selected == slot;
    final view = CakePlateView(plate: plate, size: size, skin: CakeSkin.cake, dish: game.hand[slot]!);
    final framed = Container(
      width: size,
      height: size,
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        border: picked ? Border.all(color: Theme.of(context).colorScheme.primary, width: 4) : null,
      ),
      child: view,
    );
    final select = onSelect;
    if (select == null) return KeyedSubtree(key: key, child: framed);
    return Semantics(
      button: true,
      selected: picked,
      label: '${L.t('cakePlacePlate')} ${slot + 1}',
      child: GestureDetector(
        key: key,
        onTap: () => select(slot),
        child: Draggable<int>(
          data: slot,
          dragAnchorStrategy: pointerDragAnchorStrategy,
          feedback: Transform.translate(offset: Offset(-size / 2, -size / 2), child: view),
          childWhenDragging: Opacity(opacity: 0.3, child: framed),
          child: framed,
        ),
      ),
    );
  }
}
