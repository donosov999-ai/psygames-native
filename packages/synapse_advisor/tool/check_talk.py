#!/usr/bin/env python3
"""Перевод фраз Синапса: python3 tool/check_talk.py es [--part]. Молчит о том, что верно; иначе код 1.
Строка N раздела = перевод строки N того же раздела talk_ru.txt. Метки @win/@teen не пишутся: их добавит сборка."""
import re, sys, unicodedata, pathlib
here = pathlib.Path(__file__).parent
def read(l):
    d, g = {}, None
    for n, x in enumerate((here / f"talk_{l}.txt").read_text(encoding="utf-8").splitlines(), 1):
        if x.startswith("## "): g = x[3:].strip(); d[g] = []
        elif x.strip(): d[g].append((n, x.strip()))
    return d
SCRIPT = {"ru": "CYRILLIC", "ja": "HIRAGANA|KATAKANA|CJK", "ko": "HANGUL", "zh": "CJK", "zh-Hant": "CJK", "ar": "ARABIC", "hi": "DEVANAGARI", "th": "THAI"}
def width(s): return sum(0 if unicodedata.combining(c) else 1.8 if unicodedata.east_asian_width(c) in "WF" else 1 for c in s)
l = sys.argv[1]; part = "--part" in sys.argv; ru, t = read("ru"), read(l); bad = []; seen = {}
if list(t) != [g for g in ru if not part or g in t]: bad.append(f"разделы не те или не в том порядке: {[g for g in ru if g not in t]}")
for g, lines in t.items():
    if g not in ru: continue
    if len(lines) != len(ru[g]): bad.append(f"## {g}: строк {len(lines)}, нужно {len(ru[g])}")
    for i, (n, x) in enumerate(lines):
        if l == "ru": x = re.sub(r"^(@\w+ )+", "", x)
        def e(why): bad.append(f"{n} [{g} {i+1}] {why}: {x}")
        if width(x) > 100: e(f"длинно, {width(x):.0f} > 100")
        if l != "ru" and x.startswith(("@", "-", "*", "#")) or re.match(r"\d+[.)]\s", x) or "\t" in x or "{" in x: e("лишняя разметка")
        if "—" in x or " – " in x: e("тире: перестрой фразу")
        k = re.sub(r"[\W_]+", "", x.lower())
        if k in seen: e(f"дубль строки {seen[k]}")
        seen[k] = n
        names = [unicodedata.name(c, "") for c in x if c.isalpha()]
        want = SCRIPT.get(l, "LATIN")
        ok = sum(bool(re.match(want, a)) for a in names)
        if names and ok < len(names) * (1 if want in ("LATIN", "CYRILLIC") else .85): e("чужие буквы")
print("\n".join(bad[:60]) or f"{l}: {sum(map(len, t.values()))} OK"); sys.exit(bool(bad))
