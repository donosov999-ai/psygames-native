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
}
