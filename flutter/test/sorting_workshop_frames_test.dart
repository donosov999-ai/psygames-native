import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sorting_pilot/boards.dart';
import 'package:psygames_flutter/games/sorting_workshop/registry.dart';

import 'support/spatial_frame_capture.dart';

void main() {
  final output = Platform.environment['PSYGAMES_SORTING_FRAMES'];
  final modes = [
    (
      beforeQueueId,
      beforeQueueRoute,
      'aq-animal-${queueSteps(beforeQueues.first).first}',
    ),
    (
      flipTubesId,
      flipTubesRoute,
      'flip-turn-${-flipTubeSteps(flipTubeBoards.first).first - 1}',
    ),
    (
      traitChainId,
      traitChainRoute,
      'trait-strip-${traitChainSteps(traitChainBoards.first).first}',
    ),
    for (final mode in WorkshopMode.values)
      (
        mode.id,
        mode.route,
        'workshop-action-${mode.levels.first.solve()!.first}',
      ),
  ];

  for (final brightness in Brightness.values) {
    for (final (width, height) in [(402.0, 874.0), (312.0, 680.0)]) {
      for (final (id, route, action) in modes) {
        final folder = '${width.toInt()}x${height.toInt()}-${brightness.name}';
        testWidgets('sorting frames $folder $id', skip: output == null, (
          tester,
        ) async {
          final capture = SpatialFrameCapture(tester, '$output/$folder');
          await capture.prepare();
          tester.view
            ..physicalSize = Size(width, height)
            ..padding = FakeViewPadding(
              top: width == 402 ? 60 : 44,
              bottom: 34,
            );

          await capture.open(route, brightness, autoStart: false);
          await capture.save('$id-setup');
          await capture.tap('sorting-ranked-start');
          await capture.save('$id-before-move');
          if (id == WorkshopMode.neighbors.id) {
            final token = find.byKey(const Key('workshop-neighbor-tile-0'));
            expect(tester.getSize(token).width, greaterThanOrEqualTo(56));
            expect(tester.getSize(token).height, tester.getSize(token).width);
            expect(
              find.byKey(const Key('workshop-action-1')),
              findsOneWidget,
            );
          }
          final undo = find.byKey(const Key('sorting-order-undo'));
          final footer = tester.getCenter(undo);
          await capture.tap(action);
          expect(tester.getCenter(undo), footer, reason: id);
          await capture.save('$id-after-move');
        });
      }
    }
  }
}
