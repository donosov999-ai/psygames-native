import 'package:flutter/services.dart';
import 'package:practice_kit/practice_kit.dart' show HapticTaps;

import 'game_effect_audio.dart' show GameSound;
import 'game_sound_family.dart';
import 'game_touch.dart';
import 'shared_state.dart';
import 'sound_pack.dart';

/// ВИБРАЦИЯ ПРИЛОЖЕНИЯ — один выключатель на веб и нативные экраны.
///
/// Тумблер «Вибрация» в настройках веба (`frontend/app/settings.tsx`,
/// `frontend/src/services/feedback.ts`) пишет `psygames_haptic_enabled`, по
/// умолчанию включено. Общая память возит ключ в нативную половину, но до
/// 01.10.2026 его здесь не читал никто: нативная «Пауза» вибрировала при
/// выключенном тумблере. Решение Дениса 01.10.2026: «вынеси нормально в
/// настройки всех приложений, где это актуально».
///
/// 🔴 Любая вибрация нативного экрана идёт отсюда. Голый `HapticFeedback.` во
/// `flutter/lib` ловит проба `haptics_setting_test.dart`.
const hapticKey = '${SharedState.prefix}haptic_enabled';

bool appHapticOn(SharedState s) {
  final v = s.get(hapticKey);
  return v == null || v == 'true';
}

class AppHaptics {
  AppHaptics(this._state, {SoundPack? pack}) : _try = pack;

  final SharedState _state;

  /// Набор, который пробуют в магазине до покупки; обычно `null` — берётся надетый.
  final SoundPack? _try;
  int _turn = 0;

  bool get on => appHapticOn(_state);

  Future<void> selection() => on ? HapticFeedback.selectionClick() : Future.value();
  Future<void> medium() => on ? HapticFeedback.mediumImpact() : Future.value();
  Future<void> heavy() => on ? HapticFeedback.heavyImpact() : Future.value();

  // 📳 ОТКЛИК ХОДА В ИГРАХ — ТРИ СОБЫТИЯ, ОДНО ОЩУЩЕНИЕ НА КАЖДОЕ (задача 792432f8).
  //
  // Денис 08.10.2026: «в матрице памяти виброотклик хорошо зашёл — надо раскатывать где уместно».
  // Образец — «Матрица памяти»: верное нажатие — лёгкий щелчок, собранный раунд — толчок сильнее,
  // ошибка или проигранный раунд — тяжёлый. Игры зовут эти три, а не толчок по вкусу: так одно и то же
  // событие ощущается одинаково во всём приложении. Тумблер «Вибрация» глушит их, как и остальное.

  // Надет звуковой набор из магазина — у этих же трёх событий свой рисунок ([SoundPack]).

  /// Ход принят: верная клетка, верный ответ, найденный предмет.
  Future<void> hit() => feel(GameSound.correct);

  /// Раунд или уровень собран.
  Future<void> win() => feel(GameSound.victory);

  /// Ошибка: неверная клетка или ответ, проигранный раунд.
  Future<void> miss() => feel(GameSound.wrong);

  /// Удар под событие игры ([GameTouch]). Телефон, где силой управлять нельзя, играет системный сигнал.
  Future<void> feel(GameSound event) async {
    if (!on || event == GameSound.transfer) return;
    final pack = _try ?? SoundPack.of(_state);
    final pattern = switch (event) {
      GameSound.wrong => pack?.miss,
      GameSound.victory => pack?.win,
      GameSound.selection => null, // тик выбора у всех наборов один
      _ => pack?.hit,
    };
    final turn = ++_turn; // новый ответ обрывает дробь прежнего
    if (!HapticTaps.unavailable) {
      final done = await HapticTaps.play(
        pattern == null ? GameTouch.of(event, GameSoundScope.family) : GameTouch.ofPack(pattern),
      );
      if (done || turn != _turn || !on) return;
    }
    return _system(pattern, turn, switch (event) {
      GameSound.wrong => heavy,
      GameSound.victory => medium,
      _ => selection,
    });
  }

  Future<void> _system(HapticPattern? pattern, int turn, Future<void> Function() plain) async {
    if (pattern == null) return plain();
    for (final (i, beat) in pattern.beats.indexed) {
      if (i > 0) await Future<void>.delayed(pattern.gap);
      if (!on || turn != _turn) return;
      await switch (beat) {
        HapticBeat.click => HapticFeedback.selectionClick(),
        HapticBeat.light => HapticFeedback.lightImpact(),
        HapticBeat.medium => HapticFeedback.mediumImpact(),
        HapticBeat.heavy => HapticFeedback.heavyImpact(),
      };
    }
  }
}
