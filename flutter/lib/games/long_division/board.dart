import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import 'model.dart';

class LongDivisionBoard extends StatelessWidget {
  const LongDivisionBoard({
    super.key,
    required this.deal,
    this.values = const {},
    this.selected,
    this.onSelect,
  });

  final LongDivisionDeal deal;
  final Map<String, int> values;
  final String? selected;
  final ValueChanged<String>? onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final boundary = deal.dividend.length;
    final width =
        boundary + math.max(deal.divisor.length, deal.quotient.length);
    final height = deal.steps.length * 2 + 1;
    return LayoutBuilder(
      builder: (_, bounds) {
        final step = math.min(
          bounds.maxWidth / width,
          bounds.maxHeight / height,
        );
        Widget word(
          String text,
          int firstColumn,
          int row,
          String label, {
          bool subtract = false,
        }) => Positioned(
          left: firstColumn * step,
          top: row * step,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: subtract
                  ? Border(bottom: BorderSide(color: colors.boardLineStrong))
                  : null,
            ),
            child: Row(
              textDirection: TextDirection.ltr,
              children: [
                for (var i = 0; i < text.length; i++)
                  SizedBox.square(
                    dimension: step,
                    child: Padding(
                      padding: const EdgeInsets.all(1),
                      child: Material(
                        color: selected == text[i]
                            ? Color.lerp(colors.cell, colors.selected, .32)!
                            : colors.cell,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                          side: BorderSide(color: colors.boardLine),
                        ),
                        child: InkWell(
                          key: ValueKey('long-division-$label-$i'),
                          onTap: onSelect == null
                              ? null
                              : () => onSelect!(text[i]),
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (values[text[i]] != null)
                                    Text(
                                      '${values[text[i]]}',
                                      style: TextStyle(
                                        color: colors.onCell,
                                        fontSize: step * .48,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  Text(
                                    text[i],
                                    style: TextStyle(
                                      color: colors.onCell,
                                      fontSize:
                                          step *
                                          (values[text[i]] != null ? .28 : .54),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );

        return Center(
          child: SizedBox(
            width: width * step,
            height: height * step,
            child: Stack(
              children: [
                word(deal.dividend, 0, 0, 'dividend'),
                word(deal.divisor, boundary, 0, 'divisor', subtract: true),
                word(deal.quotient, boundary, 1, 'quotient'),
                Positioned(
                  left: boundary * step - .5,
                  top: 0,
                  width: 1,
                  height: step * 2,
                  child: ColoredBox(color: colors.boardLineStrong),
                ),
                for (var i = 0; i < deal.steps.length; i++) ...[
                  if (i != 0)
                    word(
                      deal.steps[i].partial,
                      deal.steps[i].endColumn +
                          1 -
                          deal.steps[i].partial.length,
                      2 * i,
                      'partial-$i',
                    ),
                  word(
                    deal.steps[i].product,
                    deal.steps[i].endColumn + 1 - deal.steps[i].product.length,
                    2 * i + 1,
                    'product-$i',
                    subtract: true,
                  ),
                ],
                word(
                  deal.remainder,
                  boundary - deal.remainder.length,
                  height - 1,
                  'remainder',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
