#!/usr/bin/env python3
"""Regenerate PsyGames frequency bands. Requires msgpack 1.1.2.

Run from any directory: python3 flutter/tools/build-vocabulary-levels.py
Frequency data and the derived index are CC BY-SA 4.0; see bundled notice.
The index contains catalog IDs and bands only, not source word lists.
"""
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


def norm(text):
    return unicodedata.normalize("NFKC", text).strip().casefold()


def identity(text):
    return norm(text).removeprefix("to ")


def catalog():
    by_identity = {}
    for filename in PACKS:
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


def score(text, lang, ranks):
    key = norm(text)
    if lang == "en":
        key = identity(key)
    if lang == "ru":
        key = key.replace("ё", "е")
    direct = ranks.get(key)
    if direct is not None:
        return direct
    tokens = key.split()
    if len(tokens) > 1 and all(token in ranks for token in tokens):
        return max(ranks[token] for token in tokens) + 30
    return None


def classify(lang, rows):
    ranks, source = frequencies(lang)
    scored = [(score(row[lang], lang, ranks), f"v:{row['en']}") for row in rows]
    known = sorted((rank, wid) for rank, wid in scored if rank is not None)
    unknown = sorted(wid for rank, wid in scored if rank is None)
    # Relative bands of this catalog, not an estimate of general proficiency.
    # Missing frequency evidence always stays beyond the three ranked bands.
    cut1 = len(known) * 25 // 100
    cut2 = len(known) * 65 // 100
    bands = [[wid for _, wid in group] for group in
             (known[:cut1], known[cut1:cut2], known[cut2:])]
    if min(map(len, bands)) < 20:
        raise ValueError(f"Too little ranked coverage for {lang}")
    print(lang, list(map(len, bands)), f"{len(unknown)} unranked")
    return lang, {"bands": bands, "unranked": unknown, "frequencySource": source}


def main():
    rows = catalog()
    with ThreadPoolExecutor(max_workers=4) as pool:
        result = dict(pool.map(lambda lang: classify(lang, rows), LANGS))
    payload = {"version": 1, "revision": REV, "languages": result}
    (ASSETS / "learning-frequency-bands.json").write_text(
        json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n",
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
