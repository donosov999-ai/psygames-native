#!/usr/bin/env python3
"""Regenerate PsyGames frequency bands. Requires msgpack 1.1.2.

Run from any directory: python3 flutter/tools/build-vocabulary-levels.py
Frequency data and the derived index are CC BY-SA 4.0; see bundled notice.
The index contains catalog IDs and bands only, not source word lists.
"""
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import gzip
import hashlib
import json
from pathlib import Path
import unicodedata
from urllib.error import HTTPError
from urllib.request import urlopen

import msgpack

ASSETS = Path(__file__).resolve().parents[1] / "assets/vocab"
REV = "912caf64b657478d1dff1138efdc078947d54bb1"
SOURCE = f"https://raw.githubusercontent.com/rspeer/wordfreq/{REV}"
LANGS = "en ru es pt de zh hi fr it ja ko ar".split()
PACKS = (
    "translation-vocab.json", "word-bank-cldr.json",
    "word-bank-modern.json", "word-bank-open-v2.json", "word-bank-everyday.json",
)
MILESTONES = (500, 1000, 1350, 1500)


def norm(text):
    return unicodedata.normalize("NFKC", text).strip().casefold()


def identity(text):
    return norm(text).removeprefix("to ")


def catalog(include_school=True):
    by_identity = {}
    filenames = (*PACKS, "word-bank-school.json") if include_school else PACKS
    for filename in filenames:
        for row in json.loads((ASSETS / filename).read_text()):
            if all(row.get(lang, "").strip() for lang in LANGS):
                by_identity.setdefault(identity(row["en"]), row)
    return list(by_identity.values())


def download(path):
    with urlopen(f"{SOURCE}/{path}", timeout=30) as response:
        return response.read()


def frequencies(lang):
    for size in ("large", "small"):
        path = f"wordfreq/data/{size}_{lang}.msgpack.gz"
        try:
            data = download(path)
        except HTTPError as exc:
            if exc.code != 404:
                raise
            continue
        header, *buckets = msgpack.unpackb(gzip.decompress(data), raw=False)
        if header != {"format": "cB", "version": 1}:
            raise ValueError(f"Invalid frequency file: {path}")
        ranks = {}
        for score, bucket in enumerate(buckets):
            for word in bucket:
                key = norm(word)
                ranks.setdefault(key, score)
                if lang == "ru":
                    ranks.setdefault(key.replace("ё", "е"), score)
        return ranks, {"path": path, "sha256": hashlib.sha256(data).hexdigest()}
    raise ValueError(f"No wordfreq corpus for {lang}")


def arabic_frequency_key(word):
    return "".join(c for c in word if not unicodedata.category(c).startswith("M"))


def score(text, lang, ranks):
    key = norm(text)
    if lang == "en":
        key = identity(key)
    if lang == "ru":
        key = key.replace("ё", "е")
    if lang == "ar":
        key = arabic_frequency_key(key)
    direct = ranks.get(key)
    if direct is not None:
        return direct
    tokens = key.split()
    if len(tokens) > 1 and all(token in ranks for token in tokens):
        return max(ranks[token] for token in tokens) + 30
    return None


def ensure_level_coverage(bands, order, eligible, minimum, protected=frozenset()):
    """Swap nearby ranked entries so each starting level can serve the activity."""
    rank = {wid: index for index, wid in enumerate(order)}
    for index, target in enumerate(bands):
        while sum(wid in eligible for wid in target) < minimum:
            donors = [
                (abs(gap - index), rank[wid], gap, wid)
                for gap, source in enumerate(bands)
                if gap != index and sum(wid in eligible for wid in source) > minimum
                for wid in source
                if wid in eligible and wid not in protected
            ]
            swap_out = [wid for wid in target if wid not in eligible | protected]
            if not donors or not swap_out:
                raise ValueError(f"Cannot assign {minimum} activities to level {index + 1}")
            _, origin, donor, incoming = min(donors, key=lambda item: (item[0], item[1]))
            outgoing = min(swap_out, key=lambda wid: abs(rank[wid] - origin))
            target[target.index(outgoing)] = incoming
            bands[donor][bands[donor].index(incoming)] = outgoing
    for band in bands:
        band.sort(key=rank.__getitem__)


def activity_coverage():
    phrases = {}
    for filename in ("cloze-phrases.json", "learning-cloze-phrases.json"):
        for lang, items in json.loads((ASSETS / filename).read_text()).items():
            phrases[lang] = {f"v:{item['answerEn']}" for item in items}
    data = json.loads((ASSETS / "learning-tone-hanzi.json").read_text())
    tone_hanzi = {*data["eligibleHanzi"], *data["courseSyllables"]}
    return phrases, tone_hanzi


def classify(lang, rows, phrases, tone_hanzi):
    ranks, source = frequencies(lang)
    scored = [(score(row[lang], lang, ranks), f"v:{row['en']}") for row in rows]
    known = sorted((rank, wid) for rank, wid in scored if rank is not None)
    unknown = sorted(wid for rank, wid in scored if rank is None)
    # The levels use independent frequency order for each study language.
    # Keep entries without frequency evidence at the end of that order.
    ordered = [wid for _, wid in known] + unknown
    if len(ordered) < MILESTONES[-1]:
        raise ValueError(f"Too few entries for {lang}: {len(ordered)}")
    starts = (0, *MILESTONES[:-1])
    bands = [ordered[start:end] for start, end in zip(starts, MILESTONES)]
    phrase_ids = phrases.get(lang, set()) & set(ordered[:MILESTONES[-1]])
    if phrase_ids:
        ensure_level_coverage(bands, ordered, phrase_ids, 5)
    if lang == "zh":
        occurrences = Counter(row[lang] for row in rows)
        tone_ids = {
            f"v:{row['en']}" for row in rows
            if row[lang] in tone_hanzi and occurrences[row[lang]] == 1
        } & set(ordered[:MILESTONES[-1]])
        ensure_level_coverage(bands, ordered, tone_ids, 3, protected=phrase_ids)
    unknown = ordered[MILESTONES[-1]:]
    print(lang, list(map(len, bands)), f"{len(known)} with corpus rank")
    return lang, {"bands": bands, "unranked": unknown, "frequencySource": source}


def main():
    rows = catalog()
    phrases, tone_hanzi = activity_coverage()
    with ThreadPoolExecutor(max_workers=4) as pool:
        result = dict(pool.map(lambda lang: classify(lang, rows, phrases, tone_hanzi), LANGS))
    payload = {"version": 1, "revision": REV, "languages": result}
    (ASSETS / "learning-frequency-bands.json").write_text(
        json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n",
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
