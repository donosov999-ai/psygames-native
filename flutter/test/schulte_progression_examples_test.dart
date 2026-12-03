import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/schulte/progression.dart';
import 'package:psygames_flutter/games/schulte/progression_levels.dart';
import 'package:psygames_flutter/games/schulte/progression_text.dart';
import 'package:psygames_flutter/games/schulte/progression_widgets.dart';
import 'package:psygames_flutter/games/schulte/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'picture examples show the actual target in all interface languages',
    (tester) async {
      await SchulteProgressionText.load();
      addTearDown(() => L.load('ru'));
      for (final locale in L.locales) {
        await L.load(locale);
        final names = pictureNames();
        final spec = progressionLevel(
          53,
          locale: locale,
          localizedPictures: names,
        )!;
        final board = SequenceBoard(spec, Random(53));
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: SequenceOverview(board: board)),
          ),
        );
        await tester.pump();
        for (var index = 0; index < 3; index++) {
          final name = names[spec.rows.last.signs[index].picture!];
          final target = spec.rows[1].signs[index].glyph;
          expect(
            find.text('$name → $target'),
            findsOneWidget,
            reason: '$locale $index',
          );
        }
        expect(tester.takeException(), isNull, reason: locale);
      }
    },
  );

  testWidgets(
    'picture boards fit compact screens in all locales with large text',
    (tester) async {
      tester.view.physicalSize = const Size(720, 1280);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(() => L.load('ru'));
      for (final locale in L.locales) {
        await L.load(locale);
        SharedPreferences.setMockInitialValues({
          'psygames_schulte_table_progression_level_nzt48': '53',
          'psygames_schulte_table_progression_best_nzt48': '53',
          'psygames_language': locale,
        });
        final state = await SharedState.open();
        LevelLadder.newScreen();
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.7)),
              child: Directionality(
                textDirection: locale == 'ar'
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: child!,
              ),
            ),
            home: SchulteScreen(state: state),
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'setup $locale');
        await tester.tap(find.byKey(const Key('game-start')));
        await tester.pump();
        expect(find.byType(SequenceTile), findsNWidgets(36), reason: locale);
        expect(tester.takeException(), isNull, reason: 'game $locale');
        await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      }
    },
  );

  testWidgets('four-row script selectors fit compact screens in every locale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => L.load('ru'));
    for (final locale in L.locales) {
      await L.load(locale);
      SharedPreferences.setMockInitialValues({
        'psygames_schulte_table_progression_level_nzt48': '51',
        'psygames_schulte_table_progression_best_nzt48': '51',
        'psygames_language': locale,
      });
      final state = await SharedState.open();
      LevelLadder.newScreen();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.7)),
            child: Directionality(
              textDirection: locale == 'ar'
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: child!,
            ),
          ),
          home: SchulteScreen(state: state),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'setup $locale');
      expect(
        find.byKey(const Key('schulte-row-script-3')),
        findsOneWidget,
        reason: locale,
      );
      expect(
        find.byKey(const Key('schulte-row-script-4')),
        findsOneWidget,
        reason: locale,
      );
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
      expect(find.byType(SequenceTile), findsNWidgets(36), reason: locale);
      expect(tester.takeException(), isNull, reason: 'game $locale');
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    }
  });

  testWidgets('both alphabet rows can independently choose the same script', (
    tester,
  ) async {
    await L.load('ru');
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'psygames_schulte_table_progression_level_nzt48': '51',
      'psygames_schulte_table_progression_best_nzt48': '51',
      'psygames_language': 'ru',
    });
    final state = await SharedState.open();
    LevelLadder.newScreen();
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.7)),
          child: child!,
        ),
        home: SchulteScreen(state: state),
      ),
    );
    await tester.pump();
    await tester.pump();
    for (final row in [3, 4]) {
      final picker = find.byKey(Key('schulte-row-script-$row'));
      await tester.ensureVisible(picker);
      await tester.pumpAndSettle();
      await tester.tap(picker);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('العربية').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('العربية').last);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
    final tiles = tester
        .widgetList<SequenceTile>(find.byType(SequenceTile))
        .toList();
    final rows = tiles.first.board.level.rows;
    expect(rows[2].signs, rows[3].signs);
    expect(rows[2].signs.first.glyph, 'ا');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
  });

  testWidgets('speed map fits compact screens in all locales with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => L.load('ru'));
    for (final locale in L.locales) {
      await L.load(locale);
      SharedPreferences.setMockInitialValues({
        'psygames_schulte_table_level_nzt48': '52',
        'psygames_schulte_table_best_nzt48': '58',
        'psygames_schulte_table_stars_nzt48': '{"19":2,"35":3}',
        'psygames_language': locale,
      });
      final state = await SharedState.open();
      LevelLadder.newScreen();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.7)),
            child: Directionality(
              textDirection: locale == 'ar'
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: child!,
            ),
          ),
          home: SchulteScreen(state: state),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.tap(find.byKey(const Key('schulte-mode-speed')));
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull, reason: locale);
      expect(
        find.byKey(const Key('game-start')),
        findsOneWidget,
        reason: locale,
      );
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    }
  });
}
