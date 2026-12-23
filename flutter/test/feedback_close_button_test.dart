import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:psygames_flutter/shell/feedback_screen.dart';
import 'package:psygames_flutter/shell/screen_ui.dart';

import 'support/real_fonts.dart';

/// Выход из BugFix виден и нажимается, а шапка остаётся прежней (24.12.2026).
/// Кадры: `--dart-define=CLOSE_SHOTS=<каталог>`.
const shots = String.fromEnvironment('CLOSE_SHOTS');

void main() {
  Finder key(String k) => find.byKey(ValueKey(k));

  setUpAll(() async {
    await loadRoboto();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  for (final (label, width, scale, word) in const [
    ('Закрыть', 390.0, 1.0, true),
    ('Закрыть', 393.0, 1.35, true),
    ('Закрыть', 320.0, 1.3, true),
    ('Schließen', 320.0, 1.3, true),
    ('Закрыть', 320.0, 2.0, false),
  ]) {
    testWidgets('BugFix exit: $label $width x$scale', (t) async {
      PackageInfo.setMockInitialValues(
        appName: 'PsyGames',
        packageName: 'com.psygames.app',
        version: '2.75.12',
        buildNumber: '183',
        buildSignature: '',
      );
      t.view.physicalSize = Size(width, 460) * 2;
      t.view.devicePixelRatio = 2;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      ScreenUi.model(FeedbackHost.route).value = {
        'open': true,
        'messenger': true,
        'title': 'BugFix',
        'close': label,
        'dialog': {
          'bubbles': [
            {'key': 'a', 'me': true, 'sender': 'Вы', 'text': 'напиши ответ'},
            {
              'key': 'b',
              'me': false,
              'sender': 'Команда PsyGames',
              'text': 'привет',
            },
          ],
        },
      };
      final navigator = GlobalKey<NavigatorState>();
      final frame = GlobalKey();
      await t.runAsync(() async {
        await t.pumpWidget(
          RepaintBoundary(
            key: frame,
            child: MaterialApp(
              navigatorKey: navigator,
              debugShowCheckedModeBanner: false,
              theme: ThemeData(fontFamily: 'Roboto'),
              home: const SizedBox(),
            ),
          ),
        );
        navigator.currentState!.push(FeedbackHost.sheetRoute());
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        final art = t.widget<Container>(key('feedback-crystal-header'));
        await precacheImage(
          (art.decoration! as BoxDecoration).image!.image,
          frame.currentContext!,
        );
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
      });

      final close = key('feedback-close');
      final box = t.getRect(close);
      final header = t.getRect(key('feedback-crystal-header'));
      // 48 кнопка + поля 4 и 4 + отступы 2 и 4: каркас шапки прежний.
      if (scale == 1) expect(header.height, 62);
      expect(close.hitTestable(), findsOneWidget);
      expect(box.height, greaterThanOrEqualTo(44));
      expect(box.width, greaterThanOrEqualTo(44));
      expect(header.contains(box.topLeft), isTrue);
      expect(header.contains(box.bottomRight), isTrue);
      expect(find.text(label), word ? findsOneWidget : findsNothing);
      final semantics = t.ensureSemantics();
      await t.pump();
      expect(find.bySemanticsLabel(label), findsOneWidget);
      semantics.dispose();
      expect(
        t.renderObject<RenderParagraph>(find.text('BugFix')).didExceedMaxLines,
        isFalse,
      );
      final style = t.widget<FilledButton>(close).style!;
      final back = style.backgroundColor!.resolve({})!.computeLuminance();
      final front = style.foregroundColor!.resolve({})!.computeLuminance();
      expect((front + .05) / (back + .05), greaterThan(4.5));

      if (shots.isNotEmpty) {
        await t.runAsync(() async {
          final image =
              await (frame.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$shots/close-${width.toInt()}-$scale-${label.length}.png')
              .writeAsBytesSync(png!.buffer.asUint8List());
        });
      }
      await t.tap(close);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(key('feedback-messenger'), findsNothing);
      expect(t.takeException(), isNull);
    });
  }
}
