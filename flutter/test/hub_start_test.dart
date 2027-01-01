import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/hub_start.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Шапка раздела (выбор Дениса 01.01.2027): тропы рядом, забеги тут же. Тропа зовётся по разделу.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const names = {
    '/games/sudoku-hub': ['Тропа Судоку', 'Тропа пазлов', '3D-забеги'],
    '/games/span': ['Тропа памяти', '3D-забеги'],
    '/games/search-hub': ['Тропа поиска', '3D-забеги'],
    '/games/spatial-hub': ['Тропа пространства', '3D-забеги'],
    '/games/sorting-hub': ['Тропа сортировки', '3D-забеги'],
    '/games/counting-hub': ['Тропа счёта', '3D-забеги'],
    '/games/words-hub': ['Тропа слов', '3D-забеги'],
    '/games/chess-hub': ['Тропа шахмат', '3D-забеги'],
    '/games/attention-conflict': ['Тропа внимания', '3D-забеги'],
    '/games/hearing-hub': ['Тропа слуха', '3D-забеги'],
    '/games/languages-hub': ['Тропа языков'],
    '/games/mnemonics-hub': ['Тропа мнемотехники', '3D-забеги'],
    '/games/relaxation-hub': ['Тропа релаксации', '3D-забеги'],
  };
  final start = find.byType(HubStart);
  setUpAll(() => L.load('ru'));

  Future<void> open(WidgetTester t, String hub, {Size size = const Size(402, 1400), double text = 1, TextDirection way = TextDirection.ltr}) async {
    SharedPreferences.setMockInitialValues({'language': L.ui, 'psygames_active_profile': 'free'});
    final state = await SharedState.open();
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      builder: (context, child) => Directionality(
        textDirection: way,
        child: MediaQuery.withClampedTextScaling(minScaleFactor: text, maxScaleFactor: text, child: child!),
      ),
      home: HybridApp.native[hub]!(state),
    ));
    await t.pumpAndSettle();
  }

  for (final MapEntry(key: hub, value: titles) in names.entries) {
    testWidgets('$hub: ${titles.join(', ')}', (t) async {
      await open(t, hub);
      expect([for (final way in [...t.widget<HubStart>(start).trails, ...t.widget<HubStart>(start).runs]) way.title], titles);
      expect(find.byKey(const ValueKey('hub-gradient-header')), findsNothing);
      // Во втором месте тех же входов нет: сетка — только игры.
      for (final way in [...t.widget<HubStart>(start).trails, ...t.widget<HubStart>(start).runs]) {
        expect(find.byKey(ValueKey('hub-card-${way.route}')), findsOneWidget);
        expect(
          find.descendant(of: find.byKey(ValueKey('hub-icon-${way.route}')), matching: find.byType(Image)),
          findsOneWidget,
          reason: '${way.title}: в шапке обложка, а не значок',
        );
      }
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('пока ищут, шапки нет, а тропа лежит в найденном', (t) async {
    await open(t, '/games/search-hub');
    await t.enterText(find.byKey(const ValueKey('hub-search')), 'тропа');
    await t.pumpAndSettle();
    expect(start, findsNothing);
    expect(find.byKey(const ValueKey('hub-card-/games/search-trail')), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('hub-search')), '');
    await t.pumpAndSettle();
    expect(start, findsOneWidget);
  });

  for (final (lang, width, text, way) in [
    ('de', 320.0, 1.0, TextDirection.ltr),
    ('ar', 320.0, 1.3, TextDirection.rtl),
    ('fr', 375.0, 1.5, TextDirection.ltr),
    ('ru', 320.0, 2.0, TextDirection.ltr),
  ]) {
    testWidgets('$lang, ширина $width, шрифт $text×: ничего не вылезает', (t) async {
      await L.load(lang);
      addTearDown(() => L.load('ru'));
      for (final hub in names.keys) {
        await open(t, hub, size: Size(width, 2400), text: text, way: way);
        expect(t.takeException(), isNull, reason: hub);
        expect(start, findsOneWidget, reason: hub);
      }
    });
  }

  test('надписи читаются на цветах всех разделов', () {
    for (final color in const [
      Color(0xFF84CC16), Color(0xFFF59E0B), Color(0xFFEC4899), Color(0xFF0891B2), Color(0xFF3B2F7A),
    ]) {
      final back = HubStart.readable(color).computeLuminance();
      expect(1.05 / (back + .05), greaterThanOrEqualTo(4.5), reason: '$color');
    }
    expect(HubStart.readable(const Color(0xFF3B2F7A)), const Color(0xFF3B2F7A), reason: 'тёмный не трогаем');
  });
}
