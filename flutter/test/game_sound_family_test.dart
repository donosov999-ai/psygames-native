import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/answer_feedback.dart';
import 'package:psygames_flutter/shell/game_effect_audio.dart';
import 'package:psygames_flutter/shell/game_sound_family.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/sound_pack.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 🔴 КАРКАС ЗВУКОВ (Денис, 02.01.2027: «надо единый каркас звуков делать, и там определять, для какого
/// типа игры какой набор подходит»). Игра без семейства звучала бы общим набором молча — проба называет её.
class _Log implements GameSoundBackend {
  final assets = <String>[];
  @override
  Future<void> play(GameSound sound, double volume, bool Function() current) async =>
      assets.add(gameSoundAsset(sound, SoundPack.worn.value, GameSoundScope.family));
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

Float64List _wav(String asset) {
  final bytes = File('assets/$asset').readAsBytesSync(), data = ByteData.sublistView(bytes);
  return Float64List.fromList([for (var i = 44; i + 1 < bytes.length; i += 2) data.getInt16(i, Endian.little) / 32767]);
}

/// Высота куска: сколько раз волна пересекает ноль, в переводе на Гц.
double _pitch(Float64List s, double from, double to) {
  final a = (s.length * from).floor(), b = (s.length * to).floor();
  var low = 0.0, crossed = 0;
  final soft = <double>[for (var i = a; i < b; i++) low += .12 * (s[i] - low)];
  for (var i = 1; i < soft.length; i++) {
    if (soft[i - 1] < 0 != soft[i] < 0) crossed++;
  }
  return crossed / 2 / ((b - a) / 44100);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Log log;
  late SharedState state;
  setUp(() async {
    SharedPreferences.setMockInitialValues({'psygames_active_profile': 'free', 'psygames_haptic_enabled': 'false'});
    state = await SharedState.open();
    log = _Log();
    final was = AnswerFeedback.backendFactory;
    AnswerFeedback.backendFactory = () => log;
    addTearDown(() {
      AnswerFeedback.backendFactory = was;
      SoundPack.worn.value = null;
      GameEffectAudio.lastVictory = null;
    });
  });
  Widget open(String route, [Widget child = const SizedBox()]) =>
      GameSoundScope(key: ValueKey(route), state: state, route: route, child: child);

  test('у каждой игры приложения есть семейство', () {
    bool hosts(String r) =>
        RegExp(r'-(hub|trail)$').hasMatch(r) || r == '/games/span' || r == '/games/attention-conflict';
    final games = HybridApp.native.keys.where((r) => r.startsWith('/games/') && !hosts(r)).toList();
    expect(games.length, greaterThan(700), reason: 'список игр пуст или урезан');
    expect([for (final r in games) if (GameSoundFamily.of(r) == null) r], isEmpty,
        reason: 'впиши игру в семейство: lib/shell/game_sound_family.dart');
    expect({for (final r in games) GameSoundFamily.of(r)}, GameSoundFamily.values.toSet());
  });

  test('вид игры угадан по её материалу', () {
    for (final (route, family) in [
      ('/games/card-solitaire?mode=freecell', GameSoundFamily.cards),
      ('/games/puzzles?mode=Light%20Up', GameSoundFamily.blocks),
      ('/games/puzzles?mode=Dominosa&variant=domino-abc', GameSoundFamily.blocks),
      ('/games/water-sort', GameSoundFamily.drops),
      ('/games/sudoku?mode=killer', GameSoundFamily.symbols),
      ('/games/world-sudoku-queen', GameSoundFamily.symbols),
      ('/games/world-simple-loop', GameSoundFamily.lines),
      ('/games/world-tapa', GameSoundFamily.blocks),
      ('/games/water-sort-runner', GameSoundFamily.quick),
      ('/games/dictation', GameSoundFamily.calm),
    ]) {
      expect(GameSoundFamily.of(route), family, reason: route);
    }
    expect(GameSoundFamily.of('/games/net-takoy-igry'), isNull);
  });

  test('семь полных наборов: файлы есть, папки попадают в сборку, длина в меру', () {
    final listed = File('pubspec.yaml').readAsStringSync();
    for (final family in GameSoundFamily.values) {
      expect(listed, contains('- assets/game_sfx_families/${family.name}/'));
      for (final sound in GameSound.values) {
        final s = _wav(family.asset(sound)), reason = '${family.name} ${sound.name}';
        expect(s.map((v) => v.abs()).reduce(math.max), inInclusiveRange(.02, .95), reason: reason);
        expect(s.length / 44100, lessThan(sound == GameSound.victory ? 1.0 : .45), reason: reason);
        if (sound == GameSound.landing || sound == GameSound.selection) {
          expect(s.length / 44100, lessThan(.13), reason: '$reason: ход звучит часто и обязан быть коротким');
        }
      }
    }
  });

  test('«верно» идёт вверх, «ошибка» вниз — в каждом семействе', () {
    for (final family in GameSoundFamily.values) {
      final right = _wav(family.asset(GameSound.correct)), wrong = _wav(family.asset(GameSound.wrong));
      final (r0, r1, w0, w1) = (_pitch(right, .12, .32), _pitch(right, .62, .85), _pitch(wrong, .12, .32), _pitch(wrong, .62, .85));
      expect(r1, greaterThan(r0 * 1.08), reason: '${family.name}: «верно» $r0 → $r1');
      expect(w1, lessThan(w0 * .95), reason: '${family.name}: «ошибка» $w0 → $w1');
      expect(w1, lessThan(r1 * .8), reason: '${family.name}: «ошибка» должна быть ниже «верно»');
    }
  });

  testWidgets('событие звучит семейством открытой игры, гость тропы — своим, набор магазина главнее', (tester) async {
    final cues = GameCues(state);
    await cues.hit();
    expect(log.assets, isEmpty, reason: 'вне игры тихо');
    await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: Stack(children: [open('/games/sudoku')])));
    await cues.miss();
    await tester.pump();
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(children: [open('/games/sudoku'), open('/games/water-sort')]),
    ));
    await cues.miss();
    await tester.pump();
    await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: Stack(children: [open('/games/sudoku')])));
    await cues.win();
    await tester.pump();
    SoundPack.worn.value = SoundPack.retro;
    await cues.collect();
    await tester.pump();
    expect(log.assets, [
      'game_sfx_families/symbols/wrong.wav',
      'game_sfx_families/drops/wrong.wav',
      'game_sfx_families/symbols/victory.wav',
      'game_sfx_packs/retro/group.wav',
    ]);
  });

  testWidgets('быстрая линия не трещит, победа не звучит дважды, выключенный звук молчит', (tester) async {
    await tester.pumpWidget(open('/games/one-line'));
    final cues = GameCues(state);
    for (var i = 0; i < 8; i++) {
      await cues.hit();
    }
    await tester.pump();
    expect(log.assets, hasLength(1));
    await cues.win();
    GameSoundScope.victoryOnce();
    await tester.pump();
    expect(log.assets.where((a) => a.endsWith('victory.wav')), hasLength(1));
    GameEffectAudio.lastVictory = null;
    GameSoundScope.victoryOnce();
    await tester.pump();
    expect(log.assets.where((a) => a.endsWith('victory.wav')), hasLength(2));
    await state.set('psygames_sound_enabled', 'false');
    await cues.miss();
    await tester.pump();
    expect(log.assets.where((a) => a.endsWith('wrong.wav')), isEmpty);
  });
}
