import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/pet_gem_console.dart';

/// Четыре главных действия питомца обязаны читаться: одно слово — одна строка, кегль один на все.
void main() {
  setUpAll(() async {
    // Тестовый шрифт рисует квадраты шириной в кегль: переносы с ним не те, что на телефоне.
    final root = Platform.environment['FLUTTER_ROOT'] ?? File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
    final dir = Directory('$root/bin/cache/artifacts/material_fonts');
    final loader = FontLoader('Roboto');
    for (final f in ['Roboto-Regular.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']) {
      loader.addFont(File('${dir.path}/$f').readAsBytes().then((b) => ByteData.view(b.buffer)));
    }
    await loader.load();
  });

  final dicts = Directory('assets/l10n').listSync().whereType<File>().where((f) => f.path.endsWith('.json') && f.readAsStringSync().contains('"petStroke"')).toList();

  Future<void> show(WidgetTester t, List<PetAction> actions, double width, {double scale = 1, bool rtl = false}) async {
    t.view.physicalSize = Size(width, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: applyUiTemplate(ThemeData(fontFamily: 'Roboto'), UiTemplate.aurora),
        home: MediaQuery(
          data: MediaQueryData(size: Size(width, 1200), textScaler: TextScaler.linear(scale)),
          child: Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: Scaffold(
              body: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: PetGemConsole(
                    name: const SizedBox(height: 48, child: Center(child: Text('Synapse'))),
                    stage: '1/3',
                    portrait: const SizedBox(),
                    look: const SizedBox(height: 48),
                    actions: actions,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  test('словари на месте', () => expect(dicts, hasLength(L.locales.length + L.beta.length)));

  for (final f in dicts) {
    final lang = f.uri.pathSegments.last.split('.').first;
    final d = (jsonDecode(f.readAsStringSync()) as Map).cast<String, Object?>();
    for (final width in [312.0, 360.0, 430.0]) {
      testWidgets('подписи $lang, экран $width: не режутся, не мельче 11, одного размера', (t) async {
        for (final wash in ['petWash', 'petWashedToday']) {
          final titles = [for (final k in ['petFeed', wash, 'petStroke', 'petPlay']) d[k]! as String];
          await show(t, [
            for (final (i, s) in titles.indexed)
              PetAction(
                id: 'a$i',
                emoji: '🍪',
                title: s,
                semantics: s,
                badge: i == 0 ? '40 ⭐' : null,
                primary: i == 0,
                onTap: () {},
              ),
          ], width, rtl: lang == 'ar');
          expect(t.takeException(), isNull);
          final sizes = <double>{};
          for (final (i, s) in titles.indexed) {
            final text = find.descendant(of: find.byKey(ValueKey('a$i')), matching: find.text(s));
            final p = t.renderObject<RenderBox>(find.descendant(of: text, matching: find.byType(RichText)));
            final rich = t.widget<RichText>(find.descendant(of: text, matching: find.byType(RichText)));
            sizes.add(rich.text.style!.fontSize!);
            expect(p.getMinIntrinsicWidth(double.infinity), lessThanOrEqualTo(p.size.width + .5), reason: '«$s» рвётся посреди слова');
            final button = t.getRect(find.byKey(ValueKey('a$i')));
            final r = t.getRect(text);
            expect(r.top >= button.top && r.bottom <= button.bottom, isTrue, reason: '«$s» вылезает из кнопки');
          }
          expect(sizes, hasLength(1));
          expect(sizes.single, greaterThanOrEqualTo(11));
          debugPrint('$lang $width ${sizes.single} $titles');
        }
      });
    }
  }

  testWidgets('крупный системный шрифт: два ряда, ничего не режется', (t) async {
    await show(t, [
      for (final (i, s) in ['Угостить', 'Помыть', 'Погладить', 'Поиграть'].indexed)
        PetAction(id: 'a$i', emoji: '🍪', title: s, semantics: s, badge: i == 0 ? '40 ⭐' : null, onTap: () {}),
    ], 360, scale: 2);
    expect(t.takeException(), isNull);
    expect(t.getRect(find.byKey(const ValueKey('a2'))).top, greaterThan(t.getRect(find.byKey(const ValueKey('a0'))).top));
  });

  testWidgets('нажатие проходит, а выключенная кнопка молчит', (t) async {
    var taps = 0;
    await show(t, [
      PetAction(id: 'on', emoji: '🍪', title: 'Feed', semantics: 'Feed', badge: '40 ⭐', onTap: () => taps++),
      const PetAction(id: 'off', emoji: '🧼', title: 'All clean', semantics: 'Wash', badge: '✓', onTap: null),
    ], 390);
    await t.tap(find.byKey(const ValueKey('on')));
    await t.tap(find.byKey(const ValueKey('off')));
    expect(taps, 1);
    expect(find.byKey(const ValueKey('on-badge')), findsOneWidget);
  });
}
