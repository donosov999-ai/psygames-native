import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/conflict_new/model.dart';
import 'package:psygames_flutter/games/conflict_new/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _output = String.fromEnvironment('INTEGRATED_CONFLICT_CAPTURE_DIR');
const _requireStable = bool.fromEnvironment(
  'CONFLICT_REQUIRE_STABLE',
  defaultValue: true,
);
const _includeNext = bool.fromEnvironment('CONFLICT_CAPTURE_NEXT');

Future<void> _image(
  WidgetTester t,
  GlobalKey key,
  Directory? directory,
  String name,
) async {
  expect(t.takeException(), isNull);
  if (directory == null) return;
  final target = File('${directory.path}/$name.png');
  expect(
    target.existsSync(),
    isFalse,
    reason: 'Do not replace a previous capture',
  );
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await t.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    await target.writeAsBytes(bytes!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('attention gameplay stays fixed at both review sizes and themes', (
    t,
  ) async {
    final directory = _output.isEmpty ? null : Directory(_output);
    if (directory != null) {
      expect(directory.existsSync(), isFalse);
      directory.createSync(recursive: true);
    }
    // Ahem makes each Cyrillic glyph as wide as the font size, so it
    // changes the rule's line count and the measured space for the shape.
    // Measure with the same text metrics whether or not we write PNGs.
    await t.runAsync(() async {
      final icons = await rootBundle.load('fonts/MaterialIcons-Regular.otf');
      await (FontLoader('MaterialIcons')..addFont(Future.value(icons))).load();
      final flutterRoot = Platform.environment['FLUTTER_ROOT'];
      final fallback = [
        File('/System/Library/Fonts/Supplemental/Arial.ttf'),
        if (flutterRoot != null)
          File('$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf'),
      ].where((file) => file.existsSync()).firstOrNull;
      expect(fallback, isNotNull, reason: 'The shape layout needs a real Cyrillic font');
      final data = fallback!.readAsBytesSync().buffer.asByteData();
      for (final family in ['Ahem', 'Roboto', '.SF Pro Text', '.SF Pro Display']) {
        await (FontLoader(family)..addFont(Future.value(data))).load();
      }
    });
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 30, bottom: 17);
    addTearDown(t.view.reset);
    addTearDown(GamePreset.clear);
    addTearDown(LevelLadder.newScreen);
    await L.load('ru');
    final records = <Map<String, Object?>>[];
    final stimulus = find.byKey(const Key('conflict-stimulus'));
    final surface = find.byKey(const Key('attention-playfield-surface'));
    final pause = find.byKey(const Key('game-pause'));
    for (final size in const [Size(402, 874), Size(312, 680)]) {
      t.view.physicalSize = size;
      for (final brightness in Brightness.values) {
        for (final game in ConflictGame.values) {
          SharedPreferences.setMockInitialValues({});
          GamePreset.clear();
          LevelLadder.newScreen();
          final state = await SharedState.open();
          final level = conflictLevelCounts[game]!;
          final store = SharedLevelStore(state);
          await store.writeInt('conflict_${game.name}.level', level);
          await store.writeInt('conflict_${game.name}.best', level);
          final frame = GlobalKey();
          await t.pumpWidget(
            RepaintBoundary(
              key: frame,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: appShellTheme(
                  state,
                  brightness: brightness,
                  templateOverride: UiTemplate.aurora,
                ),
                home: AuroraGameScope(
                  route: conflictGameRoutes[game]!,
                  child: ConflictNewScreen(state: state, game: game, seed: 0),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          await t.tap(find.byKey(const Key('conflict-start')));
          await t.pumpAndSettle();
          final trial = conflictTrial(game, level, 1);
          final bad = game == ConflictGame.opposite && trial.correct != 'up'
              ? 'up'
              : trial.options.firstWhere((x) => x != trial.correct);
          final wrong = find.byKey(ValueKey('conflict-answer-$bad'));
          final right = find.byKey(
            ValueKey('conflict-answer-${trial.correct}'),
          );
          final name =
              '${game.name}-${size.width.toInt()}x${size.height.toInt()}-${brightness.name}';
          final centerBefore = t.getCenter(stimulus);
          final answerBefore = t.getRect(right);
          final surfaceBefore = t.getRect(surface);
          final pauseBefore = t.getRect(pause);
          final shapePattern = find.byKey(const Key('conflict-shape-pattern'));
          final patternSize = game == ConflictGame.nestedShapes
              ? t.getSize(shapePattern)
              : null;
          if (patternSize != null) {
            final wide = size.width == 402;
            expect(
              surfaceBefore.height,
              wide ? 336 : inInclusiveRange(260, 286),
              reason: name,
            );
            expect(surfaceBefore.width, wide ? 344 : 288);
            expect(patternSize.height, greaterThan(wide ? 185 : 145));
            expect(patternSize.height, lessThan(200));
            final patternBounds = t.getRect(shapePattern);
            final rule = t.getRect(find.byKey(const Key('conflict-rule')));
            expect(surfaceBefore.contains(patternBounds.topLeft), isTrue);
            expect(surfaceBefore.contains(patternBounds.bottomRight), isTrue);
            expect(patternBounds.top, greaterThan(rule.bottom));
            expect(
              surfaceBefore.center.dy,
              closeTo(t.getCenter(find.byKey(const Key('game-field'))).dy, .75),
            );
          }
          double? upperReach;
          if (game == ConflictGame.opposite) {
            Finder button(String name) =>
                find.byKey(ValueKey('conflict-answer-$name'));
            final up = t.getRect(button('up'));
            final down = t.getRect(button('down'));
            final left = t.getRect(button('left'));
            final right = t.getRect(button('right'));
            expect(up.left, down.left);
            expect(up.bottom, lessThan(down.top));
            expect(left.top, down.top);
            expect(right.top, down.top);
            expect(left.right, lessThan(down.left));
            expect(right.left, greaterThan(down.right));
            expect(up.size, const Size.square(64));
            expect(down.bottom, lessThan(pauseBefore.top));
            expect(up.top, greaterThan(centerBefore.dy + 42));
            upperReach = surfaceBefore.bottom - up.top;
            expect(upperReach, greaterThan(0));
            // This assertion tests the upper button's live hit region even
            // though it sits above the bottom dock.
            expect(button('up').hitTestable(), findsOneWidget);
          }
          await _image(t, frame, directory, '$name-play');
          await t.tap(wrong);
          await t.pump();
          await t.pump(const Duration(milliseconds: 120));
          expect(find.byKey(const Key('answer-mark-bad')), findsOneWidget);
          if (game == ConflictGame.nestedShapes ||
              game == ConflictGame.opposite) {
            expect(
              find.byKey(const Key('answer-feedback-hud-bad')),
              findsOneWidget,
            );
            expect(
              find.byKey(const Key('answer-feedback-center-bad')),
              findsNothing,
            );
          }
          expect(t.getRect(surface), surfaceBefore);
          expect(t.getRect(pause), pauseBefore);
          final stimulusDy = t.getCenter(stimulus).dy - centerBefore.dy;
          final answerDy = t.getRect(right).top - answerBefore.top;
          await _image(t, frame, directory, '$name-error');
          await t.pump(const Duration(milliseconds: 650));
          await t.pumpAndSettle();
          final retryStimulusDy = t.getCenter(stimulus).dy - centerBefore.dy;
          final retryAnswerDy = t.getRect(right).top - answerBefore.top;
          expect(t.getRect(surface), surfaceBefore);
          expect(t.getRect(pause), pauseBefore);
          if (_requireStable) {
            expect(stimulusDy.abs(), lessThan(0.75), reason: '$name stimulus');
            expect(answerDy.abs(), lessThan(0.75), reason: '$name answer bar');
            expect(
              retryStimulusDy.abs(),
              lessThan(0.75),
              reason: '$name retry stimulus',
            );
            expect(
              retryAnswerDy.abs(),
              lessThan(0.75),
              reason: '$name retry answer bar',
            );
            expect(answerBefore.height, greaterThanOrEqualTo(44), reason: name);
          }
          records.add({
            'case': name,
            'level': level,
            'stimulusShiftY': stimulusDy,
            'answerShiftY': answerDy,
            'retryStimulusShiftY': retryStimulusDy,
            'retryAnswerShiftY': retryAnswerDy,
            'answerHeight': answerBefore.height,
            'surfaceWidth': surfaceBefore.width,
            'surfaceHeight': surfaceBefore.height,
            if (patternSize != null) 'patternHeight': patternSize.height,
            'padOverlap': ?upperReach,
          });
          await t.tap(right);
          await t.pumpAndSettle();
          expect(find.text('2/8'), findsOneWidget);
          expect(t.getRect(surface), surfaceBefore);
          expect(t.getRect(pause), pauseBefore);
          if (_includeNext) await _image(t, frame, directory, '$name-next');
          await t.pumpWidget(const SizedBox.shrink());
          await t.pumpAndSettle();
        }
      }
    }
    if (directory != null) {
      File(
        '${directory.path}/metrics.json',
      ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(records));
    }
  });
}
