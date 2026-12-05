#!/usr/bin/env python3
"""Build the local PsyGames word-recognition banks (requires msgpack 1.1.2)."""

from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from importlib import import_module
import json
import random
import unicodedata

levels = import_module("build-vocabulary-levels")
ITEMS_PER_LABEL = 120


def letter_group(char, lang, vowels, hindi_consonants):
    name = unicodedata.name(char, "")
    script = name.split(" ", 1)[0]
    if lang == "hi":
        return "devanagari" if char in hindi_consonants else None
    if lang in {"ar", "ja", "ko", "zh"} and script == "LATIN":
        return None
    if lang == "ar" and char in "ءآأإؤئاةى":
        return None
    if lang == "es" and char == "q":
        return None
    if script == "CJK":
        return "han" if name.startswith("CJK UNIFIED IDEOGRAPH") else None
    if script == "HANGUL":
        return "hangul" if name.startswith("HANGUL SYLLABLE") else None
    if script not in {"LATIN", "CYRILLIC", "DEVANAGARI", "ARABIC", "HIRAGANA", "KATAKANA"}:
        return None
    if not name.startswith(("HIRAGANA LETTER", "KATAKANA LETTER")) and " LETTER " not in name:
        return None
    base = unicodedata.normalize("NFD", char)[0]
    return script, base.lower() in vowels


def key(word, lang):
    word = levels.norm(word)
    if lang == "ru":
        return word.replace("ё", "е")
    if lang == "ar":
        return "".join(char for char in word if not unicodedata.category(char).startswith("M"))
    return word


def build(lang, rows, letters, frequency_index):
    ranks, source = levels.frequencies(lang)
    if source != frequency_index["languages"][lang]["frequencySource"]:
        raise ValueError(f"Unexpected frequency corpus for {lang}")
    known = set(ranks)
    known.update(key(word, lang) for word in ranks if lang == "ar")
    real_forms = {}
    for row in rows:
        word = unicodedata.normalize("NFKC", row[lang]).strip()
        if lang == "en":
            word = word.removeprefix("to ")
        known.add(key(word, lang))
        if len(word) >= 2 and all(unicodedata.category(c)[0] in "LM" for c in word):
            real_forms.setdefault(key(word, lang), word)

    vowels = set(letters["vowels"].get(lang, "")) | set({
        "fr": "aeiouy", "it": "aeiou", "ar": "اوي",
    }.get(lang, ""))
    words = list(real_forms.values())
    hindi_consonants = set(letters["devanagari"])
    pools = {}
    bigrams = Counter()
    for word in words:
        bounded = ["^", *(char.lower() for char in word), "$"]
        bigrams.update(zip(bounded, bounded[1:]))
        for char in word:
            group = letter_group(char.lower(), lang, vowels, hindi_consonants)
            if group is not None:
                pools.setdefault(group, set()).add(char.lower())
    pools = {group: sorted(chars) for group, chars in pools.items()}

    rng = random.Random(f"PsyGames word recognition v1 {lang}")
    seeds = sorted(words)
    rng.shuffle(seeds)
    pairs = []
    invented = set()
    for word in seeds:
        candidates = []
        bounded = ["^", *(char.lower() for char in word), "$"]
        for index, char in enumerate(word):
            # Leave the letter with its combining mark intact.
            if index + 1 < len(word) and unicodedata.category(word[index + 1]).startswith("M"):
                continue
            group = letter_group(char.lower(), lang, vowels, hindi_consonants)
            for replacement in pools.get(group, ()):
                if replacement == char.lower():
                    continue
                left = bigrams[bounded[index], replacement]
                right = bigrams[replacement, bounded[index + 2]]
                if char.isupper():
                    replacement = replacement.upper()
                if len(replacement) == 1:
                    candidate = word[:index] + replacement + word[index + 1:]
                    candidates.append(((left + 1) * (right + 1), candidate))
        rng.shuffle(candidates)
        candidates.sort(key=lambda item: item[0], reverse=True)
        for _, candidate in candidates:
            candidate_key = key(candidate, lang)
            if candidate_key not in known and candidate_key not in invented:
                invented.add(candidate_key)
                pairs.append((word, candidate))
                break
        if len(pairs) == ITEMS_PER_LABEL:
            break

    if len(pairs) != ITEMS_PER_LABEL:
        raise ValueError(f"{lang}: generated only {len(pairs)} distinct pairs")
    lines = ["stimulus,correct_answer"]
    lines.extend(f"{word},{label}" for real, fake in pairs for word, label in (
        (real, "correct"), (fake, "incorrect"),
    ))
    (levels.ASSETS / f"word-recognition-{lang}.csv").write_text(
        "\n".join(lines) + "\n", encoding="utf-8",
    )
    return lang, len(pairs)


def main():
    rows = levels.catalog()
    letters = json.loads((levels.ASSETS / "pseudoword-letters.json").read_text())
    frequency_index = json.loads((levels.ASSETS / "learning-frequency-bands.json").read_text())
    with ThreadPoolExecutor(max_workers=4) as pool:
        for lang, count in pool.map(
            lambda lang: build(lang, rows, letters, frequency_index), levels.LANGS
        ):
            print(f"{lang}: {count} real + {count} invented")


if __name__ == "__main__":
    main()
