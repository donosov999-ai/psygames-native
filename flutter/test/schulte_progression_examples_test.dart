import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/schulte/progression.dart';
import 'package:psygames_flutter/games/schulte/progression_levels.dart';
import 'package:psygames_flutter/games/schulte/progression_text.dart';
import 'package:psygames_flutter/games/schulte/progression_widgets.dart';
import 'package:psygames_flutter/shell/l10n.dart';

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
}
