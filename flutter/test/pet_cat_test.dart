import 'dart:async';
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
import 'package:psygames_flutter/shell/tab_chrome.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:synapse_pet/synapse_pet.dart';

/// ВЕКТОРНЫЙ СИНАПС В PSYGAMES: облик считается из записей об уходе, цвет и вещь — из магазина,
/// на экране «Питомец» он живёт сам и отвечает на уход, а старые имена состояний переводятся в движения набора.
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
    expect(PetCat.look(s), SynapseLook.neutral.copyWith(age: SynapseAge.kitten), reason: 'новый человек получает котёнка');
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
    expect(await after(100, 3), closeTo(1, .01), reason: 'журнал полон');
    await s.set(PetCat.mealsKey, ms([for (var d = 100; d < 400; d++) day0.add(Duration(days: d))]));
    at(const Duration(days: 399, hours: 1));
    expect(PetCat.look(s).weight, 0, reason: 'вытесненные дни — не голод');
    await s.remove(PetCat.mealsKey);
    at(const Duration(days: 21));
    final wild = PetCat.look(s);
    expect(wild.weight, closeTo(-1, 1e-6));
    expect((wild.dirt, wild.sad), (1, 1));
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

  test('🔴 у прежнего игрока шкала ласки после обновления полная, а дальше убывает', () async {
    final s = await open({PetCat.sinceKey: '${day0.subtract(const Duration(days: 20)).millisecondsSinceEpoch}'});
    double love() => PetCat.care(s, PetCat.now()).need(SynapseNeed.love, PetCat.now());
    await PetCat.begin(s);
    expect(love(), 1);
    expect(PetCat.look(s).age, SynapseAge.adult);
    at(const Duration(days: 1));
    final later = love();
    expect(later, lessThan(1));
    await PetCat.begin(s);
    expect(love(), later, reason: 'второй запуск шкалу не пополняет');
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

  test('🔴 «Поиграть» с котом снимает грусть без партии и не мешает следующей', () async {
    final s = await open({});
    await PetCat.begin(s);
    at(const Duration(days: 7));
    expect(PetCat.look(s).sad, 1);
    final fun = PetCat.care(s, PetCat.now()).need(SynapseNeed.fun, PetCat.now());
    await PetCat.play(s);
    expect(PetCat.look(s).sad, 0);
    expect(PetCat.care(s, PetCat.now()).need(SynapseNeed.fun, PetCat.now()), greaterThan(fun));
    expect(s.get('psygames_sessions'), isNull, reason: 'игра с котом — не партия');
    at(const Duration(days: 14));
    expect(PetCat.look(s).sad, 1, reason: 'через неделю снова скучает');
  });

  test('🔴 пять раз поел — в лоток; счёт живёт между днями и при полном журнале', () async {
    // Журнал уже полон: длина не меняется, а кормёжки считаются.
    final log = [for (var i = 300; i > 0; i--) day0.subtract(Duration(days: i))];
    final s = await open({PetCat.mealsKey: ms(log)});
    Future<SynapseEvent> feed(int day, {int times = 1}) async {
      for (var i = 0; i < times; i++) {
        log..removeAt(0)..add(day0.add(Duration(days: day, seconds: i)));
      }
      at(Duration(days: day, minutes: 1));
      await s.set(PetCat.mealsKey, ms(log));
      return PetCat.settle(s);
    }

    for (final round in [0, 1]) {
      for (var i = 0; i < 4; i++) {
        expect(await feed(round * 5 + i), SynapseEvent.fed, reason: 'кормёжка ${i + 1}');
      }
      expect(await feed(round * 5 + 4), SynapseEvent.filled);
    }
    expect(await feed(20, times: 3), SynapseEvent.fed);
    expect(await feed(21, times: 2), SynapseEvent.filled, reason: 'кормили, пока он жевал');
    await s.set(PetCat.bellyKey, 'сломано');
    expect(await feed(22), SynapseEvent.fed);
  });

  test('испорченная память кота не роняет', () async {
    final s = await open({
      PetCat.mealsKey: '{"a":',
      PetCat.sinceKey: 'вчера',
      'psygames_cosmetics_equipped_free': '{"coat":',
      'psygames_active_profile': 'free',
      'psygames_pet_washed_at': 'NaN',
      'psygames_sessions': '[{"timestamp":',
      'psygames_pet_acc': 'crown',
    });
    expect(PetCat.look(s), SynapseLook.neutral);
    await s.set(PetCat.mealsKey, '[null,"x",-5,1e40]');
    expect(PetCat.look(s).weight, 0);
  });

  test('цвет — только купленный и надетый, у каждого профиля свой; вещь общая', () async {
    final s = await open({
      'psygames_pet_acc': 'glasses',
      'psygames_active_profile': 'free',
      'psygames_cosmetics_equipped_free': '{"coat":"coat_ginger"}',
      'psygames_cosmetics_equipped_chess': '{"coat":"coat_нет"}',
      // Старый ключ прошлой пробной сборки цвета больше не даёт.
      'psygames_pet_coat': '${SynapseCoats.pink.toARGB32()}',
    });
    expect(PetCat.look(s).coat, SynapseCoats.ginger);
    expect(PetCat.look(s).wear, 'glasses');
    await s.set('psygames_active_profile', 'chess');
    expect(PetCat.look(s).coat, PetCat.profileCoats['chess']);
    await s.set('psygames_active_profile', 'women');
    expect(PetCat.look(s).coat, PetCat.profileCoats['women']);
  });

  test('🔴 цвета магазина и кота — одни и те же, и стоят не меньше месяца игры', () {
    final shop = jsonDecode(File('assets/shop.json').readAsStringSync()) as Map;
    final coats = {
      for (final c in shop['cosmetics'] as List)
        if ((c as Map)['type'] == 'coat') c['id']: c,
    };
    expect(coats.keys.toSet(), PetCat.shopCoats.keys.toSet());
    for (final e in PetCat.shopCoats.entries) {
      final hex = (e.value.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0');
      expect(coats[e.key]!['value'], '#$hex', reason: e.key);
      expect(coats[e.key]!['cost'], greaterThanOrEqualTo(6000));
    }
    final ids = Profiles.parse(File('assets/profiles.json').readAsStringSync()).list.map((p) => p.id);
    expect(ids, containsAll(PetCat.profileCoats.keys));
  });

  test('🔴 каждое состояние кадров переводится в движение, которое есть в наборе', () async {
    final states = {
      for (final f in Directory('../frontend/assets/images/pet/cat').listSync())
        RegExp(r'^(.+?)\d+\.webp$').firstMatch(f.uri.pathSegments.last)?[1],
    }..remove(null);
    expect(states.length, greaterThan(30));
    final motions = {
      for (final st in states) PetCat.motionOf(PetCat.stateOfFrame('/assets/images/pet/cat/${st}0.webp')!),
      ...SynapseLife.loops.keys,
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
    // Читает все движения набора: на занятом маке это дольше обычных 30 секунд.
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('🔴 экран «Питомец»: ручных трюков и выбора цвета нет, кот живёт сам и отвечает на уход', (t) async {
    L.useForTest('ru', (jsonDecode(File('assets/l10n/ru.json').readAsStringSync()) as Map).cast<String, String>());
    Profiles.useForTest(Profiles.parse(File('assets/profiles.json').readAsStringSync()));
    ScreenUi.reset();
    final js = <String>[];
    ScreenUi.run = (x) async => js.add(x);
    addTearDown(ScreenUi.reset);
    PetCat.now = () => DateTime(2026, 12, 30, 14);
    final s = await open({'psygames_active_profile': 'free', 'psygames_tokens_v1': '{"free":500}'});
    await PetCat.begin(s);
    t.view.physicalSize = const Size(780, 1700);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    Widget page({bool active = true}) =>
        MaterialApp(home: Scaffold(body: PetScreen(origin: 'http://127.0.0.1:1', state: s, active: active)));
    await t.pumpWidget(page());
    Finder key(String k) => find.byKey(ValueKey(k));
    for (var i = 0; i < 80 && key('pet-frames-cat').evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
    String motion() => t.widget<PetFrames>(key('pet-frames-cat')).motion!;
    expect(find.byWidgetPredicate((w) => '${w.key}'.contains('pet-trick-') || '${w.key}'.contains('pet-coat-')), findsNothing);
    expect(motion(), 'idle');
    final seen = <String>{};
    for (var i = 0; i < 90; i++) {
      await t.pump(const Duration(seconds: 1));
      seen.add(motion());
    }
    expect(seen.length, greaterThanOrEqualTo(5), reason: '$seen');
    // Уход прерывает сценку, играется целиком, потом радость.
    final model = ScreenUi.model('/pet');
    model.value = {'portrait': {'state': 'wiggle'}};
    for (var i = 0; i < 40 && motion() != 'stroke'; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 10));
    }
    expect(motion(), 'stroke');
    await t.pump(const Duration(milliseconds: 4300));
    expect(motion(), 'stroke');
    await t.pump(const Duration(milliseconds: 1000));
    expect(motion(), 'happy');
    model.value = {'portrait': {'state': 'idle'}};
    await t.ensureVisible(key('pet-feed'));
    await t.tap(key('pet-feed'));
    await t.pump(const Duration(seconds: 2));
    await t.tap(key('pet-feed'));
    expect(js.where((x) => x.contains('.feed()')), hasLength(2));
    // «Поиграть»: кот гоняет шарик здесь же, потом прыгает; другой экран не открылся, веб не позван.
    js.clear();
    final opened = <String>[];
    final wasOpen = TabChromeHost.open;
    TabChromeHost.open = opened.add;
    addTearDown(() => TabChromeHost.open = wasOpen);
    await t.ensureVisible(key('pet-care-play'));
    await t.tap(key('pet-care-play'));
    await t.pump(const Duration(milliseconds: 100));
    expect(motion(), 'play');
    await t.tap(key('pet-care-play')); // второе нажатие игру не сбивает
    await t.pump(const Duration(milliseconds: 4000));
    expect(motion(), 'play');
    await t.pump(const Duration(milliseconds: 600));
    expect(motion(), 'jump');
    expect([...opened, ...js], isEmpty);
    expect(s.get(PetCat.playedKey), isNotNull);
    // Поверх открыта игра — кот замер и празднует не за её спиной, а когда человек вернулся.
    await t.pump(const Duration(seconds: 30));
    final nav = Navigator.of(t.element(key('pet-frames-cat')));
    unawaited(nav.push(PageRouteBuilder<void>(opaque: false, pageBuilder: (_, _, _) => const SizedBox())));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await s.set('psygames_sessions', jsonEncode([{'game_type': 'corsi', 'timestamp': PetCat.now().toUtc().toIso8601String()}]));
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 500));
      expect(motion(), 'idle');
    }
    nav.pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.pump();
    expect(motion(), 'happy', reason: 'рад, что поиграли');
    // Экран закрыли — кот замер.
    await t.pumpWidget(page(active: false));
    await t.pump(const Duration(seconds: 8));
    final still = motion();
    await t.pump(const Duration(seconds: 30));
    expect(motion(), still);
    expect(t.takeException(), isNull);
  });

  testWidgets('в круглой рамке и целиком кот держит размер кнопки', (t) async {
    final s = await open({});
    await t.pumpWidget(MaterialApp(home: Center(child: GamePet(state: s, origin: '', size: 40, mood: PetMood.idle))));
    expect(t.getSize(find.byType(GamePet)), const Size.square(40));
    expect(find.byType(PetCatBody), findsOneWidget);
  });
}
