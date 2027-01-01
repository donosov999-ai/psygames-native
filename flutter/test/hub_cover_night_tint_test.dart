import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/catalogue.dart';
import 'package:psygames_flutter/games/runner/runner_hubs.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/puzzle_cover_art.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Решение Дениса 27.12.2026: у плиток троп и забегов тёмной картинки нет, в тёмной теме их
/// притеняет каркас. Игры с готовой тёмной картинкой он не трогает.
void main() {
  setUpAll(() async => L.load('ru'));

  Future<Map<String, ({String asset, bool night})>> covers(
    WidgetTester tester,
    Brightness brightness, {
    RunnerHub hub = RunnerHub.sorting,
    String game = '/games/goods-sort',
  }) async {
    tester.view.physicalSize = const Size(800, 9000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'language': 'ru',
      'psygames_active_profile': 'nzt48',
    });
    final state = await SharedState.open();
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo, brightness: brightness),
        ),
        home: HybridApp.native['/games/${hub.id}']!(state),
      ),
    );
    final runner = find.byKey(ValueKey('hub-card-${runnerListRoute(hub)}'));
    for (var i = 0; i < 60 && runner.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    ({String asset, bool night}) of(String route) {
      final icon = find.byKey(ValueKey('hub-icon-$route'));
      final image = tester.widget<Image>(
        find.descendant(of: icon, matching: find.byType(Image)),
      );
      return (
        asset: (image.image as AssetImage).assetName,
        night: find
            .descendant(of: icon, matching: find.byType(ColorFiltered))
            .evaluate()
            .isNotEmpty,
      );
    }

    final result = {
      if (hub == RunnerHub.sorting) 'trail': of('/games/sorting-trail'),
      'runner': of(runnerListRoute(hub)),
      'game': of(game),
    };
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    return result;
  }

  testWidgets('тёмная тема притеняет обложки троп и забегов, игры берут свою тёмную', (
    tester,
  ) async {
    final night = await covers(tester, Brightness.dark);
    expect(night['trail']!.night, isTrue);
    expect(night['runner']!.night, isTrue);
    expect(night['game']!.night, isFalse);
    expect(night['game']!.asset, contains('/dark/'));
  });

  testWidgets('тёмная тема притеняет и обложку головоломки, нарисованную одной картинкой', (tester) async {
    final night = await covers(
      tester,
      Brightness.dark,
      hub: RunnerHub.counting,
      game: '/games/matchstick-math',
    );
    expect(night['game']!.asset, startsWith(PuzzleCoverArt.directory));
    expect(night['game']!.night, isTrue);
  });

  testWidgets('светлая тема ничего не притеняет', (tester) async {
    for (final cover in (await covers(tester, Brightness.light)).values) {
      expect(cover.night, isFalse);
    }
  });

  test('карта картинок хабов: тёмная пара есть у каждой записи', () {
    final index = jsonDecode(File('assets/hub_art/index.json').readAsStringSync()) as Map;
    for (final entry in (index['byRoute'] as Map).entries) {
      final dark = (entry.value as Map)['dark'];
      expect(File('$dark').existsSync(), isTrue, reason: '${entry.key}');
    }
  });
}
