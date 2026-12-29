import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/lesson_player.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/real_fonts.dart';

void main() {
  const captureDir = String.fromEnvironment('SPATIAL_NATIVE_LESSON_CAPTURE');
  const routes = [
    '/games/program-robot',
    '/games/rolling-maze',
    '/games/spatial-four-lamps',
    '/games/spatial-clock-sectors',
    '/games/spatial-distances',
    '/games/spatial-triangle-labels',
    '/games/spatial-pinball',
    '/games/spatial-hidden-snake',
    '/games/spatial-striped-snake',
    '/games/spatial-counted-loop',
    '/games/spatial-triangle-cuts',
    '/games/spatial-similar-cuts',
    '/games/spatial-unique-route',
    '/games/spatial-section-snake',
    '/games/spatial-city-wall',
    '/games/spatial-robot-loop',
    '/games/spatial-cube-number-loop',
    '/games/navigator-dice-route',
    '/games/spatial-honeycomb-loops',
    '/games/spatial-marked-hex-loop',
    '/games/navigator-hex-cycle',
    '/games/navigator-hex-rally',
    '/games/spatial-symmetric-line',
    '/games/spatial-cuboid-snakes',
    '/games/spatial-prime-snakes',
    '/games/spatial-arrow-loop',
    '/games/spatial-digit-reassembly',
    '/games/spatial-hex-reassembly',
    '/games/spatial-four-winds',
    '/games/spatial-pyramid',
    '/games/flip-switch-panel',
    '/games/spatial-polyhedron-fly',
    '/games/spatial-weather-vanes',
    '/games/spatial-five-rings',
    '/games/navigator-column-maze',
    '/games/navigator-stone-route',
    '/games/navigator-jump-sums',
    '/games/cube-marked-route',
    '/games/cube-face-route',
    '/games/spatial-fewest-cuts',
    '/games/spatial-ten-pieces',
    '/games/spatial-polygon-corners',
    '/games/spatial-slide-pipe',
    '/games/spatial-keypad-swap',
    '/games/spatial-hex-arrows',
  ];
  setUpAll(() async {
    if (captureDir.isEmpty) return;
    await loadRoboto();
    final root = Platform.environment['FLUTTER_ROOT'];
    await (FontLoader('MaterialIcons')..addFont(
          Future.value(
            File(
              '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
            ).readAsBytesSync().buffer.asByteData(),
          ),
        ))
        .load();
  });

  final variants = [
    for (final brightness in Brightness.values) (brightness, 'ru'),
    if (captureDir.isEmpty) (Brightness.light, 'en'),
  ];
  for (final (brightness, language) in variants) {
    for (final route in routes) {
      testWidgets(
        '$route field, prose and read-only state · ${brightness.name} · $language',
        (t) async {
          final capture = captureDir.isNotEmpty;
          t.view.devicePixelRatio = capture ? 2 : 1;
          t.view.physicalSize = capture
              ? const Size(780, 1688)
              : const Size(320, 672);
          addTearDown(t.view.reset);
          GamePreset.clear();
          addTearDown(GamePreset.clear);
          SharedPreferences.setMockInitialValues({
            'language': language,
            uiTemplateKey: UiTemplate.aurora.id,
          });
          final state = await SharedState.open();
          await L.load(language);
          final theme = applyUiTemplate(
            classicShellTheme(brightness),
            UiTemplate.aurora,
          );
          await t.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: capture
                  ? theme.copyWith(
                      textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
                    )
                  : theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(capture ? 1 : 1.15)),
                child: child!,
              ),
              home: HybridApp.native[route]!(state),
            ),
          );
          await t.pumpAndSettle();
          final slug = route.split('/').last;
          Future<void> screenshot(String name) async {
            if (!capture) return;
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile(
                Uri.file('$captureDir/$slug-${brightness.name}-$name.png'),
              ),
            );
          }

          final image = t
              .widgetList<Image>(find.byType(Image))
              .where((i) => i.fit == BoxFit.cover);
          expect(image, isNotEmpty, reason: 'art should fill its preview card');
          if (route == '/games/program-robot') {
            final art = t.getSize(find.byWidget(image.first));
            expect(
              art.width,
              closeTo(art.height, 1),
              reason: 'square art must not be cropped',
            );
          }
          await screenshot('home');
          final before = state.snapshot();
          final cap = find.byKey(const Key('game-help-menu')).hitTestable();
          if (cap.evaluate().isNotEmpty) {
            await t.tap(cap);
            await t.pumpAndSettle();
          }
          await t.tap(find.byKey(const Key('game-lesson')).hitTestable());
          await t.pumpAndSettle();
          final player = t.widget<LessonPlayerScreen>(
            find.byType(LessonPlayerScreen),
          );
          expect(player.steps.length, greaterThanOrEqualTo(2));
          expect(find.byKey(const Key('lesson-counter')), findsOneWidget);
          final seen = <String>{};
          for (var i = 0; i < player.steps.length; i++) {
            await t.tap(find.byKey(const Key('lesson-next')));
            await t.pump();
            final text = t
                .widget<Text>(find.byKey(const Key('lesson-text')))
                .data!;
            expect(
              RegExp(r'\p{L}+', unicode: true).allMatches(text).length,
              greaterThanOrEqualTo(2),
            );
            expect(
              text,
              isNot(matches(RegExp(r'^(Шаг|Step) \d', caseSensitive: false))),
              reason: 'only the player numbers steps',
            );
            expect(seen.add(text), isTrue);
            expect(
              find.byKey(const Key('spatial-lesson-native-field')),
              findsOneWidget,
            );
            expect(t.takeException(), isNull);
            if (slug == 'navigator-jump-sums') {
              for (var i = 0; i < 16; i++) {
                final tile = t.widget<Material>(
                  find.byKey(ValueKey('jump-sums-tile-$i')),
                );
                final value = t.widget<Text>(
                  find.byKey(ValueKey('jump-sums-value-$i')),
                );
                final a = tile.color!.computeLuminance();
                final b = value.style!.color!.computeLuminance();
                expect(
                  (math.max(a, b) + .05) / (math.min(a, b) + .05),
                  greaterThanOrEqualTo(4.5),
                  reason: 'jump tile $i: ${value.data}',
                );
              }
            }
            if (slug == 'spatial-five-rings') {
              final tiles = t.widgetList<OutlinedButton>(
                find.descendant(
                  of: find.byKey(const Key('spatial-lesson-native-field')),
                  matching: find.byType(OutlinedButton),
                ),
              );
              var digits = 0;
              for (final tile in tiles) {
                final ink = t.widget<Text>(
                  find.descendant(
                    of: find.byWidget(tile),
                    matching: find.byType(Text),
                  ),
                );
                if (!RegExp(r'\d').hasMatch(ink.data ?? '')) continue;
                final bg = tile.style!.backgroundColor!.resolve({
                  WidgetState.disabled,
                })!;
                final a = bg.computeLuminance();
                final b = ink.style!.color!.computeLuminance();
                expect(
                  (math.max(a, b) + .05) / (math.min(a, b) + .05),
                  greaterThanOrEqualTo(4.5),
                  reason: '${tile.key}: ${ink.data}',
                );
                digits++;
              }
              expect(digits, greaterThan(0));
            }
            await screenshot('step-${i + 1}');
          }
          final navigator = t.state<NavigatorState>(
            find.byType(Navigator).first,
          );
          navigator.pop();
          await t.pumpAndSettle();
          expect(state.snapshot(), before);
          await t.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }
}
