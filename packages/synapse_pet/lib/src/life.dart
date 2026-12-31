import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'age.dart';
import 'look.dart';

/// ЖИЗНЬ СИНАПСА: ЧЕМ ОН ЗАНЯТ САМ, КОГДА ЕГО НИКТО НЕ ТРОГАЕТ.
///
/// Кнопок «танцуй» и «копай» у него нет. Занятие выбирает он сам по трём вещам: который час, как за
/// ним ухаживают и что он делал только что. Сыт, чист и наигран — радуется и танцует, потом идёт
/// работать или копать; голодный, грязный и грустный показывает, чего ему не хватает; ночью спит.
/// Выбор случайный, но с весами: порядок каждый раз другой и при этом осмысленный.
enum SynapseDayPart {
  night,
  morning,
  day,
  evening;

  static SynapseDayPart at(DateTime now) {
    final h = now.toLocal().hour;
    return h < 7 || h >= 23
        ? night
        : h < 10
            ? morning
            : h < 18
                ? day
                : evening;
  }
}

/// На что кот отзывается отдельной сценкой. [filled] — кормёжка, после которой пора в лоток
/// (`SynapseCareRules.mealsPerToilet`).
enum SynapseEvent { fed, filled, washed, petted, trained }

/// Одно движение сценки: сколько кругов его держать.
@immutable
class SynapseStep {
  const SynapseStep(this.motion, [this.loops = 1]);
  final String motion;
  final int loops;

  Duration get hold => SynapseLife.cycle(motion) * loops;

  @override
  String toString() => loops == 1 ? motion : '$motion×$loops';
}

@immutable
class SynapseScene {
  const SynapseScene(this.id, this.steps);
  final String id;
  final List<SynapseStep> steps;

  @override
  String toString() => '$id$steps';
}

/// Выбирает сценки. Помнит несколько последних, чтобы не ходить по кругу.
class SynapseRoutine {
  SynapseRoutine({Random? random}) : _rnd = random ?? Random();
  final Random _rnd;
  final _recent = <String>[];

  static const sleepPoses = ['front-lie-sleep', 'lie-sleep', 'sleep-side', 'sleep-back'];

  static bool hungry(SynapseLook l) => l.weight <= -.2;
  static bool overfed(SynapseLook l) => l.weight >= .2;
  static bool dirty(SynapseLook l) => l.dirt >= .4;
  static bool sad(SynapseLook l) => l.sad >= .5;

  /// Сыт, чист и наигран: только такой кот радуется и танцует.
  static bool content(SynapseLook l) => !hungry(l) && !dirty(l) && !sad(l);

  /// Что естественно идёт следом: наигрался — отдыхает, поработал — отвлёкся.
  static const _then = <String, Set<String>>{
    'joy': {'work', 'dig', 'calm'},
    'play': {'calm', 'nap', 'tidy'},
    'work': {'break', 'play', 'nap'},
    'dig': {'tidy', 'break'},
    'nap': {'tidy', 'play', 'work'},
    'wake': {'work', 'calm'},
    'beg': {'nap', 'mope'},
    'mope': {'nap', 'break'},
  };

  Map<String, double> _weights(SynapseDayPart part, SynapseLook l) {
    double by(double night, double morning, double day, double evening) => switch (part) {
          SynapseDayPart.night => night,
          SynapseDayPart.morning => morning,
          SynapseDayPart.day => day,
          SynapseDayPart.evening => evening,
        };
    final happy = content(l), low = hungry(l) || sad(l);
    final busy = low ? .3 : overfed(l) ? .5 : 1.0;
    final all = {
      'sleep': by(12, 0, 0, 0),
      'stir': by(3, 0, 0, 0),
      'nap': by(0, .7, 1.5, 1) + (overfed(l) ? 2.5 : 0) + (low ? 1 : 0),
      'wake': by(0, 4, 0, 0),
      'tidy': by(0, 1.5, 1, 1),
      'work': by(0, 2, 5, 1) * busy,
      'dig': by(0, 1.5, 3, 1) * busy,
      'break': by(.6, 1, 2, 3),
      'calm': by(0, 2.5, 1, 2),
      'joy': happy ? by(0, 3, 3, 5) * (overfed(l) ? .4 : 1) : 0,
      'play': happy ? by(0, 1.5, 2, 4) * (overfed(l) ? .4 : 1) : 0,
      'kiss': happy ? by(0, 1, 1, 1.5) : 0,
      'greet': happy ? by(0, 1, .7, .7) : 0,
      'beg': hungry(l) ? by(1, 7, 7, 7) : 0,
      'itch': dirty(l) ? by(1, 8, 8, 8) : 0,
      'mope': sad(l) ? by(1, 7, 7, 7) : 0,
      'lazy': overfed(l) ? by(0, 4, 4, 4) : 0,
    };
    // Характер возраста: котёнок носится, подросток сидит в телефоне и спит, работает взрослый.
    final temper = _temper[l.age] ?? const <String, double>{};
    return {for (final MapEntry(:key, :value) in all.entries) key: value * (temper[key] ?? 1)};
  }

  static const _temper = <SynapseAge, Map<String, double>>{
    SynapseAge.kitten: {'play': 4, 'joy': 2.5, 'nap': 1.6, 'kiss': 2, 'greet': 2, 'work': 0, 'break': 0, 'calm': .1, 'dig': .6},
    SynapseAge.child: {'play': 2.6, 'joy': 2, 'dig': 1.8, 'work': .2, 'break': .4, 'calm': .3},
    SynapseAge.teen: {'break': 3, 'nap': 1.8, 'joy': 1.2, 'tidy': 1.4, 'work': .6, 'kiss': .4},
  };

  List<SynapseStep> _steps(String id, SynapseDayPart part) {
    int loops(int a, int b) => a + _rnd.nextInt(b - a + 1);
    String pose() => sleepPoses[_rnd.nextInt(sleepPoses.length)];
    const awake = 'front-lie-lie-awake';
    return switch (id) {
      'sleep' => [const SynapseStep(awake), SynapseStep(pose(), loops(8, 14))],
      'stir' => [const SynapseStep('look'), const SynapseStep(awake), SynapseStep(pose(), loops(5, 9))],
      'nap' => [const SynapseStep(awake), SynapseStep(pose(), loops(3, 6)), const SynapseStep('look')],
      'wake' => [const SynapseStep('look'), const SynapseStep('wash'), if (_rnd.nextBool()) const SynapseStep('meditate')],
      'tidy' => [SynapseStep('wash', loops(1, 2)), const SynapseStep('look')],
      'work' => [const SynapseStep('think'), SynapseStep('work', loops(2, 3)), if (_rnd.nextBool()) const SynapseStep('happy', 2)],
      'dig' => [const SynapseStep('look'), SynapseStep('dig', loops(2, 3)), if (_rnd.nextBool()) const SynapseStep('happy', 2)],
      'break' => part == SynapseDayPart.night
          ? [const SynapseStep('phone', 2), const SynapseStep(awake), SynapseStep(pose(), loops(5, 9))]
          : [SynapseStep('phone', loops(1, 2)), const SynapseStep('look')],
      'calm' => [SynapseStep('meditate', loops(2, 3))],
      'joy' => [const SynapseStep('happy', 2), SynapseStep('dance', loops(2, 3)), if (_rnd.nextBool()) const SynapseStep('jump', 2)],
      'play' => [const SynapseStep('look'), SynapseStep('play', loops(2, 3)), const SynapseStep('happy', 2)],
      'kiss' => [const SynapseStep('look'), const SynapseStep('lick')],
      'greet' => [const SynapseStep('wave'), const SynapseStep('happy')],
      // Голодный смотрит на хозяина и грустит, а не веселится.
      'beg' => [const SynapseStep('look'), SynapseStep('sad', loops(1, 2)), const SynapseStep('think')],
      'itch' => [SynapseStep('wash', loops(2, 3)), SynapseStep('sad', loops(1, 2))],
      'mope' => [SynapseStep('sad', loops(2, 3)), const SynapseStep(awake, 2)],
      'lazy' => [SynapseStep(awake, loops(2, 3)), if (_rnd.nextBool()) const SynapseStep('phone')],
      _ => throw ArgumentError.value(id, 'id'),
    };
  }

  /// Следующая сценка для этого часа и этого облика.
  SynapseScene next(DateTime now, SynapseLook look) {
    final part = SynapseDayPart.at(now);
    final weights = _weights(part, look);
    final last = _recent.isEmpty ? null : _recent.last;
    for (final (i, id) in _recent.reversed.indexed) {
      weights[id] = (weights[id] ?? 0) * const [0, .3, .6][i];
    }
    for (final id in _then[last] ?? const <String>{}) {
      weights[id] = (weights[id] ?? 0) * 2;
    }
    var roll = _rnd.nextDouble() * weights.values.fold<double>(0, (a, b) => a + b);
    var chosen = 'tidy';
    for (final e in weights.entries) {
      if (e.value <= 0) continue;
      chosen = e.key;
      roll -= e.value;
      if (roll < 0) break;
    }
    return _remember(SynapseScene(chosen, _steps(chosen, part)));
  }

  /// Отклик на уход. [look] — каким кот стал ПОСЛЕ него.
  SynapseScene after(SynapseEvent event, DateTime now, SynapseLook look) {
    final night = SynapseDayPart.at(now) == SynapseDayPart.night;
    final steps = switch (event) {
      SynapseEvent.filled => const [SynapseStep('look'), SynapseStep('toilet'), SynapseStep('happy', 2)],
      SynapseEvent.fed when overfed(look) => const [SynapseStep('front-lie-lie-awake', 2), SynapseStep('sleep-back', 3)],
      SynapseEvent.fed => const [SynapseStep('happy', 2), SynapseStep('wash')],
      SynapseEvent.washed => [const SynapseStep('happy', 2), if (content(look)) const SynapseStep('dance')],
      SynapseEvent.petted => [const SynapseStep('happy', 2), if (content(look) && _rnd.nextDouble() < .4) const SynapseStep('lick')],
      SynapseEvent.trained => const [SynapseStep('jump', 2), SynapseStep('dance', 2)],
    };
    return _remember(SynapseScene('after-${event.name}', [
      ...steps,
      // Разбудили среди ночи — поблагодарил и досыпает.
      if (night) SynapseStep(sleepPoses[_rnd.nextInt(sleepPoses.length)], 6),
    ]));
  }

  SynapseScene _remember(SynapseScene s) {
    _recent.add(s.id);
    if (_recent.length > 3) _recent.removeAt(0);
    return s;
  }
}

/// Проигрывает сценки по времени: слушай [motion] и отдавай его в `SynapseMotion`.
class SynapseLife extends ChangeNotifier {
  SynapseLife({required this.look, DateTime Function()? now, Random? random})
      : now = now ?? DateTime.now,
        _rnd = random ?? Random() {
    routine = SynapseRoutine(random: _rnd);
  }

  final SynapseLook Function() look;
  final DateTime Function() now;
  final Random _rnd;
  late final SynapseRoutine routine;

  Timer? _timer;
  bool _running = false, _busy = false;
  String _motion = 'idle';
  String get motion => _motion;

  /// Идёт действие хозяина ([act]), а не своя сценка.
  bool get busy => _busy;

  static const _rest = Duration(milliseconds: 2800);

  /// Круги движений, которых нет среди действий с кнопки.
  static const loops = <String, Duration>{
    'happy': Duration(milliseconds: 1333),
    'jump': Duration(milliseconds: 1400),
    'sad': Duration(seconds: 3),
    'look': Duration(seconds: 4),
    'think': Duration(milliseconds: 3333),
    'front-lie-lie-awake': Duration(seconds: 4),
    'front-lie-sleep': Duration(milliseconds: 3200),
    'lie-sleep': Duration(milliseconds: 3200),
    'sleep-side': Duration(milliseconds: 3200),
    'sleep-back': Duration(milliseconds: 3200),
    'idle': Duration(seconds: 5),
    'wave': Duration(milliseconds: 2800),
    'eat': Duration(milliseconds: 3667),
    'play': Duration(milliseconds: 4334),
    'wash': Duration(milliseconds: 3667),
    'toilet': Duration(seconds: 5),
    'dance': Duration(seconds: 4),
    'work': Duration(seconds: 6),
    'dig': Duration(seconds: 6),
    'lick': Duration(seconds: 5),
    'bath': Duration(milliseconds: 5500),
    'meditate': Duration(seconds: 6),
    'phone': Duration(seconds: 6),
    'stroke': Duration(seconds: 5),
  };

  static Duration cycle(String motion) => loops[motion] ?? _rest;

  void _show(String motion) {
    if (_motion == motion) return;
    _motion = motion;
    notifyListeners();
  }

  /// Кот на виду — живёт сам; экран закрыт или кот занят — замирает в покое.
  void run(bool on) {
    if (on == _running) return;
    _running = on;
    if (_busy) return;
    _timer?.cancel();
    if (!on) {
      _show('idle');
    } else if (SynapseDayPart.at(now()) == SynapseDayPart.night) {
      _next(); // ночью его застают спящим
    } else {
      _breathe();
    }
  }

  /// Просто посидеть между сценками, каждый раз по-разному.
  void _breathe() {
    _show('idle');
    if (_running) _timer = Timer(Duration(milliseconds: 2500 + _rnd.nextInt(3500)), _next);
  }

  void _next() => _play(routine.next(now(), look()).steps, 0);

  void _play(List<SynapseStep> steps, int i) {
    if (i >= steps.length || !_running) {
      _breathe();
      return;
    }
    _show(steps[i].motion);
    _timer = Timer(steps[i].hold, () => _play(steps, i + 1));
  }

  /// Хозяин что-то сделал: своя сценка прерывается, движение играется целиком, потом отклик.
  /// [settle] выбирает отклик в конце движения, когда запись об уходе уже точно сохранена.
  void act(String motion, {SynapseEvent? event, SynapseEvent? Function()? settle, VoidCallback? onDone}) {
    _timer?.cancel();
    _busy = true;
    _show(motion);
    _timer = Timer(cycle(motion), () {
      _busy = false;
      onDone?.call();
      final reply = settle == null ? event : settle();
      if (reply == null || !_running) {
        _breathe();
      } else {
        _play(routine.after(reply, now(), look()).steps, 0);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
