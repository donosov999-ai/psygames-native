import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/kids_find/model.dart';
import 'package:psygames_flutter/games/kids_find/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/gem_palette_material.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/victory_style.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _capture = ValueKey('victory-profile-capture');
const _saveFrames = bool.fromEnvironment('PSYGAMES_SAVE_MOBILE_EVIDENCE');
const _driveBackground = bool.fromEnvironment('PSYGAMES_DRIVE_BACKGROUND');
Finder _key(String key) => find.byKey(ValueKey(key));

enum _Navigation { back, replay, settings, background }

Future<void> _until(WidgetTester t, bool Function() ready, String why) async {
  final clock = Stopwatch()..start();
  while (!ready() && clock.elapsed < const Duration(seconds: 15)) {
    await t.pump(const Duration(milliseconds: 45));
  }
  expect(ready(), isTrue, reason: why);
}

Future<void> _frame(WidgetTester t, String label) async {
  if (!_saveFrames) return;
  final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(_capture));
  final img = await boundary.toImage(pixelRatio: t.view.devicePixelRatio);
  try {
    final png = (await img.toByteData(format: ui.ImageByteFormat.png))!;
    final path = '${Directory.systemTemp.path}/victory-$label.png';
    await File(path).writeAsBytes(png.buffer.asUint8List());
    debugPrint('MOBILE_PROFILE_FRAME: $path');
  } finally {
    img.dispose();
  }
}

Future<void> _backgroundDuringWalk(
  WidgetTester t,
  Finder marker,
  Finder origin,
) async {
  var wentAway = false;
  var returned = false;
  (Offset, Offset)? frozen;
  final observer = AppLifecycleListener(
    onStateChange: (state) {
      if (!wentAway &&
          state == AppLifecycleState.inactive &&
          marker.evaluate().isNotEmpty) {
        frozen = (t.getCenter(marker), t.getCenter(origin));
      }
      if (state == AppLifecycleState.hidden ||
          state == AppLifecycleState.paused) {
        wentAway = true;
      }
      if (wentAway && state == AppLifecycleState.resumed) returned = true;
      debugPrint('MOBILE_PROFILE_LIFECYCLE: ${state.name}');
    },
  );
  try {
    if (_driveBackground) {
      // The host changes the actual foreground app and restores this instance.
      // A Flutter binding-only simulator fallback stays usable in normal runs.
      debugPrint('MOBILE_PROFILE_BACKGROUND_REQUEST');
      await t.runAsync(() async {
        final clock = Stopwatch()..start();
        while (!returned && clock.elapsed < const Duration(seconds: 25)) {
          await Future<void>.delayed(const Duration(milliseconds: 35));
        }
      });
    } else {
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
      await t.runAsync(() => Future<void>.delayed(const Duration(seconds: 3)));
      for (final s in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
    }
    expect(
      returned,
      isTrue,
      reason: 'observed background and resume in the same app',
    );
    expect(frozen, isNotNull);
    await t.pump();
    expect(_key('level-advance-trail'), findsOneWidget);
    expect(_key('kf-board'), findsNothing);
    final (petAt, nodeAt) = frozen!;
    expect((t.getCenter(marker) - petAt).distance, lessThan(24));
    expect(
      (t.getCenter(origin) - nodeAt).distance,
      lessThan(24),
      reason: 'the camera resumes from the part the player actually saw',
    );
  } finally {
    observer.dispose();
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await L.load('ru');
    await LevelRules.load();
    await GemPaletteEngine.initialize();
  });

  for (final (profile, reduce, navigation) in [
    ('nzt48', false, null),
    ('kids', false, null),
    ('kids', true, null),
    for (final mode in _Navigation.values) ('kids', false, mode),
  ]) {
    final title = navigation == null
        ? 'phone: $profile shared victory (reduced motion: $reduce)'
        : 'phone: victory navigation ${navigation.name}';
    testWidgets(title, (t) async {
      const startLevel = 4;
      const seed = 59;
      final playableLabel = '$profile-${reduce ? 'still' : 'animated'}';
      final levelKey = 'psygames_kids_find_level_$profile';
      final starsKey = 'psygames_kids_find_stars_$profile';
      final reports = <Map<String, dynamic>>[];
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': profile,
        'psygames_sound_enabled': 'false',
        'psygames_crystal_palette_v1_enabled': '1',
        levelKey: '$startLevel',
        'psygames_kids_find_best_$profile': '$startLevel',
        starsKey: '{"3":2}',
      });
      LevelLadder.newScreen();
      SessionReport.sink = (body) async =>
          reports.add(jsonDecode(body) as Map<String, dynamic>);
      addTearDown(() => SessionReport.sink = null);
      final state = await SharedState.open();
      await t.pumpWidget(
        MaterialApp(
          theme: appShellTheme(state, templateOverride: UiTemplate.aurora),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: reduce, accessibleNavigation: false),
            child: RepaintBoundary(key: _capture, child: child),
          ),
          home: AuroraGameScope(
            route: '/games/kids-find',
            child: KidsFindScreen(state: state, seed: seed),
          ),
        ),
      );
      final start = _key('game-start').hitTestable();
      await _until(
        t,
        () => start.evaluate().isNotEmpty,
        'actual game home opens',
      );
      expect(_key('kf-preview-4'), findsOneWidget);
      await t.tap(start);
      final rnd = Random(seed);
      for (var i = 0; i < findBoards; i++) {
        final target = FindBoard.deal(startLevel, rnd).target;
        final finder = _key('kf-item-$target').hitTestable();
        await _until(
          t,
          () => finder.evaluate().isNotEmpty,
          'playable round ${i + 1}',
        );
        await t.tap(finder);
        if (i < findBoards - 1) await t.pump(const Duration(milliseconds: 510));
      }

      final result = _key('level-result');
      final sparks = _key('level-result-sparks');
      final stars = _key('level-result-stars');
      final trail = _key('level-advance-trail');
      await _until(
        t,
        () => stars.evaluate().isNotEmpty,
        'stored outcome shows earned stars',
      );
      expect(result, findsOneWidget);
      expect(find.text(L.f('levelDone', {'n': '$startLevel'})), findsOneWidget);
      expect(t.widget<LevelAwardStars>(stars).earned, 3);
      expect(sparks, reduce ? findsNothing : findsOneWidget);
      expect(VictoryStyle.of(t.element(stars)).playful, profile == 'kids');
      expect(state.get(levelKey), '5');
      expect(jsonDecode(state.get(starsKey)!), {'3': 2, '4': 3});
      expect(reports, hasLength(1));
      expect(reports.single['game_type'], 'kids_find');
      expect(reports.single['errors'], 0);
      var opening = '5';
      if (navigation == _Navigation.settings ||
          navigation == _Navigation.replay) {
        if (navigation == _Navigation.replay) {
          await t.tap(_key('level-result-open-map').hitTestable());
          await _until(
            t,
            () => _key('level-map-play').evaluate().isNotEmpty,
            'manual map, not the auto-transition',
          );
          await t.pump(const Duration(milliseconds: 380));
          await t.tap(_key('level-node-3').hitTestable());
          opening = '3';
        } else {
          await t.tap(_key('level-result-settings').hitTestable());
        }
        await _until(
          t,
          () => _key('kf-preview-$opening').evaluate().isNotEmpty,
          'the requested setup stays visible',
        );
        await t.pump(const Duration(seconds: 4));
        expect(_key('kf-board'), findsNothing);
        expect(trail, findsNothing);
        await t.tap(start);
      } else {
        if (navigation == null) {
          await t.pump(const Duration(milliseconds: 420));
          await _frame(t, '$playableLabel-win');
        }

        await _until(t, () => trail.evaluate().isNotEmpty, 'shared map starts');
        final synapse = _key('level-map-synapse');
        final sprite = _key('level-map-synapse-frame-0');
        await _until(
          t,
          () => sprite.evaluate().isNotEmpty,
          'actual bundled Synapse',
        );
        expect(VictoryStyle.of(t.element(synapse)).playful, profile == 'kids');
        expect(_key('level-stars-4'), findsOneWidget);
        expect(_key('level-stars-5'), findsNothing);
        final origin = _key('level-node-4');
        final destination = _key('level-node-5');
        Offset relativeTo(Finder f) => t.getCenter(synapse) - t.getCenter(f);
        if (reduce) {
          final at = relativeTo(destination);
          expect(at.dy.abs(), lessThan(18));
          expect(_key('level-map-synapse-frame-1'), findsNothing);
          await t.pump(const Duration(milliseconds: 330));
          expect(relativeTo(destination), at);
        } else {
          await _until(
            t,
            () =>
                relativeTo(origin).dy < -32 && relativeTo(destination).dy > 16,
            'Synapse travels along the path',
          );
        }
        if (navigation == _Navigation.back) {
          await t.tap(find.byTooltip(L.t('back')).hitTestable());
          await _until(
            t,
            () => trail.evaluate().isEmpty && result.evaluate().isNotEmpty,
            'Back returns to the saved result',
          );
          await t.pump(const Duration(seconds: 4));
          expect(stars, findsOneWidget);
          expect(trail, findsNothing);
          expect(_key('kf-board'), findsNothing);
          await t.tap(_key('level-result-next').hitTestable());
        } else if (navigation == _Navigation.background) {
          await _backgroundDuringWalk(t, synapse, origin);
          expect(_key('level-stars-4'), findsOneWidget);
          expect(reports, hasLength(1));
        } else {
          await _frame(t, '$playableLabel-trail');
        }
      }
      final shell = find.byType(GameShell);
      await _until(
        t,
        () =>
            trail.evaluate().isEmpty &&
            _key('kf-board').evaluate().isNotEmpty &&
            shell.evaluate().length == 1 &&
            t
                .widget<GameShell>(shell)
                .hud
                .any((x) => x.label == L.t('level') && x.value == opening),
        'actual next round begins',
      );
      expect(reports, hasLength(1));
      final reopened = await SharedState.open();
      expect(reopened.get(levelKey), '5');
      expect(jsonDecode(reopened.get(starsKey)!), {'3': 2, '4': 3});
      debugPrint(
        'MOBILE_PROFILE: $profile reduced=$reduce navigation=${navigation?.name}, five rounds, opened $opening, three saved stars',
      );
      await t.pumpWidget(const SizedBox());
    });
  }
}
