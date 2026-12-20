import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aux_action.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _captureDir = String.fromEnvironment('TRAIL_ENTRY_CAPTURE_DIR');

const _trails = [
  ('/games/counting-hub', '/games/counting-trail'),
  ('/games/search-hub', '/games/search-trail'),
  ('/games/chess-hub', '/games/chess-trail'),
  ('/games/sorting-hub', '/games/sorting-trail'),
  ('/games/sudoku-hub', '/games/sudoku'),
  ('/games/attention-conflict', '/games/attention-trail'),
  ('/games/span', '/games/span-trail'),
  ('/games/spatial-hub', '/games/spatial-trail'),
  ('/games/words-hub', '/games/words-trail'),
  ('/games/mnemonics-hub', '/games/mnemonics-trail'),
  ('/games/hearing-hub', '/games/hearing-trail'),
  ('/games/relaxation-hub', '/games/relaxation-trail'),
  ('/games/languages-hub', '/games/languages-trail'),
];

Future<void> _capture(WidgetTester tester, GlobalKey frame, String file) async {
  if (_captureDir.isEmpty) return;
  await tester.runAsync(() async {
    await Future.wait([
      for (final element in find.byType(Image).evaluate())
        if ((element.widget as Image).image is AssetImage ||
            (element.widget as Image).image is ExactAssetImage)
          precacheImage((element.widget as Image).image, element),
    ]);
    await tester.pump();
    final boundary = frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    try {
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await Directory(_captureDir).create(recursive: true);
      await File('$_captureDir/$file.png').writeAsBytes(png.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

void main() {
  setUpAll(() async {
    await L.load('ru');
    if (_captureDir.isEmpty) return;
    await (FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    final font = File('/System/Library/Fonts/Supplemental/Arial.ttf');
    if (font.existsSync()) {
      final bytes = (await font.readAsBytes()).buffer.asByteData();
      for (final family in ['Roboto', '.SF Pro Text']) {
        await (FontLoader(family)..addFont(Future.value(bytes))).load();
      }
    }
  });

  setUp(() {
    GamePreset.clear();
    LevelLadder.newScreen();
    const audio = MethodChannel('com.ryanheise.just_audio.methods');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audio, (_) async => <String, Object?>{});
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(audio, null);
    });
  });

  for (final (hub, route) in _trails) {
    testWidgets('$hub: centered Start and working Skip in the running game', (t) async {
      SharedPreferences.setMockInitialValues({'psygames_active_profile': 'aurora'});
      final state = await SharedState.open();
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      addTearDown(GamePreset.clear);
      final resolve = LevelTransition.resolve;
      LevelTransition.resolve = (address) =>
          HybridApp.native[HybridApp.routeOf(address)];
      addTearDown(() => LevelTransition.resolve = resolve);
      final frame = GlobalKey();
      await t.pumpWidget(RepaintBoundary(
        key: frame,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: applyUiTemplate(
            classicShellTheme(Brightness.light), UiTemplate.aurora,
          ),
          home: HybridApp.native[route]!(state),
        ),
      ));
      final map = find.byType(LevelSetupTrail, skipOffstage: false);
      await t.runAsync(() async {
        for (var i = 0; i < 240 && map.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await t.pump(const Duration(milliseconds: 35));
        }
      });
      await t.pump();
      if (map.evaluate().isEmpty) {
        await _capture(t, frame, '${Uri.parse(hub).pathSegments.last}-03-error');
      }
      expect(map, findsOneWidget, reason: '$hub: карта тропы не открылась');
      final bar = find.byKey(const Key('game-bar-aurora'));
      final start = find.byKey(const Key('game-start-face'));
      expect(
        t.getCenter(start).dx,
        moreOrLessEquals(t.getCenter(bar).dx, epsilon: 1),
      );
      final skip = find.byKey(
        const Key('warmup-skip-step'),
        skipOffstage: false,
      );
      expect(skip, findsOneWidget, reason: '$hub: нет пропуска до старта');
      final namedStart = switch (route) {
        '/games/words-trail' => find.byKey(const Key('language-trail-start')),
        '/games/spatial-trail' => find.byKey(const Key('rotation-trail-resume')),
        '/games/span-trail' => find.byKey(const Key('span-trail-start')),
        '/games/attention-trail' => find.byKey(const Key('attention-trail-start')),
        _ => find.byKey(const Key('authored-trail-start')),
      };
      await t.tap(namedStart.evaluate().isEmpty ? start : namedStart);
      final gameSkip = find.byElementPredicate((element) {
        if (element.widget.key != const Key('warmup-skip-step')) return false;
        return element.findAncestorWidgetOfExactType<GameShell>()?.startAction == null;
      }, skipOffstage: false);
      await t.runAsync(() async {
        for (var i = 0; i < 240 && gameSkip.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await t.pump(const Duration(milliseconds: 35));
        }
      });
      await t.pump();
      expect(
        gameSkip,
        findsOneWidget,
        reason: '$hub: пропуск потерян внутри игры; ${GamePreset.params}',
      );
      expect(t.takeException(), isNull);
      await t.pump(const Duration(milliseconds: 400));
      final introSkip = find.byKey(const Key('stroop-intro-skip'));
      final closeIntro = find.text(L.t('close'), skipOffstage: false);
      if (introSkip.evaluate().isNotEmpty) {
        await t.tap(introSkip);
      } else if (closeIntro.evaluate().isNotEmpty) {
        await t.tap(closeIntro);
      }
      await t.runAsync(() async {
        for (var i = 0; i < 100; i++) {
          final loading = find.byType(
            CircularProgressIndicator,
            skipOffstage: false,
          ).evaluate().isNotEmpty;
          final intro = find.byKey(const Key('stroop-intro-skip')).evaluate().isNotEmpty;
          if (!loading && !intro) break;
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await t.pump(const Duration(milliseconds: 35));
        }
      });
      expect(
        find.byType(CircularProgressIndicator, skipOffstage: false),
        findsNothing,
        reason: '$hub: игра ещё загружается',
      );
      expect(
        find.byKey(const Key('stroop-intro-skip')),
        findsNothing,
        reason: '$hub: обучение ещё закрывает игру',
      );
      final actions = find.byKey(
        const Key('trail-actions-scroll'),
        skipOffstage: false,
      );
      if (actions.evaluate().isNotEmpty) {
        await t.drag(actions, const Offset(-1000, 0));
        await t.pump(const Duration(milliseconds: 350));
      }
      await _capture(t, frame, '${Uri.parse(hub).pathSegments.last}-03-playing');
      final sudokuLevelBefore = hub == '/games/sudoku-hub'
          ? t
              .widget<GameShell>(find.byType(GameShell))
              .hud
              .firstWhere((item) => item.label == L.t('level'))
              .value
          : null;
      final before = GamePreset.str('ladderRun');
      final beforeTask = GamePreset.str('trailTask');
      await t.tap(gameSkip);
      await t.runAsync(() async {
        for (var i = 0;
            i < 240 && GamePreset.str('ladderRun') == before;
            i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await t.pump(const Duration(milliseconds: 35));
        }
      });
      expect(
        GamePreset.str('ladderRun'),
        isNot(before),
        reason: '$hub: пропуск не запустил следующее задание',
      );
      expect(
        GamePreset.str('trailTask'),
        isNot(beforeTask),
        reason: '$hub: пропуск оставил прежнюю задачу',
      );
      expect(find.byKey(const Key('adaptive-skip-panel')), findsNothing);
      expect(t.takeException(), isNull);
      await t.runAsync(() async {
        for (var i = 0; i < 100; i++) {
          final loading = find.byType(
            CircularProgressIndicator,
            skipOffstage: false,
          ).evaluate().isNotEmpty;
          if (!loading) break;
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await t.pump(const Duration(milliseconds: 35));
        }
      });
      await t.pump(const Duration(milliseconds: 350));
      await _capture(
        t,
        frame,
        '${Uri.parse(hub).pathSegments.last}-03b-after-skip',
      );
      final queuedTask = GamePreset.str('trailTask');
      LevelLadder.reportOutcome(true, stars: 3);
      await t.runAsync(() async {
        for (var i = 0;
            i < 240 && GamePreset.str('trailTask') == queuedTask;
            i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await t.pump(const Duration(milliseconds: 35));
        }
      });
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      await _capture(
        t,
        frame,
        '${Uri.parse(hub).pathSegments.last}-04-after-win',
      );
      if (sudokuLevelBefore != null) {
        expect(
          find.byType(LevelSetupTrail),
          findsNothing,
          reason: '$hub: победа после пропуска вернула на карту',
        );
        final levelAfter = t
            .widget<GameShell>(find.byType(GameShell).last)
            .hud
            .firstWhere((item) => item.label == L.t('level'))
            .value;
        expect(
          levelAfter,
          isNot(sudokuLevelBefore),
          reason: '$hub: после следующей игры вернулась пропущенная доска',
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        return;
      }
      expect(
        GamePreset.str('trailTask'),
        isNotEmpty,
        reason: '$hub: победа после пропуска вернула на карту вместо следующей игры',
      );
      expect(
        GamePreset.str('trailTask'),
        isNot(queuedTask),
        reason: '$hub: победа после пропуска не запустила следующую задачу',
      );
      expect(
        GamePreset.str('trailTask'),
        isNot(beforeTask),
        reason: '$hub: после следующей игры вернулось пропущенное задание',
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('Skip stays last and a crowded Aurora toolbar scrolls', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    for (final count in [1, 6]) {
      var skips = 0;
      await t.pumpWidget(MaterialApp(
        theme: applyUiTemplate(
          classicShellTheme(Brightness.light), UiTemplate.aurora,
        ),
        home: GameShell(
          title: 'Тропа',
          skipAction: () => skips++,
          auxRow: AuxBar(children: [
            for (var index = 0; index < count; index++)
              AuxAction(
                key: Key('test-action-$index'),
                icon: Icons.undo,
                label: 'Действие $index',
                onPressed: () {},
              ),
          ]),
          field: (_, _) => const SizedBox.expand(),
        ),
      ));
      await t.pump();
      final skip = find.byKey(const Key('warmup-skip-step'));
      final lastAction = find.byKey(Key('test-action-${count - 1}'));
      expect(t.getCenter(skip).dx, greaterThan(t.getCenter(lastAction).dx));
      final scroll = find.byKey(const Key('trail-actions-scroll'));
      expect(scroll, count == 6 ? findsOneWidget : findsNothing);
      expect(t.takeException(), isNull);
      if (count == 6) {
        expect(skip.hitTestable(), findsNothing);
        await t.drag(scroll, const Offset(-500, 0));
        await t.pumpAndSettle();
        expect(skip.hitTestable(), findsOneWidget);
        await t.tap(skip);
        expect(skips, 1);
      }
    }
  });
}
