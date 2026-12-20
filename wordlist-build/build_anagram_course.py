#!/usr/bin/env python3
import hashlib
import json
import re
from collections import Counter
from pathlib import Path

from adult_words import взрослое

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / 'flutter' / 'assets'
OUT = ASSETS / 'anagram_course'
VERSION = '2026.12.20.1'
LANGUAGES = ['ar', 'de', 'en', 'es', 'fr', 'it', 'ja', 'ko', 'pt', 'ru']
TRANSLATION_FILES = [
    'translation-vocab.json',
    'word-bank-cldr.json',
    'word-bank-modern.json',
    'word-bank-open-v2.json',
    'word-bank-everyday.json',
    'word-bank-school.json',
]
SOURCE_DIRS = [ROOT / 'wordlist-build', Path('/Users/denisonosov/dev/psygames/wordlist-build')]
BLOCKED_EXTRA = {
    'en': {'idiot', 'idiots', 'moron', 'morons', 'stupid', 'nazi', 'nazis'},
    'ru': {'дура', 'дурак', 'идиот', 'идиотка', 'тупица', 'нацист'},
}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def source_file(name):
    for directory in SOURCE_DIRS:
        candidate = directory / name
        if candidate.exists():
            return candidate
    return None


def source(id, path, license, transformation):
    return {
        'id': id,
        'revision': digest(path),
        'license': license,
        'transformation': transformation,
    }


def word_ok(word, language):
    if not word or word != word.strip() or not word.isalpha():
        return False
    shortest = 2 if language in {'ja', 'ko'} else 3
    return shortest <= len(word) <= 12 and len(set(word)) >= 2


def fits(word, base):
    return not (Counter(word) - Counter(base))


def ring_bank(words):
    required = {}
    for word in words:
        for letter, count in Counter(word).items():
            required[letter] = max(required.get(letter, 0), count)
    return ''.join(letter * required[letter] for letter in sorted(required))


def ring_key(words):
    top, right, bottom, left = words
    forms = []
    current = (top, right, bottom, left)
    for _ in range(4):
        forms.append('|'.join(current))
        current = (current[3][::-1], current[0], current[1][::-1], current[2])
    current = (top[::-1], left, bottom[::-1], right)
    for _ in range(4):
        forms.append('|'.join(current))
        current = (current[3][::-1], current[0], current[1][::-1], current[2])
    return min(forms)


def translated_rings(words, limit=1000):
    by_first = {}
    for word in words:
        by_first.setdefault(word[0], []).append(word)
    found = []
    keys = set()
    for top in words:
        for left in by_first.get(top[0], []):
            if left == top:
                continue
            for right in by_first.get(top[-1], []):
                if right in (top, left):
                    continue
                for bottom in by_first.get(left[-1], []):
                    current = (top, right, bottom, left)
                    if len(set(current)) != 4 or bottom[-1] != right[-1]:
                        continue
                    if len(ring_bank(current)) > 12:
                        continue
                    key = ring_key(current)
                    if key in keys:
                        continue
                    keys.add(key)
                    found.append(current)
                    if len(found) >= limit:
                        return found
    return found


def main():
    rows = []
    translation_sources = []
    for name in TRANSLATION_FILES:
        path = ASSETS / 'vocab' / name
        rows.extend(json.loads(path.read_text()))
        translation_sources.append(source(
            name,
            path,
            'PsyGames project asset; existing notices retained',
            'Bundled translation rows indexed by language; empty values omitted',
        ))
    by_language = {}
    for row in rows:
        for language, value in row.items():
            if language == 'cat' or not isinstance(value, str) or not value.strip():
                continue
            by_language.setdefault(language, {})[value] = row

    frequency = json.loads((ASSETS / 'vocab' / 'learning-frequency-bands.json').read_text())
    ranked_rows = {}
    for language, content in frequency['languages'].items():
        rank = {}
        for band in content['bands']:
            for id in band:
                headword = id[2:] if id.startswith('v:') else id
                row = next((row for row in rows if row.get('en') == headword), None)
                value = row.get(language) if row else None
                if value and value not in rank:
                    rank[value] = len(rank)
        ranked_rows[language] = rank

    manifest = {
        'format': 1,
        'contentVersion': VERSION,
        'languages': LANGUAGES,
        'report': {},
    }
    OUT.mkdir(parents=True, exist_ok=True)
    for language in LANGUAGES:
        words_path = ASSETS / 'words' / f'{language}.json'
        authored = json.loads(words_path.read_text())
        rank = dict(ranked_rows.get(language, {}))
        for name in ['ru_full.txt' if language == 'ru' else 'en_50k.txt']:
            path = source_file(name) if language in {'ru', 'en'} else None
            if path:
                with path.open(encoding='utf-8') as lines:
                    for index, line in enumerate(lines):
                        value = line.split()[0]
                        if value not in rank:
                            rank[value] = index

        sources = [source(
            'existing-word-packs',
            words_path,
            'Existing PsyGames filtered pack; upstream licences in WORDLIST_RESEARCH.md',
            'Targets filtered by word shape, age list and constructibility; original pack order preserved',
        )]
        acceptance = set()
        if language == 'ru' and source_file('ru_RU.dic'):
            path = source_file('ru_RU.dic')
            with path.open(encoding='koi8-r') as lines:
                next(lines)
                for line in lines:
                    value = line.split('/')[0].strip().lower()
                    if re.fullmatch(r'[а-яё]{3,12}', value):
                        acceptance.add(value)
            sources.append(source(
                'Goudron/ru-spelling-dictionary',
                path,
                'MPL-2.0',
                'KOI8-R decoded; lowercase Cyrillic word forms accepted independently of target selection',
            ))
        if language == 'en' and source_file('words_alpha.txt'):
            path = source_file('words_alpha.txt')
            with path.open(encoding='utf-8') as lines:
                acceptance.update(
                    line.strip().lower() for line in lines
                    if re.fullmatch(r'[a-z]{3,12}', line.strip().lower())
                )
            sources.append(source(
                'dwyl/english-words Moby',
                path,
                'Unlicense / Project Gutenberg #3201 public domain',
                'Lowercase ASCII word forms accepted independently of target selection',
            ))
        for pack in authored:
            acceptance.add(pack['base'])
            acceptance.update(pack['words'])
        acceptance.update(by_language.get(language, {}))

        targets = set()
        for pack in authored:
            if word_ok(pack['base'], language):
                targets.add(pack['base'])
            targets.update(word for word in pack['words'] if word_ok(word, language))
        targets.update(
            word for word in by_language.get(language, {}) if word_ok(word, language)
        )
        targets = sorted(
            targets - set(взрослое(language)) - BLOCKED_EXTRA.get(language, set()),
            key=lambda word: (rank.get(word, 1000000), word),
        )
        target_set = set(targets)
        target_rows = []
        for index, word in enumerate(targets):
            row = by_language.get(language, {}).get(word)
            translations = {
                key: value for key, value in (row or {}).items()
                if key != 'cat' and isinstance(value, str) and value.strip()
            }
            target_rows.append({
                'word': word,
                'rank': rank.get(word, 1000000 + index),
                'translations': translations,
            })

        packs = []
        for index, pack in enumerate(authored):
            words = [
                word for word in pack['words']
                if word in target_set and word != pack['base'] and fits(word, pack['base'])
            ]
            if words:
                packs.append({
                    'id': f'{language}:authored:{index}',
                    'base': pack['base'],
                    'words': words,
                })
        small = []
        translated_targets = [row['word'] for row in target_rows if row['translations']]
        for prefix, pool in [('small', targets), ('translated-small', translated_targets)]:
            generated_packs = []
            candidates = [word for word in pool if len(word) in {4, 5}]
            for base in candidates[:1200]:
                words = [
                    word for word in pool
                    if len(word) < len(base) and word != base and fits(word, base)
                ][:8]
                if len(words) >= 3:
                    generated_packs.append({'base': base, 'words': words})
            for index, pack in enumerate(generated_packs[:400]):
                packs.append({
                    'id': f'{language}:{prefix}:{index}',
                    **pack,
                })
            if prefix == 'small':
                small = generated_packs

        rings = []
        rings_path = ASSETS / 'rings' / f'{language}.json'
        if rings_path.exists():
            sources.append(source(
                'existing-ring-packs',
                rings_path,
                'Existing PsyGames filtered rings; upstream licences in WORDLIST_RESEARCH.md',
                'Stable ring IDs and measured false-candidate count; runtime filters incomplete translations',
            ))
            for index, ring in enumerate(json.loads(rings_path.read_text())):
                own = {ring['t'], ring['r'], ring['b'], ring['l']}
                traps = ring.get('x')
                if not isinstance(traps, int):
                    traps = sum(
                        1 for word in target_set
                        if word not in own and fits(word, ''.join(own))
                    )
                rings.append({
                    'id': f'{language}:ring:{index}',
                    'top': ring['t'],
                    'right': ring['r'],
                    'bottom': ring['b'],
                    'left': ring['l'],
                    'trapCount': traps,
                })
        translated_ring_words = [word for word in translated_targets if len(word) == 5]
        all_ring_words = [row['word'] for row in target_rows if len(row['word']) == 5][:1200]
        ring_words = translated_ring_words + all_ring_words
        generated = translated_rings(translated_ring_words) + translated_rings(all_ring_words)
        known_ring_keys = {
            ring_key((ring['top'], ring['right'], ring['bottom'], ring['left']))
            for ring in rings
        }
        generated_rows = []
        for current in generated:
            if ring_key(current) in known_ring_keys:
                continue
            bank = ring_bank(current)
            own = set(current)
            traps = sum(
                1 for word in target_set
                if word not in own and fits(word, bank)
            )
            generated_rows.append((traps, current))
        generated_rows.sort(key=lambda row: (row[0], ring_key(row[1])))
        if generated_rows:
            sources.append({
                'id': 'target-ring-generation',
                'revision': hashlib.sha256('\n'.join(ring_words).encode()).hexdigest(),
                'license': 'Existing filtered target data; combinatorial transformation',
                'transformation': 'Four distinct five-letter words from all filtered targets; runtime retains only complete language pairs; shared corners, maximum per-letter bank, symmetry deduplication and false-candidate count',
            })
        for index, (traps, current) in enumerate(generated_rows):
            rings.append({
                'id': f'{language}:target-ring:{index}',
                'top': current[0],
                'right': current[1],
                'bottom': current[2],
                'left': current[3],
                'trapCount': traps,
            })

        data = {
            'language': language,
            'contentVersion': VERSION,
            'sources': sources + translation_sources,
            'acceptance': sorted(acceptance),
            'targets': target_rows,
            'packs': packs,
            'rings': rings,
        }
        (OUT / f'{language}.json').write_text(
            json.dumps(data, ensure_ascii=False, separators=(',', ':')) + '\n'
        )
        translated = sum(bool(row['translations']) for row in target_rows)
        manifest['report'][language] = {
            'acceptance': len(acceptance),
            'targets': len(target_rows),
            'translatedTargets': translated,
            'packs': len(packs),
            'smallPacks': len(small[:400]),
            'rings': len(rings),
        }
        print(language, json.dumps(manifest['report'][language]))

    (OUT / 'manifest.json').write_text(
        json.dumps(manifest, ensure_ascii=False, separators=(',', ':')) + '\n'
    )


if __name__ == '__main__':
    main()
