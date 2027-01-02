import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sorting_pilot/boards.dart';
import 'package:psygames_flutter/games/sorting_workshop/registry.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'psygames_active_profile': 'free'});
    await L.load('ru');
    GamePreset.set(const {});
  });

  for (final (lead, route, title) in [
    ('/games/kids-sort', beforeQueueRoute, () => 'Кто раньше?'),
    ('/games/goods-sort', flipTubesRoute, () => 'Перевёртыши'),
    ('/games/kids-sort', traitChainRoute, () => 'Цепочка по признаку'),
    for (final mode in WorkshopMode.values)
      (
        mode.parent == goodsRoute || mode.parent == ballsRoute
            ? '/games/goods-sort'
            : '/games/kids-sort',
        mode.route,
        () => L.t(mode.titleKey),
      ),
  ]) {
    testWidgets('из семьи открывается $route с отдельной картой', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = await SharedState.open();
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(navigatorKey: nav, home: const SizedBox()),
      );
      final hub = HybridApp.native['/games/sorting-hub']!;
      final result = nav.currentState!.push<HubCardTap>(
        MaterialPageRoute(builder: (_) => hub(state)),
      );
      await tester.pumpAndSettle();
      final card = find.byKey(ValueKey('hub-card-$lead'));
      await tester.ensureVisible(card);
      await tester.tap(card);
      await tester.pumpAndSettle();
      final picker = tester.widget<HubModePicker>(find.byType(HubModePicker));
      expect(
        picker.options.singleWhere((option) => option.route == route).name,
        title(),
      );
      final choice = find.byKey(ValueKey('hub-mode-$route'));
      final list = find
          .descendant(
            of: find.byKey(const Key('hub-family-setup-scroll')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(choice, 180, scrollable: list);
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      await tester.tap(choice.hitTestable());
      await tester.pumpAndSettle();
      final trail = find.byKey(ValueKey('hub-family-trail-$route'));
      await tester.scrollUntilVisible(trail, -180, scrollable: list);
      expect(trail, findsOneWidget);
      await tester.tap(find.byKey(const Key('hub-mode-play')));
      await tester.pumpAndSettle();
      final picked = (await result)!;
      expect(picked.route, route);
      expect(picked.launchParams['auto'], '1');
      expect(HybridApp.routeOf(route), route);
    });
  }
}
