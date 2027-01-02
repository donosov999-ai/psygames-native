import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practice_kit/practice_kit.dart' show HapticTap, HapticTaps, PracticeHaptics;
import 'package:psygames_flutter/shell/answer_feedback.dart';
import 'package:psygames_flutter/shell/app_haptics.dart';
import 'package:psygames_flutter/shell/game_effect_audio.dart';
import 'package:psygames_flutter/shell/game_sound_family.dart';
import 'package:psygames_flutter/shell/game_touch.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/sound_pack.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 📳 ВИБРАЦИЯ ПОД ДЕЙСТВИЕ (Денис, 02.01.2027: «как под эти действия правильно подтянуть нормальную
/// обратную связь»). Сила растёт с важностью события, ошибку не спутать с победой, частое — слабое.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final native = <List<double>>[], system = <String>[];
  Object? answer = true;
  setUp(() {
    native.clear();
    system.clear();
    answer = true;
    HapticTaps.answerForTest(null);
    messenger.setMockMethodCallHandler(PracticeHaptics.channel, (call) async {
      if (call.method != 'taps') return null;
      if (answer is PlatformException) throw answer! as PlatformException;
      native.add([for (final t in call.arguments as List) ((t as Map)['strength'] as num).toDouble()]);
      return answer;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') system.add('${call.arguments}'.split('.').last);
      return null;
    });
  });
  tearDown(() {
    HapticTaps.answerForTest(false);
    messenger
      ..setMockMethodCallHandler(PracticeHaptics.channel, null)
      ..setMockMethodCallHandler(SystemChannels.platform, null);
  });
  Future<SharedState> memory([Map<String, Object> saved = const {}]) {
    SharedPreferences.setMockInitialValues({'psygames_active_profile': 'free', ...saved});
    return SharedState.open();
  }

  double peak(List<HapticTap> p) => p.fold(0, (m, t) => t.strength > m ? t.strength : m);

  test('чем важнее событие, тем сильнее удар — в каждом семействе', () {
    for (final family in [null, ...GameSoundFamily.values]) {
      List<HapticTap> of(GameSound s) => GameTouch.of(s, family);
      final ladder = [GameSound.selection, GameSound.landing, GameSound.correct, GameSound.group, GameSound.victory];
      for (var i = 1; i < ladder.length; i++) {
        expect(peak(of(ladder[i])), greaterThan(peak(of(ladder[i - 1]))), reason: '$family ${ladder[i]}');
      }
      expect(of(GameSound.transfer), isEmpty);
      final miss = of(GameSound.wrong), win = of(GameSound.victory);
      expect(miss.last.strength, lessThan(miss.first.strength), reason: 'ошибка затихает');
      expect(win.last.strength, greaterThan(win.first.strength), reason: 'победа нарастает');
      expect(miss.first.sharpness, lessThan(win.first.sharpness), reason: '$family: ошибка глуше победы');
      for (final event in GameSound.values) {
        for (final t in of(event)) {
          expect(t.strength, inInclusiveRange(.1, 1.0));
          expect(t.ms, inInclusiveRange(8, 25), reason: 'длиннее — это уже «бзз», а не удар');
          expect(t.at, lessThanOrEqualTo(300));
        }
      }
    }
  });

  test('ход слабее верного ответа, перенос молчит, выключатель глушит всё', () async {
    final state = await memory(), cues = GameCues(state);
    await cues.pick();
    await cues.hit();
    await cues.move();
    await AppHaptics(state).hit();
    expect(native, [[.25], [.45], [.6]]);
    expect(system, isEmpty, reason: 'второго сигнала поверх быть не должно');
    native.clear();
    await state.set(hapticKey, 'false');
    await cues.miss();
    await cues.win();
    expect([...native, ...system], isEmpty);
  });

  test('телефон без управления силой получает прежние системные сигналы и больше не опрашивается', () async {
    answer = false;
    final haptics = AppHaptics(await memory());
    await haptics.hit();
    await haptics.win();
    await haptics.miss();
    expect(system, ['selectionClick', 'mediumImpact', 'heavyImpact']);
    expect(native, hasLength(1));
  });

  test('разовый сбой: этот удар системный, следующий снова свой', () async {
    answer = PlatformException(code: 'haptics_unavailable');
    final haptics = AppHaptics(await memory());
    await haptics.miss();
    expect(system, ['heavyImpact']);
    answer = true;
    await haptics.miss();
    expect(native, [[.9, .7]]);
  });

  test('набор из магазина сохраняет свой рисунок', () async {
    final haptics = AppHaptics(await memory({SoundPack.key: SoundPack.arcade.value}));
    await haptics.hit();
    expect(native, [[.5, .75]]);
  });

  testWidgets('быстрая линия не жужжит, ответ передаёт руке тот же ход, что и уху', (tester) async {
    final state = (await tester.runAsync(memory))!;
    await tester.pumpWidget(GameSoundScope(state: state, route: '/games/one-line', child: const SizedBox()));
    final cues = GameCues(state);
    await tester.runAsync(() async {
      for (var i = 0; i < 8; i++) {
        await cues.hit();
      }
    });
    expect(native, [[.45]]);
    native.clear();
    final feedback = AnswerFeedback(state);
    addTearDown(() => feedback.dispose().ignore()); // ждать нечего: часы пробы уже стоят
    for (final move in [GameSound.landing, GameSound.group, null]) {
      feedback.show(1, 1, move: move).ignore();
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    }
    expect(native, [[.45], [.5, .75], [.6]]);
  });
}
