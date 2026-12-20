#!/usr/bin/env python3
"""
🔤 СЛОВА ДЛЯ РЕЖИМА «УГАДАЙ СЛОВО» — загадки и приёмник попыток, шесть языков.

Выход: `flutter/assets/guess/<lang>.json` = {"answers": [...], "accept": [...]}
  · answers — что загадываем: слово из 5 букв, есть в орфословаре (основа, а не
    форма), входит в TOP частот, не взрослое, не имя;
  · accept  — что принимаем как попытку: answers ∪ все пятибуквенные основы словаря
    ∪ пятибуквенные слова частотного списка. Попытку судит словарь, а не наш набор:
    бонус «Все слова» знает 4–9 тыс. слов, и честное слово получало бы «мимо».

════════════════════════════════════════════════════════════════════════════════
ИСТОЧНИКИ — лицензии прочитаны файлом в соседних сборщиках, здесь не повторяю:
  ru  Goudron/ru-spelling-dictionary `ru_RU.dic` (MPL-2.0, KOI8-R) — build_ru_targets.py
  en  dwyl `words_alpha.txt` (Moby, общественное достояние)       — build_en_targets.py
  es  RLA-ES `es_index.dic` (MPL по выбору берущего)             — build_es_targets.py
  fr  Grammalecte `fr_index.dic` (MPL-2.0)                        — build_fr_targets.py
  it  Викиданные, лексемы `it_lexemes.csv` (CC0)                  — build_it_targets.py
  pt  Викиданные, лексемы `pt_lexemes.csv` (CC0)                  — build_pt_targets.py
  частоты — hermitdave/FrequencyWords (MIT): `<lang>_50k.txt`, у ru `ru_full.txt`.

⚠️ Файлы словарей в git не лежат (.gitignore: *.dic, *_50k.txt) — их качают
сборщики наборов. Папку с ними передать `--src` (по умолчанию — рядом со скриптом).

Запуск:  python3 build_guess_words.py --src <wordlist-build со словарями> [--top 20000]
"""
import argparse
import csv
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from adult_words import взрослое  # noqa: E402
from build_ru_targets import ВЗРОСЛОЕ as ВЗРОСЛОЕ_RU  # noqa: E402
from build_en_targets import БРАНЬ_ЕЩЁ, ВСЁ_ЖЕ_СЛОВА  # noqa: E402

LEN = 5
LANGS = ['ru', 'en', 'es', 'fr', 'it', 'pt']
KEYBOARD_ROWS = {
    'ru': ['ЙЦУКЕНГШЩЗХЪ', 'ФЫВАПРОЛДЖЭ', 'ЯЧСМИТЬБЮ'],
    'en': ['QWERTYUIOP', 'ASDFGHJKL', 'ZXCVBNM'],
    'es': ['QWERTYUIOP', 'ASDFGHJKLÑ', 'ZXCVBNM'],
    'fr': ['AZERTYUIOP', 'QSDFGHJKLM', 'WXCVBN'],
    'it': ['QWERTYUIOP', 'ASDFGHJKL', 'ZXCVBNM'],
    'pt': ['QWERTYUIOP', 'ASDFGHJKL', 'ZXCVBNM'],
}
SAMPLE_LETTERS = {
    'ru': 'КОШРАЛМТ',
    'en': 'PLANTSOR',
    'es': 'PLANTSOR',
    'fr': 'PLANTSOR',
    'it': 'PLANTSOR',
    'pt': 'PLANTSOR',
}

# Алфавит языка: попытка из других букв не принимается, клавиатура строится из него.
ALPHABET = {
    'ru': 'АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ',
    'en': 'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
    'es': 'ABCDEFGHIJKLMNÑOPQRSTUVWXYZ',
    'fr': 'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
    'it': 'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
    'pt': 'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
}

# 🔴 Диакритика снимается там, где её не набрать на нашей клавиатуре: у fr/it/pt
# буквы с акцентом сводятся к базовой (как в наборе у es в «Анаграммах» — teoria).
# У ru «Ё» → «Е»: в загадке и в попытке одинаково, иначе «ЁЛКА» не угадать с «Е».
FOLD = {
    'ru': {'Ё': 'Е'},
    'es': {'Á': 'A', 'É': 'E', 'Í': 'I', 'Ó': 'O', 'Ú': 'U', 'Ü': 'U'},
    'fr': {'À': 'A', 'Â': 'A', 'Ä': 'A', 'Ç': 'C', 'É': 'E', 'È': 'E', 'Ê': 'E', 'Ë': 'E',
           'Î': 'I', 'Ï': 'I', 'Ô': 'O', 'Ö': 'O', 'Ù': 'U', 'Û': 'U', 'Ü': 'U', 'Ÿ': 'Y',
           'Œ': None, 'Æ': None},
    'it': {'À': 'A', 'È': 'E', 'É': 'E', 'Ì': 'I', 'Í': 'I', 'Î': 'I', 'Ò': 'O', 'Ó': 'O',
           'Ù': 'U', 'Ú': 'U'},
    'pt': {'Á': 'A', 'À': 'A', 'Â': 'A', 'Ã': 'A', 'Ç': 'C', 'É': 'E', 'Ê': 'E', 'Í': 'I',
           'Ó': 'O', 'Ô': 'O', 'Õ': 'O', 'Ú': 'U', 'Ü': 'U'},
    'en': {},
}


def norm(lang, word):
    """Слово → верхний регистр, свёртка диакритики; None — если не слово алфавита."""
    out = []
    for ch in word.strip().upper():
        ch = FOLD[lang].get(ch, ch)
        if ch is None or ch not in ALPHABET[lang]:
            return None
        out.append(ch)
    return ''.join(out)


def hunspell_stems(path, encoding):
    """Основы .dic: первая строка — счётчик, после основы — «/флаги»."""
    with open(path, encoding=encoding, errors='strict') as f:
        next(f)
        for line in f:
            stem = line.split('/', 1)[0].split('\t', 1)[0].strip()
            if stem and stem[0].islower():  # с заглавной — имена, топонимы, аббревиатуры
                yield stem


def dictionary(lang, src):
    if lang == 'ru':
        return hunspell_stems(os.path.join(src, 'ru_RU.dic'), 'koi8-r')
    if lang in ('es', 'fr'):
        return hunspell_stems(os.path.join(src, f'{lang}_index.dic'), 'utf-8')
    if lang == 'en':
        return (w.strip() for w in open(os.path.join(src, 'words_alpha.txt'), encoding='utf-8'))
    with open(os.path.join(src, f'{lang}_lexemes.csv'), encoding='utf-8') as f:
        return [row['lemma'] for row in csv.DictReader(f) if row['lemma'][:1].islower()]


def frequency(lang, src):
    """Слова частотного списка по рангу (первая встреча — ранг)."""
    name = 'ru_full.txt' if lang == 'ru' else f'{lang}_50k.txt'
    ranked = []
    with open(os.path.join(src, name), encoding='utf-8') as f:
        for line in f:
            parts = line.split()
            if parts:
                ranked.append(parts[0])
    return ranked


def names(here):
    """Имена — только у en: у словарей Hunspell имена с заглавной уже отсеяны."""
    with open(os.path.join(here, 'first_names.txt'), encoding='utf-8') as f:
        return {w.strip().upper() for w in f if w.strip()}


def banned_words(lang, src, here):
    """Одна граница с наборами «Анаграмм»: свой список языка + LDNOOBW, где он разобран."""
    words = set(взрослое(lang))
    if lang == 'ru':
        words |= ВЗРОСЛОЕ_RU
    if lang == 'en':
        with open(os.path.join(src, 'ldnoobw_en.txt'), encoding='utf-8') as f:
            words |= {w.strip().lower() for w in f if w.strip().isalpha()}
        words = (words | БРАНЬ_ЕЩЁ) - ВСЁ_ЖЕ_СЛОВА
        words |= {n.lower() for n in names(here)}
    return {w for w in (norm(lang, x) for x in words) if w}


# Разобрано глазами по выборке загадок 19.12.2026: оскорбление человека (`fatso`,
# `garce`) и имена/марки, которых нет в списках имён (`walsh`, `sears`, `tesla`, `бишоп`).
ЕЩЁ_НЕ_ЗАГАДЫВАТЬ = {
    'en': {'fatso', 'walsh', 'sears', 'could', 'would', 'should'},
    'fr': {'garce'},
    'it': {'tesla'},
    'ru': {'бишоп', 'айфон'},
}


def vetted_targets(lang, here):
    """Цели «Анаграмм» из 5 букв: уже без имён, форм и брани — разобраны их сборщиками."""
    path = os.path.join(here, '..', 'flutter', 'assets', 'words', f'{lang}.json')
    with open(path, encoding='utf-8') as f:
        bank = json.load(f)
    return {w for e in bank for w in [e['base']] + e['words']}


def proper_only_en():
    """Слова, которые в /usr/share/dict/words есть ТОЛЬКО с заглавной: Spain, Jonas, Abner."""
    path = '/usr/share/dict/words'
    if not os.path.exists(path):
        return set()
    low, cap = set(), set()
    for w in open(path, encoding='utf-8'):
        w = w.strip()
        (cap if w[:1].isupper() else low).add(w.lower())
    return {w.upper() for w in cap - low}


def ru_noun_filter():
    """Загадка по-русски — существительное в начальной форме (так ждёт игрок жанра)."""
    import pymorphy3  # есть в wordlist-build/.venv
    from build_ru_targets import ИМЕННЫЕ
    m = pymorphy3.MorphAnalyzer()

    def ok(w):
        parses = m.parse(w.lower())
        if any(ИМЕННЫЕ & set(p.tag.grammemes) for p in parses):
            return False
        return any(p.is_known and p.normal_form == w.lower() and 'NOUN' in p.tag
                   and p.tag.case == 'nomn' and p.tag.number == 'sing' for p in parses)

    def known(w):
        return any(p.is_known for p in m.parse(w.lower()))
    return ok, known


def build(lang, src, top, here):
    stems = {w for w in (norm(lang, s) for s in dictionary(lang, src)) if w and len(w) == LEN}
    ranked = frequency(lang, src)
    rank = {}
    for i, x in enumerate(ranked):
        w = norm(lang, x)
        if w and len(w) == LEN:
            rank.setdefault(w, i)
    vetted = {w for w in (norm(lang, x) for x in vetted_targets(lang, here)) if w and len(w) == LEN}
    banned = banned_words(lang, src, here)
    answers = {w for w in vetted if rank.get(w, 10**9) < top and w not in banned}
    if lang == 'ru':
        noun, known = ru_noun_filter()
        answers = {w for w in answers if noun(w)}
        freq_ok = {w for w, r in rank.items() if r < 150_000 and known(w)}
    else:
        answers &= stems                       # fr `after`, `about` — не слова языка
        freq_ok = {w for w, r in rank.items() if r < 50_000}
    if lang == 'en':
        answers -= proper_only_en()
        allw = {w for w in (norm(lang, x) for x in dictionary(lang, src)) if w}
        # Загадка — словарная форма: `beams`, `hurts`, `asked`, `glued` угадываются как
        # «слово + окончание» и в жанре не загадываются. Попыткой они принимаются.
        answers = {w for w in answers
                   if not (w.endswith('S') and not w.endswith('SS') and (w[:-1] in allw or w[:-2] in allw))
                   and not (w.endswith('ED') and (w[:-2] in allw or w[:-1] in allw))}
    answers -= {norm(lang, w) for w in ЕЩЁ_НЕ_ЗАГАДЫВАТЬ.get(lang, ())}
    accept = sorted(stems | freq_ok | answers)
    return {
        'answers': sorted(answers),
        'accept': accept,
        'keyboardRows': KEYBOARD_ROWS[lang],
        'sampleLetters': SAMPLE_LETTERS[lang],
    }


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    ap = argparse.ArgumentParser()
    ap.add_argument('--src', default=here)
    ap.add_argument('--top', type=int, default=20000)
    ap.add_argument('--out', default=os.path.join(here, '..', 'flutter', 'assets', 'guess'))
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    for lang in LANGS:
        data = build(lang, a.src, a.top, here)
        with open(os.path.join(a.out, f'{lang}.json'), 'w', encoding='utf-8') as f:
            json.dump(data, f, ensure_ascii=False, separators=(',', ':'))
        print(f'{lang}: загадок {len(data["answers"])}, принимается {len(data["accept"])}')


if __name__ == '__main__':
    main()
