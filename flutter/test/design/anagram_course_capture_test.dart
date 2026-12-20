@Tags(['course-ui'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/all_words_screen.dart';
import 'package:psygames_flutter/games/anagrams/course/model.dart';
import 'package:psygames_flutter/games/anagrams/crossword_screen.dart';
import 'package:psygames_flutter/games/anagrams/ring_screen.dart';
import 'package:psygames_flutter/games/anagrams/screen.dart';
import 'package:psygames_flutter/games/anagrams/word_lang.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/real_fonts.dart';

void main() {
  const captureDir = String.fromEnvironment('ANAGRAM_CAPTURE_DIR');
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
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

  for (final kind in AnagramCourseKind.values) {
    for (final entry in {
      AnagramMode.classic: 1,
      AnagramMode.all: 11,
      AnagramMode.cross: 16,
      AnagramMode.square: 21,
    }.entries) {
      testWidgets('${kind.name} ${entry.key.name} Aurora capture', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(780, 1688);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final config = AnagramCourseConfig(
          kind: kind,
          baseLanguage: 'ru',
          targetLanguage: kind == AnagramCourseKind.native ? 'ru' : 'en',
        );
        SharedPreferences.setMockInitialValues({
          'language': 'ru',
          uiTemplateKey: UiTemplate.aurora.id,
        });
        final state = await SharedState.open();
        await L.load('ru');
        await SharedLevelStore(state)
            .writeInt('${config.progressId}.level', entry.value);
        final screen = switch (entry.key) {
          AnagramMode.classic => AnagramsScreen(
            state: state,
            courseConfig: config,
          ),
          AnagramMode.all => AllWordsScreen(state: state, courseConfig: config),
          AnagramMode.cross => CrosswordScreen(
            state: state,
            courseConfig: config,
          ),
          AnagramMode.square => RingScreen(state: state, courseConfig: config),
          AnagramMode.guess => throw StateError(
            'Guess Word is outside courses',
          ),
        };
        await tester.runAsync(() async {
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: applyUiTemplate(
                classicShellTheme(Brightness.light),
                UiTemplate.aurora,
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: child!,
              ),
              home: screen,
            ),
          );
          for (var i = 0; i < 80; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            await tester.pump(const Duration(milliseconds: 20));
            if (find.byKey(const Key('game-start')).evaluate().isNotEmpty) {
              break;
            }
          }
        });
        await tester.tap(find.byKey(const Key('game-start')));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          for (final image in tester.widgetList<Image>(find.byType(Image))) {
            await precacheImage(
              image.image,
              tester.element(find.byType(Image).first),
            );
          }
        });
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (captureDir.isNotEmpty) {
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile(
              Uri.file('$captureDir/${kind.name}-${entry.key.name}.png'),
            ),
          );
        }
      });
    }
  }
}
