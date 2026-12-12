import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/mental_rotation/fixed_task.dart';
import 'package:psygames_flutter/games/mental_rotation/geometry.dart';
import 'package:psygames_flutter/games/mental_rotation/occlusion.dart';
import 'package:psygames_flutter/games/mental_rotation/prism_net.dart';
import 'package:psygames_flutter/games/mental_rotation/rotation.dart';
import 'package:psygames_flutter/games/mental_rotation/task.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'every published level builds with an answer and the intended mechanic',
    () async {
      final catalog = await FixedRotationTask.load();
      final count = <TaskKind, int>{};
      final faces = <int>[];
      final cubes = <int>[];
      for (final item in catalog.values) {
        final task = item.build();
        count.update(task.kind, (n) => n + 1, ifAbsent: () => 1);
        expect(task.kind, item.kind, reason: item.id);
        expect(task.correctIdx, greaterThanOrEqualTo(0), reason: item.id);
        if (task is RotationTask) {
          expect(task.base.length, item.cubeCount, reason: item.id);
          expect(
            task.options.indexWhere((option) => option.isMatch),
            task.correctIdx,
          );
          expect(
            task.options
                .where((option) => isValidRotation(task.base, option.shape))
                .length,
            1,
          );
          expect(
            task.options
                .map((option) => visibleSignature(option.shape))
                .toSet()
                .length,
            task.options.length,
            reason: item.id,
          );
          expect(
            sameShape(task.options[task.correctIdx].shape, task.base),
            isFalse,
            reason: item.id,
          );
          cubes.add(task.base.length);
        }
        if (task is PrismNetTask) {
          faces.add(task.faceCount);
          final legal = legalPrismViews(task.top, task.bottom, task.band);
          final shown = task.options
              .map((option) => prismViewKey(option.cap, option.band))
              .toList();
          expect(shown.toSet().length, shown.length, reason: item.id);
          expect(shown.where(legal.contains).toList(), [
            shown[task.correctIdx],
          ], reason: item.id);
          expect(
            {task.top, task.bottom, ...task.band}.length,
            task.faceCount,
            reason: item.id,
          );
        }
      }
      expect(count.length, TaskKind.values.length);
      expect(count[TaskKind.rotation], 51);
      expect(
        count.entries
            .where((e) => e.key != TaskKind.rotation)
            .map((e) => e.value),
        everyElement(20),
      );
      expect(cubes.first, 3);
      expect(cubes.last, 13);
      expect(cubes, orderedEquals([...cubes]..sort()));
      expect(
        faces,
        orderedEquals([for (var n = 7; n <= 10; n++) ...List.filled(4, n)]),
      );
    },
  );
}
