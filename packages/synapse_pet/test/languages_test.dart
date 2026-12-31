// The bubble in every language of the standard: own labels, no overflow on a narrow phone with large text.
// Frames for a human look: --dart-define=LANGUAGE_FRAMES=<folder> (macOS fonts for zh-Hant, th, ar).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse_pet/synapse_pet.dart';

const _frames = String.fromEnvironment('LANGUAGE_FRAMES');
const _game = {'zh-Hant': '舒爾特方格', 'th': 'ตารางชูลเต', 'ar': 'جداول شولتي'};

void main() {
  test('labels exist in all 18 languages and follow any spelling of the code', () {
    expect(SynapseLabels.all.keys.toSet(), synapseLocales.toSet());
    SynapseLabels.all.forEach((locale, l) {
      expect([l.next, l.close, l.assetError].every((s) => s.trim().isNotEmpty), isTrue, reason: locale);
      if (locale == 'en') return;
      expect(l.next, isNot(SynapseLabels.en.next), reason: locale);
      expect(l.close, isNot(SynapseLabels.en.close), reason: locale);
      expect(l.assetError, isNot(SynapseLabels.en.assetError), reason: locale);
    });
    expect(SynapseLabels.of('zh_Hant').close, '關閉');
    expect(SynapseLabels.of('zh-Hant').close, '關閉');
    expect(SynapseLabels.of('zh_CN').close, '关闭');
    expect(SynapseLabels.of('xx').close, 'Close');
  });

  for (final locale in synapseLocales) {
    testWidgets('$locale bubble fits 320 px at double text size', (t) async {
      final framed = _frames.isNotEmpty && _game.containsKey(locale);
      if (framed) {
        await t.runAsync(() async {
          for (final (family, path) in const [
            ('Latin', '/System/Library/Fonts/Supplemental/Arial.ttf'),
            ('Thai', '/System/Library/Fonts/Supplemental/Sathu.ttf'),
            ('Han', '/System/Library/Fonts/Supplemental/Arial Unicode.ttf'),
          ]) {
            final loader = FontLoader(family)..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
            await loader.load();
          }
        });
      }
      t.view.physicalSize = Size(320, framed ? 420 : 1400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final at = DateTime(2026, 12, 31, 12);
      SessionFact fact(int minute, int score) => SessionFact(
          gameId: 'schulte', outcome: Outcome.won, at: at.add(Duration(minutes: minute)), score: score);
      final c = SynapseController(advisor: Advisor(locale: locale), clock: () => at.add(const Duration(minutes: 9)));
      addTearDown(c.dispose);
      const key = Key('frame');
      await t.pumpWidget(MaterialApp(
        theme: ThemeData(fontFamily: framed ? 'Latin' : null, fontFamilyFallback: framed ? const ['Thai', 'Han'] : null),
        home: MediaQuery(
          data: MediaQueryData(size: t.view.physicalSize, textScaler: TextScaler.linear(framed ? 1 : 2)),
          child: Directionality(
            textDirection: locale == 'ar' ? TextDirection.rtl : TextDirection.ltr,
            child: RepaintBoundary(
              key: key,
              child: Scaffold(
                body: Center(
                  child: SynapsePet(
                    controller: c,
                    animationBuilder: (_, __, ___) =>
                        Image.asset('assets/synapse/images/synapse/head.png', package: null),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
      c.onGameSaved(fact(5, 47), [fact(0, 40), fact(1, 45)],
          game: GameInfo(id: 'schulte', name: _game[locale] ?? 'Schulte', category: 'attention'));
      await t.pump();
      expect(c.current, isNotNull);
      expect(find.text(SynapseLabels.of(locale).close), findsOneWidget);
      expect(find.text(SynapseLabels.of(locale).next), findsOneWidget);
      expect(t.takeException(), isNull);
      if (framed) {
        await t.runAsync(() async {
          for (final e in find.byType(Image).evaluate()) {
            await precacheImage((e.widget as Image).image, e);
          }
        });
        await t.pumpAndSettle();
        await t.runAsync(() async {
          final image = await t.renderObject<RenderRepaintBoundary>(find.byKey(key)).toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$_frames/$locale.png')
            ..parent.createSync(recursive: true)
            ..writeAsBytesSync(png!.buffer.asUint8List());
          image.dispose();
        });
      }
    });
  }
}
