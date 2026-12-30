import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/pet_screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/screen_ui.dart';
import 'package:psygames_flutter/shell/walking_pet.dart' show PetFrames;
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/pilot_press_response.dart' show uiMotionPilot;

/// 🔴 «ПИТОМЕЦ» НА FLUTTER РИСУЕТ МОДЕЛЬ ВЕБА (задача d1e147b0).
///
/// Образец выгружает веб-проба `pet-host-model.test.tsx` с настоящего экрана.
///   Портрет: кадры текущего действия из описаний веба (`PetFrames`); «ест» — с лакомством у рта.
///   Рост, облики (выбранный — фиолетовой рамкой 2, запертый — с замком), уровень, совет, шкалы — строками модели.
///   Нажатия — действия веба: угостить (после кормления — нельзя), помыть, погладить, поиграть, облик,
///   совет, имя (правка на месте и «✓»), «назад».
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final js = <String>[];
  Map<String, Object?> load(String f) => (jsonDecode(File('test/fixtures/$f').readAsStringSync()) as Map).cast<String, Object?>();
  const route = PetScreen.route;

  setUp(() {
    ScreenUi.reset();
    js.clear();
    ScreenUi.run = (s) async => js.add(s);
  });

  Future<void> mount(WidgetTester t, Map<String, Object?>? m) async {
    t.view.physicalSize = const Size(780, 6000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    ScreenUi.model(route).value = m;
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: PetScreen(origin: 'http://127.0.0.1:1'))));
    await t.pump();
  }

  Finder key(String k) => find.byKey(ValueKey(k));
  Map<String, Object?> part(Map<String, Object?> m, String k) => (m[k]! as Map).cast<String, Object?>();
  List<Map<String, Object?>> list(Object? v) => [for (final x in (v as List? ?? const [])) (x as Map).cast<String, Object?>()];

  testWidgets('без модели — ожидание', (t) async {
    await mount(t, null);
    expect(key('pet-screen-loading'), findsOneWidget);
  });

  testWidgets('Aurora: real page enters once; action-model refresh does not replay', (t) async {
    t.view.physicalSize = const Size(780, 6000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final m = load('pet_model.json');
    ScreenUi.model(route).value = m;
    Future<void> show(bool active) => t.pumpWidget(MaterialApp(
      theme: applyUiTemplate(ThemeData.dark(), UiTemplate.aurora),
      home: Scaffold(body: PetScreen(origin: 'http://127.0.0.1:1', active: active)),
    ));
    final effect = key('pet-materialization-light');
    await show(false);
    expect(effect, findsNothing);
    await show(true);
    expect(effect, findsOneWidget);
    await t.pump(const Duration(milliseconds: 1050));
    expect(effect, findsNothing);
    ScreenUi.model(route).value = {...m, 'bubble': 'Updated factual message'};
    await t.pump();
    expect(effect, findsNothing);
    expect(key('pet-frames-cat'), findsOneWidget);
    await show(false);
    await show(true);
    expect(effect, findsOneWidget);
    await t.pump(const Duration(milliseconds: 1050));
    expect(t.takeException(), isNull);
  }, skip: !uiMotionPilot);

  testWidgets('портрет, рост, стрелки обликов и реплика без перекрытия', (t) async {
    final m = load('pet_model.json');
    await mount(t, m);
    expect(key('pet-frames-cat'), findsOneWidget);
    final frames = t.widget<PetFrames>(key('pet-frames-cat'));
    expect(frames.spec.uris, (part(part(m, 'portrait'), 'specs')['idle']! as Map)['uris']);
    expect(find.text(m['bubble'] as String), findsOneWidget);
    expect(find.text(m['stageName'] as String), findsOneWidget);
    expect(find.text(part(m, 'growth')['text'] as String), findsOneWidget);
    expect(t.getRect(key('pet-bubble')).top, greaterThanOrEqualTo(t.getRect(key('pet-portrait')).bottom));
    expect(key('pet-skins'), findsNothing);
    expect(key('pet-skin-prev'), findsOneWidget);
    expect(key('pet-skin-next'), findsOneWidget);
    expect(key('pet-growth-stage-1'), findsOneWidget);
    expect(key('pet-growth-stage-2'), findsOneWidget);
    expect(key('pet-growth-stage-3'), findsOneWidget);
    expect(find.descendant(of: key('pet-total'), matching: find.text(m['total'] as String)), findsOneWidget);
    expect(find.text(part(m, 'advice')['body'] as String), findsOneWidget);
    for (final k in list(m['skills'])) {
      expect(find.descendant(of: key('pet-skill-${k['key']}'), matching: find.text('${k['value']}')), findsOneWidget);
    }
  });

  testWidgets('🔴 действие веба играет движение кота до конца', (t) async {
    final m = load('pet_model.json');
    await mount(t, m);
    final p = part(m, 'portrait');
    ScreenUi.model(route).value = {
      ...m,
      'portrait': {...p, 'state': 'eat', 'treat': {'emoji': '🐟', 'mouth': {'x': 50, 'y': 40}}},
    };
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    String motion() => t.widget<PetFrames>(key('pet-frames-cat')).motion!;
    await t.pump();
    expect(motion(), 'eat');
    expect(key('pet-treat'), findsNothing, reason: 'у векторного кота своя миска');
    ScreenUi.model(route).value = {...m, 'portrait': {...p, 'state': 'groom', 'treat': null}};
    await t.pump();
    await t.pump();
    expect(motion(), 'bath');
    ScreenUi.model(route).value = {...m, 'portrait': {...p, 'state': 'idle', 'treat': null}};
    await t.pump(const Duration(seconds: 3));
    expect(motion(), 'bath', reason: 'движение доигрывает, даже если страница уже вернулась в покой');
    await t.pump(const Duration(seconds: 3));
    expect(motion(), 'happy', reason: 'вымыли — радуется');
  });

  testWidgets('🔴 забота, облик, совет, «назад» — действия веба; накормленный «Угостить» молчит', (t) async {
    final m = load('pet_model.json');
    m['skins'] = [for (final sk in list(m['skins'])) {...sk, 'locked': false}];
    await mount(t, m);
    await t.tap(key('pet-feed'));
    for (final c in list(m['care'])) {
      if (c['enabled'] == true) await t.tap(key('pet-care-${c['id']}'));
    }
    await t.tap(key('pet-skin-next'));
    await t.tap(key('pet-advice'));
    await t.tap(key('pet-back'));
    expect(js, [
      contains('["/pet"].feed()'),
      contains('["/pet"].wash()'),
      contains('["/pet"].stroke()'),
      contains('["/pet"].play()'),
      contains('["/pet"].skin("robot")'),
      contains('["/pet"].advice()'),
      contains('["/pet"].back()'),
    ]);
    js.clear();
    ScreenUi.model(route).value = {
      ...m,
      'feed': {...part(m, 'feed'), 'fed': true},
      'care': [for (final c in list(m['care'])) c['id'] == 'wash' ? {...c, 'enabled': false} : c],
    };
    await t.pump();
    await t.tap(key('pet-feed'));
    await t.tap(key('pet-care-wash'));
    expect(js, isEmpty, reason: 'накормлен и помыт сегодня — кнопки молчат');
  });

  testWidgets('запертый облик видно, но он не сохраняется', (t) async {
    final m = load('pet_model.json');
    m['skins'] = [
      for (final skin in list(m['skins']))
        if (skin['id'] == 'robot') {...skin, 'locked': true} else skin,
    ];
    await mount(t, m);
    await t.tap(key('pet-skin-next'));
    await t.pump();
    expect(key('pet-preview-robot'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsWidgets);
    expect(js, isEmpty);
    await t.tap(key('pet-skin-prev'));
    await t.pump();
    expect(key('pet-frames-cat'), findsOneWidget);
    expect(js.single, contains('.skin("cat")'));
  });

  testWidgets('реплика исчезает и обычное обновление её не возвращает', (t) async {
    final m = {...load('pet_model.json'), 'bubble': 'Привет!'};
    await mount(t, m);
    final portrait = t.getRect(key('pet-portrait'));
    await t.pump(const Duration(seconds: 4));
    expect(key('pet-bubble'), findsOneWidget);
    ScreenUi.model(route).value = {...m, 'level': '7'};
    await t.pump(const Duration(seconds: 1));
    expect(key('pet-bubble'), findsNothing);
    expect(t.getRect(key('pet-portrait')), portrait);
    await t.tap(key('pet-synapse-next'));
    await t.pump();
    expect(key('pet-bubble'), findsOneWidget);
  });

  testWidgets('ранг Кибермозг открывает лестницу с порогами', (t) async {
    final m = load('pet_model.json');
    final rules = jsonDecode(File('assets/stats_rules.json').readAsStringSync()) as Map;
    m['profileRank'] = {
      'level': 10,
      'title': 'Кибермозг',
      'balance': 7000,
      'progress': 0.0,
      'thresholds': rules['levelThresholds'],
    };
    await mount(t, m);
    expect(find.descendant(of: key('pet-level'), matching: find.text('Кибермозг')), findsOneWidget);
    await t.tap(key('pet-level'));
    await t.pumpAndSettle();
    expect(key('pet-rank-ladder'), findsOneWidget);
    final scroll = find.descendant(of: key('pet-rank-ladder'), matching: find.byType(Scrollable));
    await t.scrollUntilVisible(find.text('7000 ⭐'), 300, scrollable: scroll);
    expect(find.text('7000 ⭐'), findsOneWidget);
    expect(t.widget<ListTile>(key('pet-rank-10')).selected, isTrue);
    await t.scrollUntilVisible(key('pet-rank-100'), 350, scrollable: scroll, maxScrolls: 120);
    expect(find.text(L.t('levelTitle100')), findsOneWidget);
    expect(find.text('137050 ⭐'), findsOneWidget);
  });

  testWidgets('🔴 имя: тап — правка на месте с текущим именем; «✓» — saveName(текст)', (t) async {
    final m = load('pet_model.json');
    await mount(t, m);
    await t.tap(key('pet-name'));
    await t.pump();
    final field = t.widget<TextField>(key('pet-name-field'));
    expect(field.controller!.text, m['nameRaw']);
    expect(field.maxLength, m['nameMax']);
    await t.enterText(key('pet-name-field'), 'Мурзик');
    await t.tap(key('pet-name-save'));
    await t.pump();
    expect(js.single, contains('["/pet"].saveName("Мурзик")'));
    expect(key('pet-name-field'), findsNothing);
  });
}
