#!/usr/bin/env python3
"""Build the bundled expansion from one attested Wiktionary sense per entry.

Usage: uv run --with msgpack==1.1.2 --with opencc-python-reimplemented==0.1.7 \
    python tools/build-school-vocabulary.py /tmp/psygames-vocabulary-cache
"""
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
import hashlib
from importlib import import_module
import json
from pathlib import Path
import re
import sys
from time import sleep
import unicodedata
from urllib.error import HTTPError, URLError
from urllib.parse import quote
from urllib.request import Request, urlopen

from opencc import OpenCC

levels = import_module("build-vocabulary-levels")
HOST = "https://kaikki.org/dictionary/English/meaning"
TARGET = 1500
POS = {"noun", "verb", "adj", "adv", "pron", "prep", "conj", "intj", "det", "num"}
EXCLUDED = {
    "archaic", "obsolete", "rare", "offensive", "slur", "vulgar", "derogatory",
    "euphemistic", "nonstandard", "dialectal", "historical", "dated",
}
LOCALE_SCRIPTS = {
    "ar": ("ARABIC",), "ru": ("CYRILLIC",), "hi": ("DEVANAGARI",),
    "zh": ("CJK",), "ja": ("CJK", "HIRAGANA", "KATAKANA"),
    "ko": ("HANGUL",),
}
ALTERNATIVE_DIALECTS = {
    "Cantonese", "Dungan", "Hakka", "Hokkien", "Min-Dong", "Wu", "Gan", "Xiang",
    "Min-Nan", "Jin", "classical", "Traditional-Chinese",
}
TARGET_LANGS = levels.LANGS[1:]
EXCLUDED_HEADWORDS = {"bitch", "sex", "will"}
# Editorial corrections for surfaced dictionary variants and register mismatches.
REVIEWED = {
    "after": {"de": "nach", "hi": "बाद में"},
    "anything": {"fr": "quoi que ce soit", "ru": "что угодно", "hi": "कुछ भी"},
    "chance": {"ja": "機会"},
    "do": {"ru": "делать"},
    "guess": {"es": "suponer", "hi": "अनुमान लगाना"},
    "have": {"ru": "иметь", "hi": "पास होना", "ja": "持つ", "ko": "가지다"},
    "he": {"hi": "वह"},
    "home": {"de": "Zuhause"},
    "like": {"ko": "비슷한"},
    "me": {"hi": "मुझे"},
    "never": {"ja": "決して"},
    "percent": {"ko": "퍼센트", "zh": "百分比"},
    "she": {"ja": "彼女", "hi": "वह"},
    "show": {"fr": "spectacle"},
    "sir": {"ja": "様", "ko": "선생님"},
    "so": {"ru": "поэтому"},
    "still": {"hi": "अब भी"},
    "they": {"ko": "그들", "hi": "वे"},
    "what": {"hi": "क्या"},
    "why": {"es": "por qué", "zh": "为什么"},
    "with": {"hi": "के साथ", "ko": "함께"},
}

FORM_OF = {"form-of", "alt-of", "misspelling", "abbreviation"}
BAD_SENSE = re.compile(
    r"\b(obsolete|archaic|slur|profanity|vulgar|genitals?|sexual intercourse|pornograph\w*)\b",
    re.I,
)


def fetch_word(word, cache):
    url = f"{HOST}/{word[0]}/{word[:2]}/{quote(word)}.jsonl"
    path = cache / (word + ".jsonl")
    if path.exists():
        raw = path.read_bytes()
    else:
        request = Request(url, headers={"User-Agent": "PsyGamesLexiconPrep/1.0 (https://psy-games.pro/)"})
        for attempt in range(3):
            try:
                with urlopen(request, timeout=15) as response:
                    raw = response.read()
                break
            except HTTPError as error:
                if error.code == 404:
                    raw = b""
                    break
                if error.code not in (429, 500, 502, 503, 504):
                    raise
                if attempt == 2:
                    raise
                sleep(3 * (attempt + 1))
            except (URLError, TimeoutError):
                if attempt == 2:
                    raise
                sleep(3 * (attempt + 1))
        path.write_bytes(raw)
    return word, hashlib.sha256(raw).hexdigest(), [json.loads(line) for line in raw.splitlines()]


def translation_surface(value, lang, chinese):
    word = value.get("word", "").strip()
    if lang == "zh":
        word = chinese.convert(word.rsplit("/", 1)[-1].strip())
    if lang == "ru":
        word = unicodedata.normalize(
            "NFC", unicodedata.normalize("NFD", word).replace("\u0301", ""),
        )
    word = unicodedata.normalize("NFC", word)
    if word.startswith(("-", "־")) or word.endswith(("-", "־")):
        return None
    if lang in {"de", "fr"} and len(word) == 1 and word not in {"à", "y", "ô"}:
        return None
    if not 1 <= len(word) <= 46:
        return None
    if not all(c in " '-’־" or unicodedata.category(c)[0] in "LM" for c in word):
        return None
    scripts = LOCALE_SCRIPTS.get(lang, ("LATIN",))
    if any(
        c.isalpha() and not unicodedata.name(c, "").startswith(scripts)
        for c in word
    ) or not any(c.isalpha() for c in word):
        return None
    return word


def legacy_form(form, lang):
    form = levels.norm(form)
    if lang == "ja":
        return "".join(chr(ord(c) + 0x60) if "\u3041" <= c <= "\u3096" else c for c in form)
    if lang == "ar":
        return levels.arabic_frequency_key(form)
    return form


def pick_sense(word, source_rows, ranks, chinese, legacy_forms):
    eligible = []
    for entry in source_rows:
        pos = entry.get("pos")
        if entry.get("lang_code") != "en" or pos not in POS or entry.get("word") != word:
            continue
        acceptable = [
            sense for sense in entry.get("senses", [])
            if not (set(sense.get("tags", ())) & (EXCLUDED | FORM_OF))
            and not BAD_SENSE.search(" ".join(sense.get("glosses", ())))
        ]
        if not acceptable:
            continue

        groups = defaultdict(lambda: defaultdict(list))
        for t in entry.get("translations", []):
            code = t.get("code")
            lang = "zh" if code == "cmn" else code
            sense = t.get("sense", "").strip()
            tags = set(t.get("tags", ()))
            if lang not in TARGET_LANGS or not sense or BAD_SENSE.search(sense):
                continue
            if tags & (EXCLUDED | ALTERNATIVE_DIALECTS):
                continue
            form = translation_surface(t, lang, chinese)
            if form and legacy_form(form, lang) not in legacy_forms[lang]:
                freq = levels.score(form, lang, ranks[lang])
                groups[sense][lang].append((
                    0 if freq is not None else 1, freq or 0,
                    len(form.split()), len(form), form,
                ))
        for position, (sense, values) in enumerate(groups.items()):
            corrections = REVIEWED.get(word, {})
            if set(values) | set(corrections) != set(TARGET_LANGS):
                continue
            chosen = {lang: min(forms) for lang, forms in values.items()}
            for lang, corrected in corrections.items():
                if legacy_form(corrected, lang) in legacy_forms[lang]:
                    break
                freq = levels.score(corrected, lang, ranks[lang])
                chosen[lang] = (
                    0 if freq is not None else 1, freq or 0,
                    len(corrected.split()), len(corrected), corrected,
                )
            else:
                quality = (
                    sum(form[0] for form in chosen.values()),
                    position,
                    sum(form[1] for form in chosen.values()),
                )
                row = {"en": word, **{lang: chosen[lang][-1] for lang in TARGET_LANGS}}
                eligible.append((quality, sense, pos, row))
    return min(eligible, key=lambda entry: entry[:3], default=None)


def main():
    cache = Path(sys.argv[1])
    cache.mkdir(parents=True, exist_ok=True)
    chinese = OpenCC("t2s")
    rows = levels.catalog(include_school=False)
    needed = TARGET - len(rows)
    existing = {levels.identity(row["en"]) for row in rows}
    legacy_forms = {
        lang: {legacy_form(row[lang], lang) for row in rows} for lang in TARGET_LANGS
    }
    with ThreadPoolExecutor(max_workers=4) as pool:
        ranks = dict(zip(levels.LANGS, pool.map(
            lambda lang: levels.frequencies(lang)[0], levels.LANGS
        )))
    candidates = [
        word for word in ranks["en"]
        if re.fullmatch(r"[a-z]{2,24}", word) and word not in existing | EXCLUDED_HEADWORDS
    ][:7500]
    accepted = []
    ledger = {}
    with ThreadPoolExecutor(max_workers=8) as pool:
        for start in range(0, len(candidates), 180):
            batch = candidates[start:start + 180]
            for word, source_hash, source_rows in pool.map(
                lambda word: fetch_word(word, cache), batch
            ):
                result = pick_sense(word, source_rows, ranks, chinese, legacy_forms)
                if result is None:
                    continue
                _, sense, pos, row = result
                corrections = REVIEWED.get(word, {})
                accepted.append(row)
                ledger[word] = {
                    "sense": sense,
                    "pos": pos,
                    "sourceSha256": source_hash,
                    **({"reviewedLocales": sorted(corrections)} if corrections else {}),
                }
                if len(accepted) == needed:
                    break
            print(f"{start + len(batch)} candidates; {len(accepted)}/{needed} selected", flush=True)
            if len(accepted) == needed:
                break
    if len(accepted) != needed:
        raise ValueError(f"Vocabulary expansion incomplete: {len(accepted)}/{needed}")
    for name, payload in (
        ("word-bank-school.json", accepted),
        ("word-bank-school-ledger.json", ledger),
    ):
        content = json.dumps(payload, ensure_ascii=False, separators=(",", ":"))
        (levels.ASSETS / name).write_text(content + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
