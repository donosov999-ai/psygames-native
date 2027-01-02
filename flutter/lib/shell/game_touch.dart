/// КАРТА ВИБРАЦИИ ПО ДЕЙСТВИЯМ: удар в руке — маленькая копия звука (задача shell-game-sounds-level-up-20270102-915).
///
/// Денис 02.01.2027: «как под эти действия правильно подтянуть нормальную обратную связь». Правила:
///   · чем чаще действие, тем слабее удар; перенос молчит — у него есть звук и движение;
///   · «ошибка» — два глухих тяжёлых удара вниз, «победа» — три вверх: их не спутать и без звука;
///   · сила зависит от события, резкость — от семейства игры: фишка щёлкает, капля мягкая.
/// Силы — начальные, подобраны на бумаге; проверять в руке на iPhone и Android.
library;

import 'package:practice_kit/practice_kit.dart' show HapticTap;

import 'game_effect_audio.dart' show GameSound;
import 'game_sound_family.dart';
import 'sound_pack.dart';

abstract final class GameTouch {
  static List<HapticTap> of(GameSound event, GameSoundFamily? family) {
    final sharp = switch (family) {
      GameSoundFamily.blocks || GameSoundFamily.quick => .9,
      GameSoundFamily.symbols => .8,
      GameSoundFamily.lines || null => .6,
      GameSoundFamily.cards => .5,
      GameSoundFamily.drops => .25,
      GameSoundFamily.calm => .15,
    };
    final soft = family == GameSoundFamily.calm ? .7 : 1.0;
    HapticTap tap(int at, double strength, [double? sharpness]) =>
        (at: at, ms: 8 + (strength * 14).round(), strength: strength * soft, sharpness: sharpness ?? sharp);
    return switch (event) {
      GameSound.selection => [tap(0, .25)],
      GameSound.transfer => const [],
      GameSound.landing => [tap(0, .45)],
      GameSound.correct => [tap(0, .6)],
      GameSound.group => [tap(0, .5), tap(80, .75)],
      GameSound.wrong => [tap(0, .9, .1), tap(110, .7, .1)],
      GameSound.victory => [tap(0, .5), tap(110, .7), tap(230, 1)],
    };
  }

  /// Рисунок набора из магазина теми же короткими ударами: на Android сила у него теперь настоящая.
  static List<HapticTap> ofPack(HapticPattern pattern) => [
    for (final (i, beat) in pattern.beats.indexed)
      (at: pattern.gap.inMilliseconds * i, ms: 8 + beat.strength * 3, strength: beat.strength / 4, sharpness: .6),
  ];
}
