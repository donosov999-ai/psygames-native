#!/usr/bin/env python3
"""Семейства звуков игр: 7 семейств по 7 звуков (задача shell-game-sounds-level-up-20270102-915).

Какая игра к какому семейству относится — lib/shell/game_sound_family.dart. Здесь только тембры:
карта шелестит, фишка стучит, шарик булькает. Смысл один у всех: «верно» вверх, «ошибка» вниз,
«победа» — четыре ступени вверх. Чужих записей нет, всё синтезировано.

Ноты, склейка и громкость — общие с наборами магазина (gen-sound-packs.py).
Формат: моно, 44,1 кГц, PCM16. Запуск из flutter/: python3 tools/gen-sound-families.py
"""
import importlib.util
import math
import random
import struct
import wave
from pathlib import Path

spec = importlib.util.spec_from_file_location('packs', Path(__file__).with_name('gen-sound-packs.py'))
packs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(packs)
note, seq, loud, RATE = packs.note, packs.seq, packs.loud, packs.RATE
C4, E4, G4, C5, D5, E5, G5, A5, B5, C6, E6, G6, B6, C7 = (
    packs.C4, packs.E4, packs.G4, packs.C5, packs.D5, packs.E5, packs.G5, packs.A5, packs.B5, packs.C6,
    packs.E6, packs.G6, packs.B6, packs.C7)


def mix(*layers):
    out = [0.0] * max(len(x) for x, _ in layers)
    for x, gain in layers:
        for i, v in enumerate(x):
            out[i] += v * gain
    return out


def noise(ms, low, high, attack=3, decay=5.0, seed=1):
    """Шорох в полосе low…high Гц: бумага, сукно, палец по столу."""
    rnd, n = random.Random(seed), int(RATE * ms / 1000)
    kl, kh = 1 - math.exp(-2 * math.pi * high / RATE), 1 - math.exp(-2 * math.pi * low / RATE)
    a, out, top, bottom = max(1, int(RATE * attack / 1000)), [], 0.0, 0.0
    for i in range(n):
        top += kl * (rnd.uniform(-1, 1) - top)
        bottom += kh * (top - bottom)
        out.append((top - bottom) * min(1, i / a) * math.exp(-decay * i / n) * min(1, (n - i) / 60))
    return out


def wood(f, ms=90, decay=9.0):
    """Стук по дереву: негармоничные обертоны быстро гаснут."""
    return mix((note('sine', f, ms, attack=1, release=12, decay=decay), 1),
               (note('sine', f * 2.57, ms * .5, attack=1, release=8, decay=decay), .45),
               (noise(14, 900, 6000, attack=1, decay=4), .7))


def drop(f, ms=110, rise=1.9):
    """Капля: высота быстро взлетает."""
    return note('sine', f, ms, f1=f * rise, attack=4, release=35, decay=2.2)


def key(f, ms=70):
    """Клавиша: мягкий щелчок и короткий тон."""
    return mix((note('triangle', f, ms, attack=1, release=18, decay=4.5), 1), (noise(9, 1800, 9000, attack=1), .35))


def pluck(f, ms=170):
    """Щипок струны."""
    return mix((note('triangle', f, ms, attack=1, release=40, decay=5.5), 1),
               (note('sine', f * 2, ms * .6, attack=1, release=20, decay=6), .35))


def ping(f, ms=60, **k):
    return note('velvet', f, ms, attack=2, release=18, decay=1.8, **k)


def breath(f, ms=200, **k):
    return note('sine', f, ms, attack=28, release=90, decay=1.2, **k)


def card(f, ms=120, seed=1):
    """Карта: шлепок о сукно и тёплый тон под ним."""
    return mix((noise(45, 700, 5000, decay=6, seed=seed), .9), (note('triangle', f, ms, attack=3, release=40, decay=3.5), .8))


def family_sounds():
    return {
        'cards': {
            'correct': seq(card(G5, 110), card(C6, 190, seed=2), overlap=40),
            'wrong': seq(card(E4, 120), card(C4, 190, seed=2), overlap=35),
            'victory': seq(*[card(f, 120, seed=i) for i, f in enumerate((C5, E5, G5))], card(C6, 400, seed=9), overlap=30),
            'selection': noise(45, 1400, 7000, decay=5),
            'transfer': noise(120, 900, 4200, attack=45, decay=2.5, seed=3),
            'landing': mix((noise(55, 400, 3200, decay=8, seed=4), 1), (note('sine', 210, 60, attack=1, release=20, decay=7), .5)),
            'group': seq(*[noise(38, 1100, 6000, decay=5, seed=s) for s in (5, 6, 7)], card(E5, 110, seed=8), overlap=8),
        },
        'blocks': {
            'correct': seq(wood(G5, 90), wood(C6, 170, decay=6), overlap=10),
            'wrong': seq(wood(E4, 110, decay=6), wood(C4, 180, decay=5), overlap=10),
            'victory': seq(*[wood(f, 130) for f in (C5, E5, G5)], wood(C6, 360, decay=5), overlap=20),
            'selection': wood(A5, 40),
            'transfer': seq(wood(D5, 40), wood(G5, 45)),
            'landing': mix((wood(330, 90), 1), (noise(20, 300, 2500, attack=1), .5)),
            'group': seq(*[wood(f, 65) for f in (G4, C5, E5)]),
        },
        'drops': {
            'correct': seq(drop(G5 * .8, 110, 1.3), drop(C6 * .85, 180, 1.35), overlap=30),
            'wrong': seq(drop(E4, 130, .8), drop(C4, 200, .72), overlap=25),
            'victory': seq(*[drop(f * .85, 130, 1.3) for f in (C5, E5, G5)], drop(C6 * .85, 360, 1.3), overlap=25),
            'selection': drop(E5, 50, 1.5),
            'transfer': seq(drop(G4, 55, 1.6), drop(C5, 55, 1.6), overlap=8),
            'landing': drop(C5, 95, .55),
            'group': seq(*[drop(f, 75, 1.5) for f in (G4, C5, E5)], overlap=12),
        },
        'symbols': {
            'correct': seq(key(A5, 80), key(E6, 150), overlap=10),
            'wrong': seq(key(E4, 100), key(220, 170), overlap=10),
            'victory': seq(*[key(f, 110) for f in (C5, G5, C6)], key(E6, 340), overlap=15),
            'selection': key(C6, 32),
            'transfer': key(G5, 50),
            'landing': key(E5, 55),
            'group': seq(*[key(f, 55) for f in (E5, A5, C6)]),
        },
        'lines': {
            'correct': seq(pluck(E5, 130), pluck(B5, 230), overlap=50),
            'wrong': seq(pluck(E4, 150), pluck(C4, 220), overlap=45),
            'victory': seq(*[pluck(f, 170) for f in (C5, E5, G5)], pluck(C6, 440), overlap=65),
            'selection': pluck(G5, 60),
            'transfer': pluck(A5, 80),
            'landing': pluck(D5, 90),
            'group': seq(*[pluck(f, 110) for f in (D5, G5, B5)], overlap=50),
        },
        'quick': {
            'correct': seq(ping(C6, 45), ping(G6, 75)),
            'wrong': seq(ping(E4, 60), ping(C4, 95)),
            'victory': seq(*[ping(f, 70) for f in (C5, G5, C6, E6)], ping(G6, 220)),
            'selection': ping(E6, 28),
            'transfer': ping(G5, 45, f1=C6),
            'landing': ping(G5, 40, f1=E5),
            'group': seq(*[ping(f, 40) for f in (G5, C6, E6)]),
        },
        'calm': {
            'correct': seq(breath(G4, 190), breath(C5, 240), overlap=90),
            'wrong': seq(breath(E4, 190), breath(C4, 250), overlap=90),
            'victory': seq(*[breath(f, 260) for f in (C4, E4, G4)], breath(C5, 480), overlap=110),
            'selection': breath(C5, 90),
            'transfer': breath(G4, 150, f1=C5),
            'landing': breath(A5 / 2, 120),
            'group': seq(*[breath(f, 150) for f in (E4, G4, C5)], overlap=80),
        },
    }


# Ход звучит чаще ответа, поэтому тише. Спокойное семейство тише остальных.
LEVEL = {'correct': 1.0, 'wrong': .9, 'victory': 1.0, 'selection': .35, 'transfer': .45, 'landing': .5, 'group': .8}
QUIET = {'calm': .75}


def main():
    ref, total = loud(packs.read(packs.ROOT / 'game_sfx_pilot' / 'answer_correct.wav')), 0
    for family, sounds in family_sounds().items():
        folder = packs.ROOT / 'game_sfx_families' / family
        folder.mkdir(parents=True, exist_ok=True)
        for name, s in sounds.items():
            want = ref * LEVEL[name] * QUIET.get(family, 1)
            for _ in range(6):  # щелчок упёрся в потолок раньше, чем стало слышно тон, — прижимаем пики
                peak = max(map(abs, s))
                if want / loud(s) * peak <= .9:
                    break
                s = [math.tanh(1.5 * v / peak) for v in s]
            gain = min(want / loud(s), .9 / max(map(abs, s)))
            data = b''.join(struct.pack('<h', int(v * gain * 32767)) for v in s)
            with wave.open(str(folder / f'{name}.wav'), 'wb') as w:
                w.setnchannels(1)
                w.setsampwidth(2)
                w.setframerate(RATE)
                w.writeframes(data)
            total += len(data)
            print(f'{family:8} {name:10} {len(s) / RATE * 1000:4.0f} мс  громкость {loud([v * gain for v in s]) / ref:.2f}')
    print(f'всего {total // 1024} КБ')


if __name__ == '__main__':
    main()
