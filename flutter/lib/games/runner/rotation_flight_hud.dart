import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../mental_rotation/geometry.dart' show Shape;
import '../mental_rotation/painters.dart';
import '../mental_rotation/rotation.dart';
import '../mental_rotation/surface.dart' show stillUnit;

class RotationFlightHud extends StatelessWidget {
  const RotationFlightHud({super.key, required this.task});
  final RotationTask task;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final side = (bounds.maxWidth / 4 - 10).clamp(30.0, 72.0);
      final shapes = [
        task.base,
        for (final option in task.options) option.shape,
      ];
      final unit = stillUnit(shapes, side, margin: 3);
      Widget tile(Shape shape, String caption, bool reference, int index) =>
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: reference
                      ? const Color(0xff344c6e)
                      : const Color(0xff243756),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: reference
                        ? const Color(0xffe9c980)
                        : const Color(0xff49617c),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: CustomPaint(
                        key: ValueKey('rotation-figure-$index'),
                        size: Size.square(side),
                        painter: ShapePainter(shape, unit: unit),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        caption,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
      return Column(
        key: const Key('rotation-flight-task'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            L.t('runnerRotationMatch'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              tile(task.base, L.t('runnerRotationReference'), true, -1),
              for (final (index, option) in task.options.indexed)
                tile(
                  option.shape,
                  String.fromCharCode(65 + index),
                  false,
                  index,
                ),
            ],
          ),
        ],
      );
    },
  );
}
