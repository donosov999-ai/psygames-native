import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:synapse_pet/synapse_pet.dart'
    show SynapseCare, SynapseCareRules, SynapseCoats, SynapseEvent, SynapseFace, SynapseLife, SynapseLook, SynapseMotion, SynapseWear;

import 'shared_state.dart';

/// ВЕКТОРНЫЙ СИНАПС ВМЕСТО КАДРОВ — ОДНО МЕСТО НА ВСЁ ПРИЛОЖЕНИЕ.
///
/// Робот и Созвездие остаются кадрами веба. Кот рисуется пакетом `synapse_pet` (владелец —
/// mascot-claude-mac): движется плавно, худеет, толстеет, пачкается и грустит по уходу, носит
/// любой цвет шерсти и купленную вещь. Экраны по-прежнему говорят «покажи состояние X» —
/// старое имя состояния переводит в движение [motionOf].
abstract final class PetCat {
  static const _p = SharedState.prefix;

  /// Время каждой кормёжки, мс — пишет `markFedToday` веба (`services/pet.ts`).
  static const mealsKey = '${_p}pet_meals';

  /// Сколько кормёжек помнит веб (`PET_MEALS_KEPT` в `frontend/src/services/pet.ts`).
  static const mealsKept = 300;

  /// С какого мига считаем уход: первый запуск с этими правилами.
  static const sinceKey = '${_p}pet_care_since';

  /// Цвета, которые продаёт магазин (раздел `coat`): товар → цвет. Сверяет `pet_cat_test.dart`.
  static const shopCoats = <String, Color>{
    'coat_white': SynapseCoats.white,
    'coat_black': SynapseCoats.black,
    'coat_grey': SynapseCoats.grey,
    'coat_ginger': SynapseCoats.ginger,
    'coat_cream': SynapseCoats.cream,
    'coat_chocolate': SynapseCoats.chocolate,
    'coat_blue': SynapseCoats.blue,
    'coat_pink': SynapseCoats.pink,
    'coat_mint': SynapseCoats.mint,
  };

  /// Цвет кота по умолчанию для профиля: `'chess': SynapseCoats.black`. Назначает Денис; нет строки — родной
  /// лиловый. Купленный и надетый цвет главнее.
  static const profileCoats = <String, Color>{};

  static DateTime Function() now = DateTime.now;

  /// Старые состояния кадров → движения набора.
  static const _motions = <String, String>{
    'idle': 'idle',
    'walk': 'side-walk',
    'jump': 'jump',
    'wave': 'wave',
    'point': 'wave',
    'celebrate': 'dance',
    'dance': 'dance',
    'cheer': 'happy',
    'proud': 'happy',
    'wiggle': 'stroke', // «Погладить»
    'eat': 'eat',
    'groom': 'bath',
    'scratch': 'wash',
    'tailchase': 'play',
    'sad': 'sad',
    'curious': 'look',
    'lookaround': 'look',
    'turnaround': 'look',
    'earflick': 'look',
    'surprise': 'think',
    'sneeze': 'think',
    'stretch': 'meditate',
    'yawn': 'phone',
    'wake': 'idle',
    'sleep': 'front-lie-sleep',
    'sleepcurl': 'front-lie-sleep',
    'sleeploaf': 'front-lie-sleep',
    'sleephalf': 'front-lie-sleep',
    'sleepdrool': 'front-lie-sleep',
    'sleepface': 'lie-sleep',
    'sleepside': 'sleep-side',
    'sleepback': 'sleep-back',
  };

  static String motionOf(String state) => _motions[state] ?? 'idle';

  static final _frame = RegExp(r'/pet/cat/([a-z_]+?)\d+\.');

  /// Состояние кота по адресу кадра; `null` — это не кот. Ряды `care_*` заменил сам облик.
  static String? stateOfFrame(String url) {
    final s = _frame.firstMatch(url)?[1];
    return s == null ? null : (s.startsWith('care_') ? 'idle' : s);
  }

  /// Сколько держать движение на экране: круг целиком.
  static Duration cycle(String motion) => SynapseLife.cycle(motion);

  // ── уход ────────────────────────────────────────────────────────────────

  static Object? _json(String? raw) {
    if (raw == null) return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  static DateTime? _at(Object? ms, DateTime now) {
    final v = ms is num ? ms : num.tryParse('$ms');
    if (v == null || !v.isFinite || v <= 0) return null;
    // Время «из будущего» (перевели часы) считается сделанным сейчас.
    final d = DateTime.fromMillisecondsSinceEpoch(math.min(v.toInt(), now.millisecondsSinceEpoch));
    return d;
  }

  /// Все кормёжки по порядку.
  static List<DateTime> meals(SharedState s, DateTime now) => [
    if (_json(s.get(mealsKey)) case final List l)
      for (final v in l) ?_at(v, now),
  ]..sort();

  static final _played = Expando<(String, DateTime?)>();

  /// Последняя сыгранная партия. Список партий большой, поэтому читаем только его хвост и только когда он сменился.
  static DateTime? lastPlayed(SharedState s, DateTime now) {
    final raw = s.get('${_p}sessions');
    if (raw == null) return null;
    final was = _played[s];
    if (was != null && identical(was.$1, raw)) return was.$2;
    final i = raw.lastIndexOf('"timestamp"');
    final m = i < 0 ? null : RegExp(r'^"timestamp"\s*:\s*"?([^",}\]]+)').firstMatch(raw.substring(i, math.min(raw.length, i + 80)));
    final v = m?[1];
    final at = v == null ? null : _at(num.tryParse(v) ?? DateTime.tryParse(v)?.millisecondsSinceEpoch, now);
    _played[s] = (raw, at);
    return at;
  }

  /// Уход из общей памяти по единым правилам `SynapseCareRules`: считается заново из записей, своего состояния нет.
  ///
  /// Всё, что было до начала отсчёта, считается сделанным в его миг: после обновления никто не
  /// застаёт кота внезапно тощим и грязным за дни, когда этих правил ещё не было.
  static SynapseCare care(SharedState s, DateTime now) {
    final since = _at(s.get(sinceKey), now) ?? now;
    int from(DateTime? t) => (t == null || t.isBefore(since) ? since : t).millisecondsSinceEpoch;
    final eaten = [for (final m in meals(s, now)) if (!m.isBefore(since)) m];
    // Журнал полон — старое вытеснено: считаем с первой записи, а не с голода за вытесненные дни.
    var care = SynapseCare.fresh(eaten.length >= mealsKept ? eaten.first : since);
    for (final m in eaten) {
      care = care.fed(m);
    }
    return SynapseCare.fromJson({
      ...care.toJson(),
      'washed': from(_at(s.get('${_p}pet_washed_at'), now)),
      'played': from(lastPlayed(s, now)),
    })!;
  }

  /// Сколько кот съел после лотка и последняя учтённая кормёжка: `[сколько, мс]`.
  static const bellyKey = '${_p}pet_belly';

  /// Кот доел. Пятая кормёжка (`SynapseCareRules.mealsPerToilet`) отправляет его в лоток.
  ///
  /// Считаем новые записи журнала, а не длину: полный журнал всегда одной длины.
  static SynapseEvent settle(SharedState s) {
    final eaten = meals(s, now());
    if (eaten.isEmpty) return SynapseEvent.fed;
    final last = eaten.last.millisecondsSinceEpoch;
    final was = _json(s.get(bellyKey));
    final (count, seen) = switch (was) {
      [final int c, final int at] => (c, at),
      _ => (0, last - 1),
    };
    final full = count + eaten.where((m) => m.millisecondsSinceEpoch > seen).length;
    final toilet = full >= SynapseCareRules.mealsPerToilet;
    unawaited(s.set(bellyKey, jsonEncode([toilet ? 0 : full, last])));
    return toilet ? SynapseEvent.filled : SynapseEvent.fed;
  }

  /// Начало отсчёта — один раз; зовёт оболочка при старте.
  static Future<void> begin(SharedState s) async {
    if (s.get(sinceKey) == null) await s.set(sinceKey, '${now().millisecondsSinceEpoch}');
  }

  /// Цвет шерсти: надетый из магазина, иначе заданный профилю; `null` — родной лиловый.
  static Color? coat(SharedState s) {
    final profile = s.activeProfile;
    final worn = _json(s.get('${_p}cosmetics_equipped_$profile'));
    return shopCoats[worn is Map ? worn['coat'] : null] ?? profileCoats[profile];
  }

  /// Купленная и надетая вещь (`psygames_pet_acc` магазина).
  static String? wear(SharedState s) {
    final v = s.get('${_p}pet_acc');
    return SynapseWear.all.contains(v) ? v : null;
  }

  static SynapseLook look(SharedState s) {
    final at = now();
    return care(s, at).look(at, base: SynapseLook(coat: coat(s), wear: wear(s))).stepped;
  }

  /// Что подсказать под котом — ключ словаря; `null` — всё хорошо.
  static String? hintKey(SynapseLook l) => l.weight <= -.2
      ? 'petLook_hungry'
      : l.weight >= .2
      ? 'petLook_overfed'
      : l.dirt >= .4
      ? 'petLook_dirty'
      : l.sad >= .95
      ? 'petLook_lonely'
      : null;
}

/// Облик из общей памяти: пересчитывается по каждой записи (покормили, помыли, сыграли, перекрасили).
class _Looks extends StatelessWidget {
  const _Looks({required this.state, required this.builder});
  final SharedState? state;
  final Widget Function(SynapseLook look) builder;

  @override
  Widget build(BuildContext context) {
    final s = state;
    if (s == null) return builder(SynapseLook.neutral);
    return ValueListenableBuilder<int>(valueListenable: s.writes, builder: (_, _, _) => builder(PetCat.look(s)));
  }
}

/// Весь кот.
class PetCatBody extends StatelessWidget {
  const PetCatBody({super.key, required this.motion, required this.size, this.state, this.still = false, this.look});
  final String motion;
  final double size;
  final SharedState? state;
  final bool still;

  /// Облик, который держать, пока идёт движение (моется — ещё грязный).
  final SynapseLook? look;

  /// Для тестов: живой кот не замирает никогда, и `pumpAndSettle` не дождался бы покоя экрана.
  /// Включает `test/flutter_test_config.dart`; в приложении всегда `false`.
  @visibleForTesting
  static bool motionless = false;

  @override
  Widget build(BuildContext context) {
    Widget draw(SynapseLook l) => ExcludeSemantics(
      child: RepaintBoundary(
        child: SynapseMotion(motion: motion, size: size, still: still || motionless, look: l),
      ),
    );
    final held = look;
    return held == null ? _Looks(state: state, builder: draw) : draw(held);
  }
}

/// Мордочка для шапок и кнопок.
class PetCatFace extends StatelessWidget {
  const PetCatFace({super.key, required this.size, this.state, this.motion = 'idle'});
  final double size;
  final SharedState? state;
  final String motion;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: _Looks(
        state: state,
        builder: (l) => SynapseFace(pose: motion, look: l, coat: l.coat, wear: l.wear, size: size),
      ),
    ),
  );
}
