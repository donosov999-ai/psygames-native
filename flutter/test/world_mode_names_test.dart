import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/world_loops/catalogue.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import 'support/spatial_frame_capture.dart';

void main() {
  testWidgets('названия режимов не рвутся посреди слова', (t) async {
    // Настоящий шрифт: тестовые буквы-квадраты вдвое шире обычных.
    await SpatialFrameCapture(t, '').prepare();
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(312, 60000);
    addTearDown(t.view.reset);
    for (final lang in const [
      'ru',
      'en',
      'de',
      'es',
      'fr',
      'it',
      'pt',
      'hi',
      'ar',
      'tr',
      'vi',
      'id',
      'pl',
    ]) {
      await L.load(lang);
      final long = [
        for (final mode in worldModes)
          if (RegExp(r'[^ \-–]{8,}').hasMatch(L.t(mode.titleKey))) mode,
      ];
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GameModeList(
                options: [
                  for (final mode in long)
                    (
                      route: mode.route,
                      name: L.t(mode.titleKey),
                      description: '',
                      art: null,
                      icon: Icons.grid_on,
                      level: 1,
                      levelKey: null,
                    ),
                ],
                selectedRoute: long.first.route,
                onSelect: (_) {},
                settingsFor: (_) => () {},
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final torn = <String>[];
      for (final mode in long) {
        final name = L.t(mode.titleKey);
        final text = t.renderObject<RenderParagraph>(
          find.descendant(
            of: find.descendant(
              of: find.byKey(ValueKey('hub-mode-${mode.route}')),
              matching: find.text(name),
            ),
            matching: find.byType(RichText),
          ),
        );
        for (final word in RegExp(r'[^ \-–]+').allMatches(name)) {
          final lines = text
              .getBoxesForSelection(
                TextSelection(baseOffset: word.start, extentOffset: word.end),
              )
              .map((b) => b.top.round())
              .toSet();
          if (lines.length > 1) torn.add('$lang ${word[0]}');
        }
      }
      expect(torn, isEmpty);
      expect(t.takeException(), isNull);
    }
    await L.load('ru');
  });
}
