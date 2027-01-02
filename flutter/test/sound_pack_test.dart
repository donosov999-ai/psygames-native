import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_haptics.dart';
import 'package:psygames_flutter/shell/app_look.dart';
import 'package:psygames_flutter/shell/game_effect_audio.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/shop_screen.dart';
import 'package:psygames_flutter/shell/sound_pack.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 🔴 ЗВУКОВОЙ НАБОР ИЗ МАГАЗИНА СЛЫШЕН И ОЩУТИМ (Денис, 02.01.2027: «давай пропишем под них звуки и
/// виброотклики»). Набор меняет тембр и рисунок вибрации, а смысл держит: «верно» — вверх, «ошибка» —
/// вниз и тяжелее. Иначе купивший набор перестаёт понимать, ответил он верно или нет.
Float64List wav(String path) {
  final bytes = File(path).readAsBytesSync();
  final data = ByteData.sublistView(bytes);
  expect(data.getUint32(24, Endian.little), 44100, reason: path);
  return Float64List.fromList([for (var i = 44; i + 1 < bytes.length; i += 2) data.getInt16(i, Endian.little) / 32767]);
}

/// Самое громкое окно 50 мс после среза ниже 300 Гц: низ динамик телефона не играет.
double loudness(Float64List s) {
  final k = 1 / (1 + 2 * math.pi * 300 / 44100);
  var x = 0.0, y = 0.0, acc = 0.0, best = 0.0;
  final p = <double>[];
  for (final v in s) {
    y = k * (y + v - x);
    x = v;
    p.add(y * y);
    acc += p.last;
    if (p.length > 2205) acc -= p[p.length - 2206];
    best = math.max(best, acc);
  }
  return math.sqrt(best / 2205);
}

/// Высота отрезка автокорреляцией, Гц.
double pitch(Float64List s, double from, double to) {
  final w = s.sublist((s.length * from).floor(), (s.length * to).floor());
  var best = 0.0, lag = 0;
  final scores = <int, double>{};
  for (var l = 18; l < 420 && l < w.length ~/ 2; l++) {
    var sum = 0.0;
    for (var i = 0; i + l < w.length; i++) {
      sum += w[i] * w[i + l];
    }
    scores[l] = sum / (w.length - l);
    best = math.max(best, scores[l]!);
  }
  // Первый высокий пик, а не самый высокий: иначе вместо ноты находится её нижняя октава.
  for (var l = 19; l < 419; l++) {
    final v = scores[l];
    if (v != null && v > best * .86 && v >= (scores[l - 1] ?? 0) && v >= (scores[l + 1] ?? 0)) {
      lag = l;
      break;
    }
  }
  return lag == 0 ? 0 : 44100 / lag;
}

class _Heard implements GameSoundBackend {
  _Heard(this.pack, this.log);
  final SoundPack pack;
  final List<String> log;
  @override
  Future<void> play(GameSound sound, double volume, bool Function() current) async => log.add(gameSoundAsset(sound, pack));
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final felt = <String>[];
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() {
    felt.clear();
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') felt.add('${call.arguments}'.split('.').last);
      return null;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    SoundPack.worn.value = null;
  });

  Future<SharedState> memory([Map<String, Object> saved = const {}]) async {
    SharedPreferences.setMockInitialValues({'language': 'ru', 'psygames_active_profile': 'free', ...saved});
    return SharedState.open();
  }

  final shop = [
    for (final item in (jsonDecode(File('assets/shop.json').readAsStringSync()) as Map)['cosmetics'] as List)
      if ((item as Map)['type'] == 'sound') item,
  ];

  test('у каждого набора магазина свои звуки и своя вибрация, и наоборот', () {
    expect({for (final item in shop) item['value']}, {for (final pack in SoundPack.values) pack.value});
    for (final pack in SoundPack.values) {
      for (final sound in GameSound.values) {
        expect(File('assets/${gameSoundAsset(sound, pack)}').existsSync(), isTrue, reason: '${pack.name} ${sound.name}');
      }
    }
    final listed = File('pubspec.yaml').readAsStringSync();
    for (final pack in SoundPack.values) {
      expect(listed, contains('- assets/game_sfx_packs/${pack.name}/'), reason: 'папка не попадёт в сборку');
    }
  });

  test('без набора звуки прежние', () {
    for (final sound in GameSound.values) {
      final asset = gameSoundAsset(sound, null);
      expect(asset, startsWith('game_sfx_pilot/'));
      expect(File('assets/$asset').existsSync(), isTrue);
    }
  });

  test('«верно» идёт вверх, «ошибка» вниз и ниже «верно» — в каждом наборе', () {
    for (final pack in SoundPack.values) {
      final right = wav('assets/${gameSoundAsset(GameSound.correct, pack)}');
      final wrong = wav('assets/${gameSoundAsset(GameSound.wrong, pack)}');
      final (up0, up1) = (pitch(right, .04, .3), pitch(right, .62, .95));
      final (down0, down1) = (pitch(wrong, .04, .26), pitch(wrong, .68, .95));
      expect(up1, greaterThan(up0 * 1.1), reason: '${pack.name}: «верно» $up0 → $up1');
      expect(down1, lessThan(down0 * .95), reason: '${pack.name}: «ошибка» $down0 → $down1');
      expect(down1, lessThan(up1 * .8), reason: '${pack.name}: «ошибка» должна быть ниже «верно»');
    }
  });

  test('набор не громче обычных звуков и не затягивает ответ', () {
    final plain = loudness(wav('assets/${gameSoundAsset(GameSound.correct, null)}'));
    for (final pack in SoundPack.values) {
      for (final sound in GameSound.values) {
        final s = wav('assets/${gameSoundAsset(sound, pack)}');
        final reason = '${pack.name} ${sound.name}';
        expect(loudness(s), lessThan(plain * 1.08), reason: reason);
        expect(s.map((v) => v.abs()).reduce(math.max), lessThan(.95), reason: '$reason: хрип');
        expect(s.length / 44100, lessThan(sound == GameSound.victory ? 1.0 : .45), reason: reason);
      }
      for (final sound in [GameSound.correct, GameSound.wrong, GameSound.victory]) {
        expect(loudness(wav('assets/${gameSoundAsset(sound, pack)}')), greaterThan(plain * .7), reason: '${pack.name} ${sound.name}: не слышно');
      }
    }
  });

  test('вибрация: «ошибка» тяжелее «верно», рисунки у наборов разные', () {
    int force(HapticPattern p) => p.beats.fold(0, (sum, b) => sum + b.strength);
    final seen = <String>{'click|medium|heavy'};
    for (final pack in SoundPack.values) {
      expect(force(pack.miss), greaterThan(force(pack.hit)), reason: pack.name);
      for (final p in [pack.hit, pack.miss, pack.win]) {
        expect(p.gap * (p.beats.length - 1), lessThanOrEqualTo(const Duration(milliseconds: 300)), reason: pack.name);
      }
      String drawn(HapticPattern p) => p.beats.map((b) => b.name).join(',');
      expect(seen.add('${drawn(pack.hit)}|${drawn(pack.win)}|${drawn(pack.miss)}'), isTrue, reason: pack.name);
    }
  });

  test('надетый набор меняет вибрацию ответа, снятый возвращает прежнюю, тумблер глушит', () async {
    final state = await memory();
    final haptics = AppHaptics(state);
    await haptics.miss();
    expect(felt, ['heavyImpact']);
    felt.clear();
    await state.set(SoundPack.key, SoundPack.arcade.value);
    await haptics.miss();
    expect(felt, ['heavyImpact', 'mediumImpact']);
    felt.clear();
    await haptics.hit();
    expect(felt, ['lightImpact', 'mediumImpact']);
    felt.clear();
    await state.set(hapticKey, 'false');
    await haptics.miss();
    expect(felt, isEmpty);
  });

  test('новый ответ обрывает дробь прежнего', () async {
    final haptics = AppHaptics(await memory({SoundPack.key: SoundPack.buzz.value}));
    final first = haptics.miss();
    await haptics.hit();
    await first;
    expect(felt.where((f) => f == 'heavyImpact'), hasLength(1));
    expect(felt.where((f) => f == 'lightImpact'), hasLength(3));
  });

  test('звуковой движок узнаёт о наборе сразу после надевания', () async {
    final state = await memory();
    AppLook.refresh(state);
    expect(SoundPack.worn.value, isNull);
    await state.set(SoundPack.key, SoundPack.crystal.value);
    AppLook.refresh(state);
    expect(SoundPack.worn.value, SoundPack.crystal);
  });

  testWidgets('в магазине набор слышно до покупки и сразу после «Надеть»', (tester) async {
    final heard = <String>[];
    final was = ShopScreen.soundBackend;
    ShopScreen.soundBackend = (pack) => _Heard(pack, heard);
    addTearDown(() => ShopScreen.soundBackend = was);
    tester.view..devicePixelRatio = 1..physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final state = await memory({'psygames_tokens_v1': '{"free":5000}', 'psygames_cosmetics_unlocked_free': '["sound_retro"]'});
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ShopScreen(origin: 'http://localhost', state: state, syncWrites: (_) async {}))));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pumpAndSettle();
    final listen = find.byKey(const Key('shop-listen-sound_deep'));
    await tester.scrollUntilVisible(listen, 300, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(listen);
    await tester.pumpAndSettle();
    expect(tester.getSize(listen).shortestSide, greaterThanOrEqualTo(44));
    await tester.tap(listen);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 2));
    expect(heard, [for (final s in ['correct', 'wrong', 'victory']) 'game_sfx_packs/deep/$s.wav']);
    expect(state.get(SoundPack.key), isNull, reason: 'послушать — не купить');
    heard.clear();
    final equip = find.byKey(const Key('shop-equip-sound_retro'));
    await tester.scrollUntilVisible(equip, -200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(equip);
    await tester.pumpAndSettle();
    await tester.tap(equip);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 700));
    }
    expect(state.get(SoundPack.key), SoundPack.retro.value);
    expect(heard, [for (final s in ['correct', 'wrong', 'victory']) 'game_sfx_packs/retro/$s.wav']);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
