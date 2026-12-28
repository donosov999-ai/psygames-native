"""Build original single- and multi-start boards in the DotsLevel format."""

import argparse
import json
import random
from pathlib import Path

ASSET = Path(__file__).resolve().parents[1] / 'assets/levels/path_fill.json'
COLORS = ('#2169DA', '#C03861', '#0A8067', '#A65409', '#8050B5')
SYMBOLS = ('●', '◆', '▲', '■', '✦')
LEVEL_COUNT = 50


def neighbours(cell, size):
    row, col = cell
    return tuple((r, c) for r, c in (
        (row - 1, col), (row, col + 1), (row + 1, col), (row, col - 1)
    ) if 0 <= r < size and 0 <= c < size)


def random_path(rng, graph, length):
    path = [rng.choice(list(graph))]
    used = set(path)
    while len(path) < length:
        options = [cell for cell in graph[path[-1]] if cell not in used]
        if not options:
            return None
        cell = rng.choice(options)
        used.add(cell)
        path.append(cell)
    return path


def signature(playable, starts):
    """Reject variants that only reflect, rotate, translate or rename colors."""
    images = []
    for transpose in (False, True):
        for row_sign in (-1, 1):
            for col_sign in (-1, 1):
                def orient(cell):
                    row, col = cell[::-1] if transpose else cell
                    return row * row_sign, col * col_sign

                cells = [orient(cell) for cell in playable]
                top = min(row for row, _ in cells)
                left = min(col for _, col in cells)
                images.append((
                    tuple(sorted((row - top, col - left) for row, col in cells)),
                    tuple(sorted((row - top, col - left)
                                 for row, col in map(orient, starts))),
                ))
    return min(images)


def cell_json(cell):
    return dict(zip(('row', 'col'), cell))


def make_level(number, multi, seen):
    rng = random.Random(8103 + number * 109 + (10000 if multi else 0))
    length = (6 if multi else 5) + (number - 1) * 3 // 5
    size = max(3 if number <= 3 else 4, (length + 7) // 6 + 1)
    tracks = min(5, 2 + (number - 1) // 14) if multi else 1
    graph = {(r, c): neighbours((r, c), size)
             for r in range(size) for c in range(size)}
    required_junctions = (number - 1) // 12
    for _ in range(16000):
        path = random_path(rng, graph, length)
        if path is None:
            continue
        playable = set(path)
        if sum(sum(next_cell in playable for next_cell in graph[cell]) >= 3
               for cell in path) < required_junctions:
            continue
        if multi:
            cuts = [0]
            for part in range(1, tracks):
                ideal = length * part // tracks
                cuts.append(ideal + rng.choice((-1, 0, 1)) if length >= tracks * 4 else ideal)
            cuts.append(length)
            paths = [path[a:b] for a, b in zip(cuts, cuts[1:])]
            paths = [part if rng.randrange(2) else part[::-1] for part in paths]
        else:
            paths = [path]
        starts = [part[0] for part in paths]
        if any(len(part) < 2 for part in paths):
            continue
        key = signature(playable, starts)
        if key in seen:
            continue
        seen.add(key)
        ids = [str(i + 1) for i in range(tracks)]
        return {
            'level': number,
            'size': size,
            'pairs': [
                {'id': track, 'color': COLORS[i], 'symbol': SYMBOLS[i],
                 'endpoints': [cell_json(part[0])]}
                for i, (track, part) in enumerate(zip(ids, paths))
            ],
            'walls': [cell_json(cell) for cell in sorted(graph.keys() - playable)],
            'solution': {track: list(map(cell_json, part)) for track, part in zip(ids, paths)},
        }
    raise RuntimeError(f'No suitable board for level {number}, multi={multi}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    action = parser.add_mutually_exclusive_group(required=True)
    action.add_argument('--write', action='store_true')
    action.add_argument('--check', action='store_true')
    args = parser.parse_args()
    data = {}
    for mode, multi in (('block-fill', False), ('multi-fill', True)):
        seen = set()
        levels = [make_level(n, multi, seen) for n in range(1, LEVEL_COUNT + 1)]
        data[mode] = {'training': levels[0], 'levels': levels}
    # One line per board keeps reviewed levels visible in diffs.
    def encode(value):
        return json.dumps(value, ensure_ascii=False, separators=(',', ':'))

    modes = []
    for key, value in data.items():
        boards = ',\n'.join(encode(board) for board in value['levels'])
        modes.append(f'{encode(key)}:{{"training":{encode(value["training"])},"levels":[\n{boards}\n]}}')
    candidate = '{\n' + ',\n'.join(modes) + '\n}\n'
    if args.write:
        ASSET.write_text(candidate, encoding='utf-8')
    elif not ASSET.exists() or ASSET.read_text(encoding='utf-8') != candidate:
        raise SystemExit('Path Fill bank is out of date. Run with --write.')


if __name__ == '__main__':
    main()
