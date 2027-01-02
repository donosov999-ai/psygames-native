import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/object_tracker/circle.dart';

/// Игра в «Трекер» нажатиями: круги берутся тем же раздатчиком, что у экрана.
final trackerSelecting = find.byKey(const Key('tracker-line-selection'));

/// Ждём конца движения: первый круг пускает кнопка, остальные едут сами.
Future<void> watchTracker(WidgetTester t) async {
  final go = find.byKey(const Key('поехали'));
  if (go.evaluate().isNotEmpty) {
    await t.tap(go);
    await t.pump();
  }
  for (var i = 0; i < 1200 && trackerSelecting.evaluate().isEmpty; i++) {
    await t.pump(const Duration(milliseconds: 16));
  }
  expect(trackerSelecting, findsOneWidget, reason: 'после движения просят отметить');
}

List<int> trackerPicks(TrackerCircle c, {required bool right}) {
  final want = c.answer.targetIds.toSet();
  final all = c.round.initialWorld.objects;
  final ids = [for (var i = 0; i < all.length; i++) if (want.contains(all[i].id) == right) i];
  return ids.take(c.answer.targetCount).toList();
}

/// Весь уровень одинаково: два круга взяты или два потеряны.
Future<void> playTracker(WidgetTester t, {required int level, required bool passed, String? seed,
    TrackerLayout layout = TrackerLayout.free}) async {
  for (var k = 0; k < trackerCirclesToWin; k++) {
    await watchTracker(t);
    final c = TrackerCircle.deal(seed ?? 'object-tracker-$level', level, k, layout: layout);
    for (final i in trackerPicks(c, right: passed)) {
      await t.tap(find.byKey(Key('шарик$i')));
      await t.pump();
    }
    if (k + 1 < trackerCirclesToWin) await t.pump(const Duration(milliseconds: 1250));
  }
}
