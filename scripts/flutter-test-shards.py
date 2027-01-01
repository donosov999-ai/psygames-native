#!/usr/bin/env python3
"""Делит пробы flutter/test на части по файлам и сторожит, что части складываются в полный набор.

Зачем: 01.01.2027 шаг «Пробы — все зелёные» шёл 48-66 минут на одной машине (1141 файл).
Части едут на разных машинах, ни один файл не пропускается и не играется дважды.

  flutter-test-shards.py --total 5 --part 2    файлы второй части, по одному в строке
  flutter-test-shards.py --total 5 --check     сторож: код 1, если части != полному набору
"""
import argparse
import pathlib
import sys
from collections import Counter

ROOT = pathlib.Path(__file__).resolve().parent.parent / "flutter"


def every(root):
    """Ровно то, что `flutter test` без аргументов берёт сам: **/*_test.dart."""
    return sorted(p.relative_to(root).as_posix() for p in (root / "test").rglob("*_test.dart"))


def part(files, number, total):
    # Через одного, а не кусками: тяжёлые семьи (spatial_*, sudoku_*) стоят в списке подряд.
    return files[number - 1 :: total]


def problems(files, parts):
    """Что не так с разбиением; пустой список — части равны полному набору."""
    found = [f"часть {i} пустая" for i, p in enumerate(parts, 1) if not p]
    seen = Counter(f for p in parts for f in p)
    found += [f"в двух частях: {f}" for f, n in sorted(seen.items()) if n > 1]
    found += [f"ни в одной части: {f}" for f in files if f not in seen]
    found += [f"нет такого файла: {f}" for f in sorted(set(seen) - set(files))]
    return found


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--total", type=int, required=True)
    a.add_argument("--part", type=int)
    a.add_argument("--check", action="store_true")
    o = a.parse_args()
    files = every(ROOT)
    parts = [part(files, n, o.total) for n in range(1, o.total + 1)]
    bad = problems(files, parts) if files else ["не найдено ни одной пробы"]
    for line in bad:
        print(f"::error title=Части проб::{line}", file=sys.stderr)
    if bad:
        return 1
    if o.check:
        print(f"{len(files)} файлов, части: {', '.join(str(len(p)) for p in parts)}")
        return 0
    if not o.part or not 1 <= o.part <= o.total:
        print(f"::error::часть {o.part} вне 1..{o.total}", file=sys.stderr)
        return 1
    print("\n".join(parts[o.part - 1]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
