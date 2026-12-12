import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/targets/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final size in [const Size(320, 568), const Size(390, 844)]) {
    testWidgets('L30 grid fits and renders 81 symbols at $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({'psygames_targets_level_nzt48': '30'});
      final state = await SharedState.open();
      await L.load('ru');
      await tester.pumpWidget(MaterialApp(home: TargetsScreen(state: state, rnd: Random(17))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'setup');
      expect(tester.widget<Text>(find.byKey(const Key('targets-rule-setup'))).data,
          L.t('targetsGridFieldHint'));
      await tester.tap(find.text(L.t('start')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull, reason: 'playing');
      final grid = find.byKey(const Key('targets-grid-9'));
      expect(grid, findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('targets-rule-play'))).data,
          L.t('targetsGridFieldHint'));
      expect(find.byType(TargetsShape), findsNWidgets(81));
      final bounds = tester.getRect(grid);
      for (final element in find.byType(TargetsShape).evaluate()) {
        final rect = tester.getRect(find.byElementPredicate((e) => e == element));
        expect(bounds.contains(rect.topLeft), isTrue);
        expect(rect.right, lessThanOrEqualTo(bounds.right + .01));
        expect(rect.bottom, lessThanOrEqualTo(bounds.bottom + .01));
      }
      expect(tester.takeException(), isNull);
    });
  }
}
