/// ЗВУКОВОЙ НАБОР ИЗ МАГАЗИНА: свои звуки и своя вибрация (задача psygames-shop-sound-packs-20270102-911).
///
/// Денис 02.01.2027: «давай пропишем под них звуки и виброотклики, раз уже в магазин их делали». До этого
/// магазин продавал семь наборов, а приложение их не спрашивало. Набор меняет ТЕМБР и РИСУНОК вибрации,
/// а смысл один у всех: «верно» — вверх и легко, «ошибка» — вниз и тяжелее, «победа» — самая длинная.
/// Игры ничего не знают о наборах: звук берёт [FlameSoundBackend], вибрацию — `AppHaptics`.
///
/// Файлы — assets/game_sfx_packs/<набор>/, их строит tools/gen-sound-packs.py.
library;

import 'package:flutter/foundation.dart';

import 'shared_state.dart';

/// Один удар вибромотора, от слабого к сильному. Исполняет его только `AppHaptics`.
enum HapticBeat {
  click(1),
  light(2),
  medium(3),
  heavy(4);

  const HapticBeat(this.strength);
  final int strength;
}

/// Рисунок вибрации: удары с паузой [gap] между ними.
typedef HapticPattern = ({List<HapticBeat> beats, Duration gap});

enum SoundPack {
  retro('square',
      hit: (beats: [HapticBeat.click, HapticBeat.click], gap: Duration(milliseconds: 60)),
      miss: (beats: [HapticBeat.heavy, HapticBeat.heavy], gap: Duration(milliseconds: 90)),
      win: (beats: [HapticBeat.click, HapticBeat.click, HapticBeat.click, HapticBeat.medium], gap: Duration(milliseconds: 75))),
  soft('triangle',
      hit: (beats: [HapticBeat.light], gap: Duration.zero),
      miss: (beats: [HapticBeat.medium], gap: Duration.zero),
      win: (beats: [HapticBeat.light, HapticBeat.light, HapticBeat.medium], gap: Duration(milliseconds: 120))),
  arcade('sawtooth',
      hit: (beats: [HapticBeat.light, HapticBeat.medium], gap: Duration(milliseconds: 60)),
      miss: (beats: [HapticBeat.heavy, HapticBeat.medium], gap: Duration(milliseconds: 80)),
      win: (beats: [HapticBeat.light, HapticBeat.medium, HapticBeat.heavy], gap: Duration(milliseconds: 90))),
  crystal('sine:1.6',
      hit: (beats: [HapticBeat.click, HapticBeat.light], gap: Duration(milliseconds: 80)),
      miss: (beats: [HapticBeat.medium, HapticBeat.medium], gap: Duration(milliseconds: 130)),
      win: (beats: [HapticBeat.light, HapticBeat.light, HapticBeat.light], gap: Duration(milliseconds: 110))),
  deep('sine:0.6',
      hit: (beats: [HapticBeat.medium], gap: Duration.zero),
      miss: (beats: [HapticBeat.heavy, HapticBeat.heavy], gap: Duration(milliseconds: 170)),
      win: (beats: [HapticBeat.medium, HapticBeat.heavy], gap: Duration(milliseconds: 180))),
  chipbass('square:0.65',
      hit: (beats: [HapticBeat.medium, HapticBeat.click], gap: Duration(milliseconds: 60)),
      miss: (beats: [HapticBeat.heavy, HapticBeat.heavy, HapticBeat.heavy], gap: Duration(milliseconds: 100)),
      win: (beats: [HapticBeat.heavy, HapticBeat.medium, HapticBeat.heavy], gap: Duration(milliseconds: 100))),
  buzz('sawtooth:1.5',
      hit: (beats: [HapticBeat.light, HapticBeat.light, HapticBeat.light], gap: Duration(milliseconds: 40)),
      miss: (beats: [HapticBeat.heavy, HapticBeat.heavy, HapticBeat.heavy, HapticBeat.heavy], gap: Duration(milliseconds: 45)),
      win: (beats: [HapticBeat.medium, HapticBeat.medium, HapticBeat.medium, HapticBeat.medium, HapticBeat.medium], gap: Duration(milliseconds: 50)));

  const SoundPack(this.value, {required this.hit, required this.miss, required this.win});

  /// Значение товара в магазине — его и хранит общая память.
  final String value;
  final HapticPattern hit, miss, win;

  static const key = '${SharedState.prefix}sound_pack';

  static SoundPack? byValue(Object? value) {
    for (final pack in values) {
      if (pack.value == value) return pack;
    }
    return null;
  }

  /// Надетый набор; `null` — обычные звуки и вибрация.
  static SoundPack? of(SharedState s) => byValue(s.get(key));

  /// Надетый набор для звукового движка: ему память не передают. Обновляет `AppLook.refresh`.
  static final worn = ValueNotifier<SoundPack?>(null);

  String asset(String sound) => 'game_sfx_packs/$name/$sound.wav';
}
