import 'package:flutter/services.dart';

import 'practice_haptics.dart';

/// Один короткий удар: через [at] мс от начала, длиной [ms] на Android, силой [strength] 0–1
/// и резкостью [sharpness] 0–1 (на iPhone: 0 — глухой, 1 — звонкий щелчок).
typedef HapticTap = ({int at, int ms, double strength, double sharpness});

/// Рисунок из коротких ударов для игр. Отдельно от [PracticeHaptics]: тот на iPhone добавляет
/// длинный системный гул (~0,4 с) — для удержания он нужен, для хода в игре нет.
abstract final class HapticTaps {
  static bool? _native;

  /// Телефон уже ответил, что силой удара управлять не умеет.
  static bool get unavailable => _native == false;

  /// `false` — удара не было: нет модуля, вибромотора или управления силой. Тогда играет запасной сигнал.
  static Future<bool> play(List<HapticTap> taps) async {
    if (unavailable) return false;
    try {
      final done = await PracticeHaptics.channel.invokeMethod<bool>('taps', [
        for (final t in taps) {'at': t.at, 'ms': t.ms, 'strength': t.strength, 'sharpness': t.sharpness},
      ]);
      return _native = done ?? false;
    } on MissingPluginException {
      return _native = false;
    } on PlatformException {
      return false; // разовый сбой: следующий удар попробует снова
    }
  }

  /// Для проб: `false` — модуля нет (сразу запасной сигнал), `null` — ещё не спрашивали.
  static void answerForTest(bool? native) => _native = native;
}
