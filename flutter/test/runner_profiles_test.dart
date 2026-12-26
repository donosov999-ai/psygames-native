import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/catalogue.dart';
import 'package:psygames_flutter/games/runner/runner_hubs.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/profile_order.dart';
import 'package:psygames_flutter/shell/profiles.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Решение Дениса 26.12.2026: 3D-забеги доступны во всех профилях.
void main() {
  final raw = File('assets/profiles.json').readAsStringSync();
  final profiles = [for (final p in (jsonDecode(raw) as Map)['profiles'] as List) (p as Map)['id'] as String];

  setUpAll(() async => L.load('ru'));

  for (final profile in profiles) {
    testWidgets('профиль $profile: в каждом хабе есть игра «3D-забеги»', (tester) async {
      tester.view.physicalSize = const Size(1000, 14000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Profiles.useForTest(Profiles.parse(raw));
      for (final hub in RunnerHub.values.where((h) => runnersOf(h).isNotEmpty)) {
        final hubRoute = '/games/${hub.id}';
        SharedPreferences.setMockInitialValues({
          'language': 'ru',
          'psygames_active_profile': profile,
          // Самый строгий случай: веб сообщил, что профилю в этом хабе не открыто ничего.
          HubScreen.visibleKey: jsonEncode({
            'profile': ProfileOrder.active(profile),
            'hubs': {hubRoute: <String>[]},
          }),
        });
        final state = await SharedState.open();
        expect(state.activeProfile, ProfileOrder.active(profile));
        expect(HybridApp.native, contains(hubRoute));
        await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: HybridApp.native[hubRoute]!(state)));
        final card = find.byKey(ValueKey('hub-card-${runnerListRoute(hub)}'));
        for (var i = 0; i < 40 && card.evaluate().isEmpty; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(card, findsOneWidget, reason: '$profile · $hubRoute');
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  }
}
