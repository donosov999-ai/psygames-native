#!/usr/bin/env python3
"""Звуковые наборы магазина: 7 наборов по 7 звуков (задача psygames-shop-sound-packs-20270102-911).

Денис 02.01.2027: «давай пропишем под них звуки и виброотклики, раз уже в магазин их делали».
Тембр каждого набора — по его описанию в магазине (cosDesc_sound_*). Смысл звука один во всех
наборах: «верно» идёт вверх, «ошибка» вниз, «победа» — четыре ступени вверх. Чужих записей нет.

Громкость равняется по нынешним звукам приложения (assets/game_sfx_pilot), иначе «пила» и «квадрат»
кричат рядом с чистым тоном: меряется самое громкое окно 50 мс после среза низа, который динамик
телефона всё равно не играет.

Формат: моно, 44,1 кГц, PCM16. Запуск из flutter/: python3 tools/gen-sound-packs.py
"""
import math
import struct
import wave
from pathlib import Path

RATE = 44100
ROOT = Path(__file__).resolve().parent.parent / 'assets'
OUT = ROOT / 'game_sfx_packs'
TOP = 11000  # выше обертоны не строим: на телефоне это только шипение


def harmonics(shape):
    if shape == 'square':
        return lambda k: 1 / k if k % 2 else 0
    if shape == 'triangle':
        return lambda k: (1 if k % 4 == 1 else -1) / k ** 2 if k % 2 else 0
    if shape == 'saw':
        return lambda k: 1 / k
    return lambda k: {1: 1, 2: .32, 3: .14}.get(k, 0) if shape == 'velvet' else float(k == 1)


BELL = [(1, 1, 1), (2.76, .5, .55), (5.4, .22, .3)]  # частота, сила, доля времени


def note(shape, f0, ms, f1=None, attack=6, release=40, decay=0.0, buzz=0.0, detune=0.0):
    """Одна нота: f0 → f1, огибающая, спад, «дребезг» buzz Гц и расстроенный второй голос."""
    n, f1 = int(RATE * ms / 1000), f1 or f0
    a, r = max(1, int(RATE * attack / 1000)), max(1, int(RATE * release / 1000))
    out = [0.0] * n
    for shift in ([1.0] if not detune else [1 - detune, 1 + detune]):
        if shape == 'bell':
            voices = [(m, g, d) for m, g, d in BELL if f0 * m < TOP]
        else:
            amp = harmonics(shape)
            voices = [(k, amp(k), 1) for k in range(1, 60) if k * max(f0, f1) < TOP and amp(k)]
        for mult, gain, life in voices:
            phase = 0.0
            for i in range(n):
                x = i / n
                f = f0 * (f1 / f0) ** x * shift * mult
                phase += 2 * math.pi * f / RATE
                fade = math.exp(-decay * x / life) if decay else 1.0
                out[i] += gain * fade * math.sin(phase)
    for i in range(n):
        env = min(1.0, i / a) * min(1.0, (n - i) / r)
        if buzz:
            env *= .55 + .45 * (1 if (i * buzz / RATE) % 1 < .6 else -.6)
        out[i] *= env
    return out


def seq(*parts, overlap=0):
    """Ноты друг за другом; overlap мс — хвост предыдущей под началом следующей (колокольчики)."""
    out, at = [], 0
    for p in parts:
        if isinstance(p, (int, float)):
            at += int(RATE * p / 1000)
            continue
        end = at + len(p)
        out.extend([0.0] * (end - len(out)))
        for i, v in enumerate(p):
            out[at + i] += v
        at = end - int(RATE * overlap / 1000)
    return out


def loud(s):
    """Самое громкое окно 50 мс после среза ниже 300 Гц."""
    k, prev_x, prev_y, y = 1 / (1 + 2 * math.pi * 300 / RATE), 0.0, 0.0, []
    for x in s:
        prev_y = k * (prev_y + x - prev_x)
        prev_x = x
        y.append(prev_y * prev_y)
    w = int(RATE * .05)
    y += [0.0] * max(0, w - len(y))
    acc = best = sum(y[:w])
    for i in range(w, len(y)):
        acc += y[i] - y[i - w]
        best = max(best, acc)
    return math.sqrt(best / w)


def read(path):
    with wave.open(str(path)) as w:
        return [v / 32767 for v in struct.unpack(f'<{w.getnframes()}h', w.readframes(w.getnframes()))]


C4, E4, G4, C5, D5, E5, G5, A5, B5, C6, E6, G6, B6, C7 = (
    261.6, 329.6, 392.0, 523.3, 587.3, 659.3, 784.0, 880.0, 987.8, 1046.5, 1318.5, 1568.0, 1975.5, 2093.0)


def pack_sounds():
    retro = lambda f, ms, **k: note('square', f, ms, attack=2, release=12, **k)
    soft = lambda f, ms, **k: note('triangle', f, ms, attack=10, release=70, decay=3.2, **k)
    arcade = lambda f, ms, **k: note('saw', f, ms, attack=3, release=25, detune=.004, **k)
    crystal = lambda f, ms, **k: note('bell', f, ms, attack=2, release=60, decay=4.5, **k)
    deep = lambda f, ms, **k: note('velvet', f, ms, attack=14, release=90, decay=1.6, **k)
    chip = lambda f, ms, **k: note('square', f, ms, attack=2, release=26, decay=.7, **k)
    drill = lambda f, ms, **k: note('saw', f, ms, attack=2, release=14, buzz=62, **k)
    return {
        # 8-битный квадратный синтез — как старая консоль
        'retro': {
            'correct': seq(retro(B5, 60), retro(E6, 130)),
            'wrong': seq(retro(E4, 70), retro(C4, 70), retro(196, 110)),
            'victory': seq(*[retro(f, 75) for f in (C5, E5, G5, C6, G5)], retro(C6, 240)),
            'selection': retro(A5, 32),
            'transfer': seq(retro(E5, 35), retro(A5, 45)),
            'landing': seq(retro(G4, 35), retro(E4, 45)),
            'group': seq(*[retro(f, 45) for f in (G5, C6, E6)]),
        },
        # Тёплый треугольный тон — мягче обычного
        'soft': {
            'correct': seq(soft(G5, 110), soft(C6, 190), overlap=50),
            'wrong': seq(soft(E4, 130), soft(C4, 200), overlap=40),
            'victory': seq(*[soft(f, 170) for f in (C5, E5, G5)], soft(C6, 420), overlap=60),
            'selection': soft(E5, 70),
            'transfer': soft(D5, 120, f1=G5),
            'landing': soft(G4, 110, f1=E4),
            'group': seq(*[soft(f, 120) for f in (E5, G5, C6)], overlap=55),
        },
        # Звонкий пилообразный — ярко, по-аркадному
        'arcade': {
            'correct': seq(arcade(C5, 90, f1=C6), arcade(E6, 90)),
            'wrong': arcade(440, 240, f1=147),
            'victory': seq(*[arcade(f, 60) for f in (C5, G5, C6, E6, C6, E6)], arcade(G6, 230)),
            'selection': arcade(C6, 35),
            'transfer': arcade(G5, 80, f1=C7),
            'landing': arcade(E5, 80, f1=C4),
            'group': seq(*[arcade(f, 50) for f in (C6, E6, G6)]),
        },
        # Высокий чистый тон — звонко и легко
        'crystal': {
            'correct': seq(crystal(E6, 150), crystal(B6, 320), overlap=75),
            'wrong': seq(crystal(D5, 170), crystal(E4, 300), overlap=60),
            'victory': seq(*[crystal(f, 210) for f in (C6, E6, G6)], crystal(C7, 620), overlap=115),
            'selection': crystal(G6, 90),
            'transfer': seq(crystal(E6, 90), crystal(G6, 130), overlap=50),
            'landing': crystal(B5, 150),
            'group': seq(*[crystal(f, 150) for f in (G6, B6, C7)], overlap=90),
        },
        # Низкий бархатный тон — солидно и спокойно
        'deep': {
            'correct': seq(deep(C4, 120), deep(G4, 220), overlap=45),
            'wrong': seq(deep(220, 150), deep(165, 250), overlap=40),
            'victory': seq(*[deep(f, 190) for f in (196, C4, E4)], deep(G4, 480), overlap=60),
            'selection': deep(E4, 80),
            'transfer': deep(C4, 130, f1=G4),
            'landing': deep(E4, 130, f1=196),
            'group': seq(*[deep(f, 130) for f in (C4, E4, G4)], overlap=55),
        },
        # Низкий квадратный — басовитый 8-бит
        'chipbass': {
            'correct': seq(chip(196, 60), chip(C4, 60), chip(G4, 120)),
            'wrong': seq(chip(165, 90), 25, chip(123, 180)),
            'victory': seq(*[chip(f, 85) for f in (131, 196, C4, 196, C4, E4)], chip(G4, 260)),
            'selection': chip(C4, 35),
            'transfer': seq(chip(C4, 40), chip(E4, 50)),
            'landing': chip(220, 70, f1=110),
            'group': seq(*[chip(f, 55) for f in (C4, E4, G4)]),
        },
        # Высокий пилообразный — резко и дерзко
        'buzz': {
            'correct': seq(drill(E5, 80), 12, drill(B5, 120)),
            'wrong': drill(294, 300, f1=185),
            'victory': seq(*[x for f in (C5, E5, G5) for x in (drill(f, 80), 14)], drill(C6, 280)),
            'selection': drill(A5, 40),
            'transfer': drill(C5, 100, f1=A5),
            'landing': drill(G5, 90, f1=E4),
            'group': seq(*[x for f in (E5, G5, B5) for x in (drill(f, 50), 8)]),
        },
    }


def main():
    ref = loud(read(ROOT / 'game_sfx_pilot' / 'answer_correct.wav'))
    # Ход звучит чаще ответа, поэтому тише; победа — как ответ.
    level = {'correct': 1.0, 'wrong': .95, 'victory': 1.0, 'selection': .35, 'transfer': .5, 'landing': .5, 'group': .8}
    total = 0
    for pack, sounds in pack_sounds().items():
        folder = OUT / pack
        folder.mkdir(parents=True, exist_ok=True)
        for name, s in sounds.items():
            gain = min(ref * level[name] / loud(s), .9 / max(map(abs, s)))
            data = b''.join(struct.pack('<h', int(max(-1, min(1, v * gain)) * 32767)) for v in s)
            with wave.open(str(folder / f'{name}.wav'), 'wb') as w:
                w.setnchannels(1)
                w.setsampwidth(2)
                w.setframerate(RATE)
                w.writeframes(data)
            total += len(data)
            print(f'{pack:9} {name:10} {len(s) / RATE * 1000:4.0f} мс  громкость {loud([v * gain for v in s]) / ref:.2f}  пик {max(map(abs, s)) * gain:.2f}')
    print(f'всего {total // 1024} КБ')


if __name__ == '__main__':
    main()
