import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/game_pet.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/pet_cat.dart';
import 'package:psygames_flutter/shell/pet_screen.dart';
import 'package:psygames_flutter/shell/profiles.dart';
import 'package:psygames_flutter/shell/screen_ui.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/walking_pet.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:synapse_pet/synapse_pet.dart' show SynapseAssets, SynapseCoats, SynapseLook;

/// ВЕКТОРНЫЙ СИНАПС В PSYGAMES: облик считается из записей об уходе, цвет и вещь — из общей памяти,
/// трюки играются на экране «Питомец», а старые имена состояний переводятся в движения набора.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final day0 = DateTime(2026, 12, 1, 9);
  setUp(() => PetCat.now = () => day0);
  tearDown(() => PetCat.now = DateTime.now);

  Future<SharedState> open(Map<String, Object> v) {
    SharedPreferences.setMockInitialValues(v);
    return SharedState.open();
  }

  String ms(Iterable<DateTime> t) => jsonEncode([for (final x in t) x.millisecondsSinceEpoch]);
  void at(Duration d) => PetCat.now = () => day0.add(d);

  test('🔴 вес: две кормёжки в день — норма, дальше толстеет; без еды худеет', () async {
    final s = await open({});
    await PetCat.begin(s);
    expect(PetCat.look(s), SynapseLook.neutral);
    Future<double> after(int days, int meals) async {
      await s.set(PetCat.mealsKey, ms([
        for (var d = 0; d < days; d++)
          for (var i = 0; i < meals; i++) day0.add(Duration(days: d, minutes: i)),
      ]));
      at(Duration(days: days - 1, minutes: meals));
      return PetCat.look(s).weight;
    }

    expect(await after(21, 2), 0);
    expect(await after(1, 5), lessThanOrEqualTo(.1), reason: 'за день не закормить');
    expect(await after(10, 3), closeTo(.52, .03));
    expect(await after(21, 3), closeTo(1, .01));
    expect(PetCat.hintKey(PetCat.look(s)), 'petLook_overfed');
    expect(await after(100, 3), closeTo(1, .01), reason: 'журнал полон');
    await s.set(PetCat.mealsKey, ms([for (var d = 100; d < 400; d++) day0.add(Duration(days: d))]));
    at(const Duration(days: 399, hours: 1));
    expect(PetCat.look(s).weight, 0, reason: 'вытесненные дни — не голод');
    await s.remove(PetCat.mealsKey);
    at(const Duration(days: 21));
    final wild = PetCat.look(s);
    expect(wild.weight, closeTo(-1, 1e-6));
    expect((wild.dirt, wild.sad), (1, 1));
    expect(PetCat.hintKey(wild), 'petLook_hungry');
  });

  test('🔴 обновление не наказывает за прошлое: отсчёт — с первого запуска', () async {
    final s = await open({
      'psygames_pet_washed_at': '${day0.subtract(const Duration(days: 60)).millisecondsSinceEpoch}',
      'psygames_sessions': jsonEncode([{'game_type': 'x', 'timestamp': '2026-01-01T00:00:00.000Z'}]),
    });
    await PetCat.begin(s);
    expect(PetCat.look(s), SynapseLook.neutral);
    final since = s.get(PetCat.sinceKey);
    at(const Duration(days: 3));
    await PetCat.begin(s);
    expect(s.get(PetCat.sinceKey), since, reason: 'начало — один раз');
  });

  test('мытьё и сыгранная партия возвращают вид', () async {
    final s = await open({});
    await PetCat.begin(s);
    at(const Duration(days: 14));
    expect(PetCat.look(s).dirt, 1);
    await s.set('psygames_pet_washed_at', '${PetCat.now().millisecondsSinceEpoch}');
    expect(PetCat.look(s).dirt, 0);
    expect(PetCat.look(s).sad, 1);
    await s.set('psygames_sessions', jsonEncode([
      {'timestamp': '2026-12-01T00:00:00.000Z', 'game_type': 'a'},
      {'game_type': 'b', 'timestamp': PetCat.now().toUtc().toIso8601String(), 'details': {'x': 1}},
    ]));
    expect(PetCat.look(s).sad, 0);
  });

  test('испорченная память кота не роняет', () async {
    final s = await open({
      PetCat.mealsKey: '{"a":',
      PetCat.sinceKey: 'вчера',
      PetCat.coatKey: 'синий',
      'psygames_pet_washed_at': 'NaN',
      'psygames_sessions': '[{"timestamp":',
      'psygames_pet_acc': 'crown',
    });
    expect(PetCat.look(s), SynapseLook.neutral);
    await s.set(PetCat.mealsKey, '[null,"x",-5,1e40]');
    expect(PetCat.look(s).weight, 0);
  });

  test('цвет и купленная вещь', () async {
    final s = await open({'psygames_pet_acc': 'glasses'});
    await PetCat.setCoat(s, SynapseCoats.ginger);
    expect(PetCat.look(s).coat, SynapseCoats.ginger);
    expect(PetCat.look(s).wear, 'glasses');
    await PetCat.setCoat(s, null);
    expect(PetCat.look(s).coat, isNull);
  });

  test('🔴 каждое состояние кадров переводится в движение, которое есть в наборе', () async {
    final states = {
      for (final f in Directory('../frontend/assets/images/pet/cat').listSync())
        RegExp(r'^(.+?)\d+\.webp$').firstMatch(f.uri.pathSegments.last)?[1],
    }..remove(null);
    expect(states.length, greaterThan(30));
    final motions = {
      for (final st in states) PetCat.motionOf(PetCat.stateOfFrame('/assets/images/pet/cat/${st}0.webp')!),
      ...PetCat.pastimes,
    };
    for (final m in motions) {
      final c = await SynapseAssets.provider('assets/synapse/synapse-$m.json').load();
      expect(c.layers, isNotEmpty, reason: m);
    }
    for (final st in states.where((s) => !s!.startsWith('care_') && s != 'idle' && s != 'wake')) {
      expect(PetCat.motionOf(st!), isNot('idle'), reason: 'состояние $st осталось без движения');
    }
    expect(PetCat.stateOfFrame('/assets/images/pet/robot/idle0.webp'), isNull);
    expect(PetCat.stateOfFrame('/assets/assets/images/pet/cat/care_weight3.ab12.webp'), 'idle');
    expect(PetCat.motionOf('wiggle'), 'stroke', reason: '«Погладить» — рука гладит, а не общая радость');
  });

  testWidgets('🔴 экран «Питомец»: трюки, цвет сразу в памяти, кормить можно подряд', (t) async {
    L.useForTest('ru', (jsonDecode(File('assets/l10n/ru.json').readAsStringSync()) as Map).cast<String, String>());
    Profiles.useForTest(Profiles.parse(File('assets/profiles.json').readAsStringSync()));
    ScreenUi.reset();
    final js = <String>[];
    ScreenUi.run = (x) async => js.add(x);
    addTearDown(ScreenUi.reset);
    final s = await open({'psygames_active_profile': 'free', 'psygames_tokens_v1': '{"free":500}'});
    await PetCat.begin(s);
    t.view.physicalSize = const Size(780, 1700);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: PetScreen(origin: 'http://127.0.0.1:1', state: s))));
    Finder key(String k) => find.byKey(ValueKey(k));
    for (var i = 0; i < 80 && key('pet-cat-extras').evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
    PetFrames cat() => t.widget<PetFrames>(key('pet-frames-cat'));
    expect(cat().motion, 'idle');
    // Реплика погасла — кнопки не сдвинулись: иначе палец попадает в соседний трюк.
    expect(key('pet-bubble'), findsOneWidget);
    final dance = t.getTopLeft(key('pet-trick-dance'));
    await t.pump(const Duration(seconds: 13));
    expect(key('pet-bubble'), findsNothing);
    expect(t.getTopLeft(key('pet-trick-dance')), dance);
    for (final m in ['dance', 'work', 'dig', 'lick', 'bath', 'meditate', 'phone', 'toilet']) {
      await t.ensureVisible(key('pet-trick-$m'));
      await t.tap(key('pet-trick-$m'));
      await t.pump();
      expect(cat().motion, m);
      await t.pump(PetCat.cycle(m) + const Duration(milliseconds: 50));
      expect(cat().motion, 'idle');
    }
    await t.ensureVisible(key('pet-coat-mint'));
    await t.tap(key('pet-coat-mint'));
    await t.pump(const Duration(milliseconds: 400));
    expect(PetCat.coat(s), SynapseCoats.mint);
    await t.ensureVisible(key('pet-coat-purple'));
    await t.tap(key('pet-coat-purple'));
    await t.pump(const Duration(milliseconds: 400));
    expect(PetCat.coat(s), isNull);
    await t.ensureVisible(key('pet-feed'));
    await t.tap(key('pet-feed'));
    await t.pump(const Duration(seconds: 2));
    await t.tap(key('pet-feed'));
    expect(js.where((x) => x.contains('.feed()')), hasLength(2));
    await t.pump(const Duration(seconds: 2));
    expect(t.takeException(), isNull);
  });

  testWidgets('в круглой рамке и целиком кот держит размер кнопки', (t) async {
    final s = await open({});
    await t.pumpWidget(MaterialApp(home: Center(child: GamePet(state: s, origin: '', size: 40, mood: PetMood.idle))));
    expect(t.getSize(find.byType(GamePet)), const Size.square(40));
    expect(find.byType(PetCatBody), findsOneWidget);
  });
}
