import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/game_hud.dart';
import 'package:psygames_flutter/shell/l10n.dart';

void main() {
  setUp(() async => L.load('ru'));

  Future<void> show(
    WidgetTester t, {
    required double width,
    required int value,
  }) {
    return t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GameHud(
                    aurora: true,
                    items: [
                      HudItem(
                        label: L.t('level'),
                        value: '12',
                        icon: Icons.flag_outlined,
                        widthSample: '888',
                      ),
                      HudItem(
                        label: L.t('round'),
                        value: '5/20',
                        icon: Icons.numbers,
                        widthSample: '888',
                      ),
                      HudItem(
                        label: L.t('hud_correct'),
                        value: '3',
                        icon: Icons.check,
                        widthSample: '888',
                      ),
                      HudItem(
                        label: L.t('reaction'),
                        value: '$value',
                        icon: Icons.bolt,
                        widthSample: '888',
                      ),
                    ],
                  ),
                  const SizedBox(key: Key('field-probe'), height: 100),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets(
    'standard and compact spacing both keep one row when counters widen',
    (t) async {
      for (final (width, stage) in [(610.0, 'standard'), (410.0, 'compact')]) {
        await show(t, width: width, value: 9);
        final row = find.byKey(Key('game-hud-$stage'));
        expect(row, findsOneWidget);
        final before = t.getRect(find.byKey(const Key('field-probe')));
        await show(t, width: width, value: 101);
        expect(row, findsOneWidget);
        final reaction = t.getCenter(find.text('101'));
        final round = t.getCenter(find.text('5/20'));
        expect(reaction.dy, round.dy);
        expect(t.getRect(find.byKey(const Key('field-probe'))), before);
        expect(find.byKey(const Key('game-hud-more')), findsNothing);
        expect(t.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'tight HUD retains priority counters and exposes the rest through More',
    (t) async {
      await show(t, width: 260, value: 101);
      expect(find.byKey(const Key('game-hud-overflow')), findsOneWidget);
      expect(find.text('5/20'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('101'), findsNothing);
      final more = find.byKey(const Key('game-hud-more'));
      expect(t.getSize(more), const Size(48, 48));
      expect(
        t.widget<IconButton>(more).icon,
        isA<Icon>().having((icon) => icon.size, 'visible size', 22),
      );
      final before = t.getRect(find.byKey(const Key('field-probe')));
      await show(t, width: 260, value: 801);
      expect(t.getRect(find.byKey(const Key('field-probe'))), before);
      // Tap outside the painted glyph, inside the 48 × 48 touch target.
      await t.tapAt(t.getRect(more).topLeft + const Offset(3, 3));
      await t.pumpAndSettle();
      expect(find.text(L.t('hudPanelTitle')), findsOneWidget);
      expect(find.byKey(const Key('aurora-game-panel')), findsOneWidget);
      expect(find.text('${L.t('reaction')}: 801'), findsOneWidget);
      await t.tap(find.text(L.t('close')));
      await t.pumpAndSettle();
      expect(t.getRect(find.byKey(const Key('field-probe'))), before);
      expect(t.takeException(), isNull);
    },
  );

  // Дефект 31.12.2026: у счётчика без образца ширины было место на три цифры,
  // и вместо «0/12» игрок видел «0…».
  for (final value in ['0/12', '3/15', '0/60', '0 / 4', '120 / 500', '12500']) {
    testWidgets('число «$value» в значке видно целиком', (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: GameHud(
                aurora: true,
                items: [
                  HudItem(label: L.t('level'), value: '1', icon: Icons.flag),
                  HudItem(
                    key: const Key('chip'),
                    label: 'счёт',
                    value: value,
                    icon: Icons.style,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final text = find.text(value);
      expect(
        t.renderObject<RenderParagraph>(text).didExceedMaxLines,
        isFalse,
      );
      final chip = t.getRect(find.byKey(const Key('chip')));
      final shown = t.getRect(text);
      expect(shown.left, greaterThanOrEqualTo(chip.left));
      expect(shown.right, lessThanOrEqualTo(chip.right));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('счёт в значке крупный и не двигает соседей', (t) async {
    Future<Rect> chip(String value) async {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: GameHud(
                aurora: true,
                items: [
                  HudItem(label: L.t('level'), value: '1', icon: Icons.flag),
                  HudItem(
                    key: const Key('chip'),
                    label: 'счёт',
                    value: value,
                    icon: Icons.style,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      // Полный размер шрифта: образец ширины вместил счёт, сжимать не пришлось.
      expect(
        t.getSize(find.text(value)).width,
        moreOrLessEquals(t.getRect(find.text(value)).width, epsilon: .5),
      );
      return t.getRect(find.byKey(const Key('chip')));
    }

    final before = await chip('9/12');
    expect(await chip('10/12'), before);
  });

  // «Фонемы», «Тоны», «Диктант»: в одном значке раунд и уровень.
  testWidgets('раунд вместе с уровнем виден целиком на 18 языках и узком экране', (t) async {
    addTearDown(() => L.load('ru'));
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    // Настоящий шрифт: у пробного каждая буква шириной с иероглиф. Проба последняя —
    // шрифт остаётся до конца файла.
    final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    await t.runAsync(() async {
      final roboto = FontLoader('Roboto');
      for (final weight in ['Regular', 'Bold', 'Black']) {
        final bytes = await File('$fonts/Roboto-$weight.ttf').readAsBytes();
        roboto.addFont(Future.value(bytes.buffer.asByteData()));
      }
      await roboto.load();
    });
    final cut = <String>[];
    for (final lang in [...L.locales, ...L.beta.keys]) {
      await t.runAsync(() => L.load(lang));
      for (final width in [320.0, 390.0]) {
        t.view.physicalSize = Size(width, 700);
        final value = '12/12 · ${L.t('label_level_short')}12';
        await t.pumpWidget(MaterialApp(
          key: ValueKey('$lang$width'),
          home: Scaffold(
            body: GameHud(
              aurora: true,
              items: [
                HudItem(label: L.t('round'), value: value, icon: Icons.numbers),
                HudItem(label: L.t('hud_correct'), value: '12', icon: Icons.check),
              ],
            ),
          ),
        ));
        if (t.renderObject<RenderParagraph>(find.text(value)).didExceedMaxLines) {
          cut.add('$lang, ${width.toInt()}: «$value»');
        }
      }
    }
    expect(cut, isEmpty);
  });
}
