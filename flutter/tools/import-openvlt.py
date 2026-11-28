#!/usr/bin/env python3
"""Import the item material referenced by the OpenVLT 1.8 specification.

The publisher's snapshot describes contextual recall. This is an adapted,
unscaled form: preserve source IDs and content, mask only literal target
occurrences, and record the precise snapshot. Never claim its score is the
EnglishCentral adaptive score. See assets/vocab/openvlt-notice.txt.
"""
from collections import Counter
import csv
import hashlib
import io
import json
from pathlib import Path
import re
from urllib.request import urlopen

SHEET = "1wxez5KNW7ZC1i4RUjbj1F8gqZOY9eopW07FesHAfx4M"
URL = f"https://docs.google.com/spreadsheets/d/{SHEET}/export?format=csv&gid=2015164192"
SHA256 = "72bdfc585f6b759882440f4bda7ca6a1e146c66ca2b817012de29a35f999ebf7"
OUT = Path(__file__).resolve().parents[1] / "assets/vocab/openvlt-context-items.json"


def main():
    with urlopen(URL, timeout=30) as response:
        raw = response.read()
    assert hashlib.sha256(raw).hexdigest() == SHA256, "Source changed: re-audit it"
    rows = list(csv.DictReader(io.StringIO(raw.decode("utf-8-sig"))))
    retained = []
    seen = set()
    skipped = Counter()
    for row in rows:
        label, context, hint = (row[key].strip() for key in
                                ("label", "canonicalLine", "shortDefinition"))
        level = row["CEFR - EC"].strip()
        if row["isExcluded"] != "0" or row["isWordBaseForm"] != "1":
            skipped["publisher flag"] += 1
            continue
        start = re.compile(rf"(?<![\w'-]){re.escape(label)}(?![\w'-])", re.I)
        if not label or len(start.findall(context)) != 1 or start.search(hint):
            skipped["cannot mask cleanly"] += 1
            continue
        if label.casefold() in seen:
            skipped["duplicate label"] += 1
            continue
        seen.add(label.casefold())
        retained.append(dict(id=row["id"], answer=label, level=level,
                             sentence=start.sub("___", context), hint=hint))
    assert len({row["id"] for row in retained}) == len(retained)
    levels = Counter(row["level"] for row in retained)
    assert all(levels[x] >= 6 for x in ("A0", "A1", "A2", "B1", "B2"))
    data = dict(source=URL, sha256=SHA256, sourceRows=len(rows),
                omitted=dict(skipped), items=retained)
    OUT.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(len(rows), len(retained), levels, skipped)


if __name__ == "__main__":
    main()
