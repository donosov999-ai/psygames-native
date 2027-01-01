import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/guess/model.dart';
import 'package:psygames_flutter/games/anagrams/guess/screen.dart';
import 'package:psygames_flutter/games/cake_place/board.dart';
import 'package:psygames_flutter/games/cake_place/screen.dart';
import 'package:psygames_flutter/games/card_solitaire/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/real_fonts.dart';
import '../support/sudoku_hub.dart';

void main() {
  const captureDir = String.fromEnvironment('CLAUDE_GAMES_CAPTURE_DIR');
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

  setUp(rootBundle.clear);

  Future<SharedState> boot(
    WidgetTester tester,
    Widget Function(SharedState) screen, {
    Size logicalSize = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    tester.view.physicalSize = logicalSize * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'language': 'ru',
      uiTemplateKey: UiTemplate.aurora.id,
    });
    final state = await SharedState.open();
    await L.load('ru');
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: applyUiTemplate(
            classicShellTheme(brightness),
            UiTemplate.aurora,
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          ),
          home: screen(state),
        ),
      );
      for (var i = 0; i < 80; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump(const Duration(milliseconds: 20));
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
      }
    });
    final start = find.byKey(const Key('game-start'));
    if (start.evaluate().isNotEmpty) {
      await tester.tap(start);
      await tester.pumpAndSettle();
    }
    return state;
  }

  Future<void> capture(WidgetTester tester, String name) async {
    expect(tester.takeException(), isNull);
    if (captureDir.isEmpty) return;
    await tester.runAsync(() async {
      for (final image in tester.widgetList<Image>(find.byType(Image))) {
        await precacheImage(
          image.image,
          tester.element(find.byType(Image).first),
        );
      }
    });
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(Uri.file('$captureDir/$name.png')),
    );
  }

  for (final brightness in Brightness.values) {
    for (final entry in [
      (
        'native',
        '/games/words-hub',
        '/games/anagrams?course=native',
        'anagrams-trail-native.webp',
      ),
      (
        'foreign',
        '/games/words-hub',
        '/games/anagrams?course=foreign',
        'anagrams-trail-foreign.webp',
      ),
      (
        'card-solitaire',
        '/games/sorting-hub',
        '/games/card-solitaire',
        'card-solitaire.webp',
      ),
      (
        'cake-place',
        '/games/sorting-hub',
        '/games/cake-place',
        'cake-place.webp',
      ),
    ]) {
      testWidgets('${entry.$1} entry ${brightness.name}', (tester) async {
        await boot(
          tester,
          (state) => HybridApp.native[entry.$2]!(state),
          brightness: brightness,
        );
        final card = hubCard(entry.$3);
        await tester.runAsync(() async {
          for (var i = 0; i < 80 && card.evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            await tester.pump(const Duration(milliseconds: 20));
          }
        });
        expect(card, findsOneWidget);
        await tester.ensureVisible(card);
        await tester.pumpAndSettle();
        // Первая игра даёт обложку всей карточке, у остальных картинка стоит в своей строке.
        var place = card;
        if (hubCardOf(entry.$3) != entry.$3) {
          await tester.tap(card);
          await tester.pumpAndSettle();
          await showHubMode(tester, entry.$3);
          place = find.byKey(Key('hub-mode-${entry.$3}'));
          await tester.ensureVisible(place);
          await tester.pumpAndSettle();
        }
        final expected = 'assets/hub_art/${brightness.name}/${entry.$4}';
        expect(
          tester
              .widgetList<Image>(
                find.descendant(of: place, matching: find.byType(Image)),
              )
              .any(
                // В строке списка картинка уменьшена, поэтому лежит внутри обёртки.
                (image) => switch (image.image) {
                  final AssetImage asset => asset.assetName == expected,
                  ResizeImage(imageProvider: final AssetImage asset) =>
                    asset.assetName == expected,
                  _ => false,
                },
              ),
          isTrue,
        );
        await capture(tester, '${entry.$1}-${brightness.name}');
      });
    }

    testWidgets('guess mode entry ${brightness.name}', (tester) async {
      await boot(
        tester,
        (state) => GuessWordScreen(state: state, locale: 'ru'),
        brightness: brightness,
      );
      await tester.tap(find.byKey(const Key('anagram-mode-switch')));
      await tester.pumpAndSettle();
      final image = tester.widget<Image>(
        find.byKey(const Key('anagram-mode-thumb-guess')),
      );
      expect(
        (image.image as AssetImage).assetName,
        'assets/anagram_modes/guess-word.webp',
      );
      await capture(tester, 'guess-mode-${brightness.name}');
    });
  }

  testWidgets('guess word active daily board', (tester) async {
    final day = DateTime(2026, 12, 20, 12);
    await boot(
      tester,
      (state) => GuessWordScreen(state: state, locale: 'ru', now: () => day),
    );
    final pack = GuessPack.fromJson(
      jsonDecode(File('assets/guess/ru.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    final answer = guessWordOfDay(pack.answers, guessDayIndex(day));
    final miss = pack.answers.firstWhere((word) => word != answer);
    await tester.enterText(find.byKey(const Key('guess-system-input')), miss);
    await tester.tap(find.byKey(const Key('guess-enter')));
    await tester.pumpAndSettle();
    await capture(tester, 'guess-word');
  });

  testWidgets('card solitaire active board', (tester) async {
    await boot(tester, (state) => CardSolitaireScreen(state: state));
    expect(find.byKey(const Key('klondike-stock')), findsOneWidget);
    await capture(tester, 'card-solitaire');
  });

  for (final brightness in Brightness.values) {
    testWidgets('cake place: home, board and lesson ${brightness.name}', (
      tester,
    ) async {
      await boot(
        tester,
        (state) => HybridApp.native['/games/sorting-hub']!(state),
        brightness: brightness,
      );
      const route = '/games/cake-place';
      final card = hubCard(route);
      await tester.runAsync(() async {
        for (var i = 0; i < 80 && card.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump(const Duration(milliseconds: 20));
        }
      });
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();
      await showHubMode(tester, route);
      final gear = find.byKey(const Key('hub-mode-settings-$route'));
      await tester.ensureVisible(gear);
      await tester.pumpAndSettle();
      await tester.tap(gear);
      await tester.pumpAndSettle();
      // Экран настройки: пример стола уровня и «Начать»; партия ещё не идёт.
      expect(find.byKey(const Key('hub-mode-home-start')), findsOneWidget);
      final sample = find.byKey(const ValueKey('cake-place-preview-1'));
      await tester.runAsync(() async {
        for (var i = 0; i < 80 && sample.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump(const Duration(milliseconds: 20));
        }
      });
      expect(sample, findsOneWidget);
      expect(find.byType(CakePlaceScreen), findsNothing);
      await capture(tester, 'cake-place-home-${brightness.name}');
      await tester.pumpWidget(const SizedBox());

      await boot(
        tester,
        (state) => HybridApp.native['/games/cake-place']!(state),
        brightness: brightness,
      );
      expect(find.byType(PlaceTable), findsOneWidget);
      await capture(tester, 'cake-place-game-${brightness.name}');

      await tester.tap(find.byIcon(Icons.school_outlined).first);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('lesson-text')), findsOneWidget);
      await capture(tester, 'cake-place-lesson-${brightness.name}');
    });
  }

  testWidgets('guess word fits short screen and large text', (tester) async {
    final day = DateTime(2026, 12, 20, 12);
    await boot(
      tester,
      (state) => GuessWordScreen(state: state, locale: 'ru', now: () => day),
      logicalSize: const Size(360, 640),
      textScale: 1.3,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('card solitaire fits short screen and large text', (
    tester,
  ) async {
    await boot(
      tester,
      (state) => CardSolitaireScreen(state: state),
      logicalSize: const Size(360, 640),
      textScale: 1.3,
    );
    expect(find.byKey(const Key('klondike-stock')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
