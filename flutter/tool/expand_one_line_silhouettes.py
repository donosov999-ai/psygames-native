"""Build the 88 original graphite-stencil boards after the existing 38 levels."""

from collections import defaultdict
from itertools import combinations
from math import hypot
import json
from pathlib import Path


# Points follow the silhouette in order, in hundredths of the playing area.
# Each chapter has eleven distinct outlines.
OUTLINES = """
animals
cat-face|18,31 21,17 41,31 59,31 79,17 82,31 88,51 78,66 61,72 39,72 22,66 12,51
spaniel|23,34 33,23 67,23 77,34 89,43 87,65 74,69 67,78 33,78 26,69 13,65 11,43
bat|10,31 30,38 42,42 44,31 50,37 56,31 58,42 70,38 90,31 85,58 73,50 63,60 55,56 50,69 45,56 37,60 27,50 15,58
moth|15,22 38,29 50,44 62,29 85,22 88,42 73,51 87,61 78,75 61,71 50,60 39,71 22,75 13,61 27,51 12,42
snail|10,66 22,60 25,42 37,31 54,30 67,38 70,56 76,49 80,32 88,37 94,53 87,68 66,74 36,74 15,72
hedgehog|11,61 19,43 15,34 30,39 35,28 44,35 55,25 61,36 72,32 76,47 91,56 84,67 69,73 34,74 17,69
penguin|37,23 51,17 65,24 70,40 85,55 77,62 69,58 70,75 63,83 37,83 30,75 31,58 23,62 15,55 30,40
elephant|11,47 20,34 42,28 61,29 72,36 86,37 91,47 90,69 82,77 72,74 73,56 63,53 60,77 47,77 44,61 32,61 29,77 16,77 18,57
squirrel|11,67 19,53 36,54 28,39 34,21 50,18 62,29 57,42 65,52 71,37 80,31 89,41 91,59 83,70 66,77 41,77 18,75
horse|20,72 33,54 39,32 49,19 53,34 62,22 66,38 78,45 90,56 85,66 73,67 62,60 55,77 37,82 24,79
deer|34,48 25,37 15,34 12,22 20,19 24,29 32,30 30,17 38,16 43,31 48,44 55,44 62,32 66,17 74,18 72,30 81,29 84,19 92,22 89,34 78,37 68,49 72,60 60,74 44,74 32,60

water
marlin|09,53 26,46 40,40 51,26 60,39 74,44 90,32 85,49 93,64 76,57 61,60 49,70 43,59 27,58
jellyfish|14,48 19,35 33,24 50,20 67,24 81,35 86,48 75,54 77,73 70,82 62,77 63,58 53,60 54,79 47,85 40,81 41,59 31,57 30,77 22,81 16,74 20,56
seahorse|28,75 21,65 27,54 40,53 46,63 40,71 33,65 28,70 35,77 49,75 56,63 53,49 43,42 43,31 54,20 65,17 75,25 70,34 84,41 78,49 63,46 64,58 61,73 49,83 34,82
octopus|31,50 27,39 33,26 50,20 67,26 73,39 69,50 81,55 90,66 84,72 72,64 65,63 68,77 61,82 54,73 50,65 46,73 39,82 32,77 35,63 28,64 16,72 10,66 19,55
stingray|09,44 27,42 43,28 58,28 74,42 91,44 79,57 61,65 54,72 58,84 50,87 45,74 39,65 21,57
crab|26,47 16,42 9,29 15,23 23,32 31,28 35,37 32,46 42,42 58,42 68,46 65,37 69,28 77,32 85,23 91,29 84,42 74,47 86,57 79,64 70,60 73,72 63,75 58,66 42,66 37,75 27,72 30,60 21,64 14,57
seal|10,64 24,59 39,62 46,51 45,38 55,27 70,26 80,35 90,42 84,49 70,49 64,58 62,68 48,74 30,73 16,77
dolphin|11,61 24,55 36,54 45,44 51,32 64,37 76,37 89,44 93,51 80,51 68,57 60,70 49,74 50,64 38,66 27,68 16,76
shrimp|30,72 18,64 12,50 18,36 30,26 51,22 73,25 85,35 88,47 80,53 73,45 63,42 52,44 43,51 44,60 53,66 59,59 68,62 68,72 58,79 45,79
duck|11,51 25,55 37,54 48,48 51,34 60,26 72,26 81,33 92,40 91,46 78,46 75,59 66,72 42,75 23,69
swan|13,50 25,56 42,55 54,61 62,54 59,44 55,34 59,23 68,17 80,18 88,25 92,32 82,34 75,27 67,30 67,38 74,48 77,59 72,71 54,77 33,76 17,69

vehicles
shuttle|50,13 65,28 70,42 69,57 84,72 82,79 62,72 57,82 43,82 38,72 18,79 16,72 31,57 30,42 35,28
submarine|10,57 19,46 37,43 40,32 57,32 60,43 78,43 89,50 91,63 82,69 22,69 13,64 10,74 5,71 7,57
helicopter|10,38 39,38 45,29 61,29 67,38 90,38 90,45 60,45 60,53 74,54 85,63 78,73 46,74 32,67 13,65 09,58 29,58 43,53 49,45 10,45
bus|13,36 20,30 75,30 86,40 89,57 87,67 76,67 72,75 63,75 59,67 38,67 34,75 25,75 21,67 12,67
truck|10,37 59,37 59,47 75,47 89,56 90,68 78,68 74,76 65,76 61,68 37,68 33,76 24,76 20,68 10,68
roadster|10,61 26,55 37,41 62,39 74,49 87,52 93,64 82,69 76,77 66,77 61,69 39,69 34,77 24,77 19,69 10,68
tractor|12,43 33,43 40,29 65,29 68,48 86,48 91,61 85,69 75,77 64,75 60,68 42,69 37,79 21,80 12,71 09,57
tram|16,37 38,37 47,29 43,22 55,22 62,29 60,37 79,37 86,44 86,67 78,73 22,73 14,67 14,44
excavator|11,68 17,58 35,58 40,43 56,43 62,48 69,34 82,30 92,43 89,55 80,57 78,49 84,44 79,38 72,42 65,59 74,59 81,68 75,77 17,77
motorboat|09,61 27,58 36,45 66,45 74,55 91,55 83,66 67,74 31,74 16,68
blimp|09,44 21,32 46,28 72,31 89,40 93,51 81,62 61,66 59,74 40,74 38,66 22,63 09,54

objects
umbrella|10,49 20,36 34,27 48,24 49,15 55,15 55,24 69,27 82,36 90,49 72,47 62,51 56,47 56,75 49,83 35,83 28,76 35,73 41,77 48,73 48,47 38,51 28,47
key|10,39 22,29 38,29 49,36 52,44 91,44 91,55 83,55 83,62 74,62 74,55 65,55 65,61 56,61 56,55 51,55 43,65 27,69 13,62 08,51
padlock|23,44 23,34 30,24 43,18 57,18 70,24 77,34 77,44 85,44 85,72 76,78 24,78 15,72 15,44
scissors|12,31 22,24 34,29 41,40 50,44 83,24 90,28 68,50 90,72 83,76 50,56 41,60 34,71 22,76 12,69 11,60 21,53 34,54 40,50 34,46 21,47 11,40
watering-can|12,38 24,34 46,52 48,40 57,40 57,34 72,34 72,43 79,45 88,40 94,48 92,61 84,68 77,68 72,76 43,76 35,66 33,59 20,47 09,45
lamp|27,31 39,23 61,23 73,31 85,53 55,53 55,73 66,73 72,82 28,82 34,73 45,73 45,53 15,53
violin|44,18 58,18 59,39 69,43 76,50 71,57 79,65 77,75 64,84 38,84 24,75 23,65 31,57 25,50 33,43 43,39
camera|12,37 30,37 38,27 62,27 71,37 85,37 90,42 90,68 85,74 15,74 10,68 10,42
headphones|15,55 15,41 24,27 37,20 63,20 76,27 85,41 85,55 91,58 91,73 80,78 69,74 69,59 76,55 76,43 69,33 60,29 40,29 31,33 24,43 24,55 31,59 31,74 20,78 09,73 09,58
bell|36,25 45,20 46,13 54,13 55,20 65,25 72,37 74,54 84,64 84,70 59,70 57,79 43,79 41,70 16,70 16,64 26,54 28,37
telescope|09,46 64,22 72,26 85,20 91,30 79,36 81,42 52,54 56,63 75,78 70,84 50,71 29,84 23,78 43,62 40,58 17,65

nature
oak-leaf|50,12 62,23 62,31 75,31 83,40 77,49 87,54 87,64 74,69 63,67 56,77 55,88 45,88 44,77 37,67 26,69 13,64 13,54 23,49 17,40 25,31 38,31 38,23
maple|50,13 59,31 69,25 68,42 86,37 84,47 93,50 80,61 69,66 71,73 55,71 55,86 45,86 45,71 29,73 31,66 20,61 07,50 16,47 14,37 32,42 31,25 41,31
cactus|40,24 50,18 60,24 62,32 62,49 70,49 72,32 79,28 86,32 87,52 81,61 63,65 63,79 37,79 37,65 20,62 13,53 13,39 20,35 27,39 29,52 37,52 37,33
tulip|29,23 43,32 50,20 57,32 71,23 71,42 63,54 55,57 55,66 73,59 84,63 69,76 55,78 55,85 45,85 45,78 31,76 16,63 27,59 45,66 45,57 37,54 29,42
sunflower|41,24 50,17 59,24 70,22 76,30 86,34 83,43 89,51 80,59 72,60 68,70 56,68 50,78 44,68 32,70 28,60 20,59 11,51 17,43 14,34 24,30 30,22
fern|45,84 48,68 33,68 18,60 15,49 31,53 45,59 46,48 31,42 24,31 30,26 42,33 48,40 50,20 57,15 64,23 58,43 70,31 81,29 84,38 73,48 59,53 58,63 71,55 86,51 86,61 73,69 57,72 54,85
pinecone|50,19 62,24 66,33 73,35 69,44 78,49 73,57 78,65 67,74 60,80 40,80 33,74 22,65 27,57 22,49 31,44 27,35 34,33 38,24
snowman|38,24 38,15 61,15 61,24 71,24 71,32 64,32 69,41 65,52 75,60 78,73 68,83 32,83 22,73 25,60 35,52 31,41 36,32 29,32 29,24
mountains|08,76 32,46 42,53 57,26 86,67 92,76
lightning|52,16 75,16 58,42 76,42 35,84 45,55 26,55
rainbow|10,72 12,54 21,38 34,28 50,24 66,28 79,38 88,54 90,72 75,72 73,56 63,44 50,40 37,44 27,56 25,72

architecture
pagoda|48,17 52,17 61,29 77,38 69,43 61,43 69,52 84,61 76,66 62,66 62,77 38,77 38,66 24,66 16,61 31,52 39,43 31,43 23,38 39,29
windmill|45,40 31,21 39,16 55,34 72,20 79,25 63,43 83,56 77,63 58,52 64,77 36,77 42,55 25,69 18,64 38,46
castle|13,26 24,26 24,34 34,34 34,26 44,26 44,44 56,44 56,26 66,26 66,34 76,34 76,26 87,26 87,76 59,76 59,62 50,56 41,62 41,76 13,76
bridge|09,44 20,44 35,36 50,33 65,36 80,44 91,44 91,65 75,65 72,56 65,50 58,56 55,65 45,65 42,56 35,50 28,56 25,65 09,65
igloo|12,69 15,47 28,34 48,27 66,28 81,39 88,56 88,69 67,69 67,59 61,52 53,52 47,59 47,69
barn|15,40 30,26 50,20 70,26 85,40 85,78 15,78
cathedral|41,30 41,21 47,21 47,14 53,14 53,21 59,21 59,30 68,43 68,50 84,58 84,78 16,78 16,58 32,50 32,43
observatory|15,57 25,57 28,43 40,33 37,26 47,21 54,28 69,34 78,45 80,57 86,57 86,75 15,75
skyscrapers|12,80 12,50 25,50 25,42 37,42 37,23 61,23 61,34 69,34 69,56 78,56 78,46 89,46 89,80
archway|15,76 15,45 22,33 35,24 50,21 65,24 78,33 85,45 85,76 69,76 69,47 62,39 50,35 38,39 31,47 31,76
pyramid|08,72 46,22 91,62 78,77 28,76

food
apple|18,39 31,30 44,35 46,24 56,17 62,23 53,33 66,30 81,37 87,51 82,66 69,78 57,79 50,74 43,79 30,78 18,66 13,51
pear|46,21 47,13 55,11 57,19 53,24 63,30 65,44 76,55 82,69 74,79 60,84 40,84 26,79 18,69 24,55 35,44 37,30
carrot|20,39 30,31 41,30 33,20 37,14 52,25 54,13 62,13 64,27 75,22 80,28 69,38 68,48 56,63 36,77 19,86 14,83 16,64
strawberry|16,42 26,31 40,31 36,22 49,26 54,17 60,27 71,24 67,33 80,36 87,46 84,57 70,69 50,81 30,69 16,57
pepper|23,44 31,33 43,35 45,23 57,19 64,25 52,31 56,37 71,35 81,42 85,57 78,73 66,79 54,74 42,80 29,75 20,61
pineapple|22,53 25,41 37,35 29,21 34,17 45,29 45,13 54,13 55,29 65,16 72,20 64,35 76,41 79,53 79,69 69,82 50,85 31,82 21,69
banana|14,38 20,30 27,33 33,49 45,58 60,62 75,58 85,47 90,48 89,58 78,72 63,78 43,77 27,67 17,54
popsicle|29,32 36,23 50,20 64,23 71,32 71,61 65,69 55,69 55,83 45,83 45,69 35,69 29,61
icecream|25,45 21,35 30,26 42,24 47,16 58,20 63,25 74,30 80,40 76,49 68,51 57,75 50,83 43,75 32,51
croissant|12,49 25,36 40,29 62,29 78,37 89,50 90,64 81,71 71,66 63,59 51,55 39,58 29,66 18,71 10,63
pizza|19,31 34,22 52,20 70,25 84,36 71,49 62,61 51,82 43,68 33,55 23,46

symbols
gem|10,41 25,25 74,25 90,41 50,80
starburst|50,13 57,32 75,23 71,42 91,47 75,58 83,75 63,72 56,88 48,73 28,82 31,66 12,59 28,48 19,32 39,36
crescent|57,19 40,24 26,35 19,50 22,65 33,76 49,82 65,78 77,68 63,67 50,59 44,47 46,34
heart|50,34 37,24 23,25 13,35 14,48 26,60 50,79 74,60 86,48 87,35 77,25 63,24
ribbon|39,29 50,22 61,29 84,24 84,53 62,51 70,77 61,73 54,81 50,62 46,81 39,73 30,77 38,51 16,53 16,24
music-note|39,33 69,23 78,23 78,63 69,73 56,74 54,67 56,58 62,53 67,53 67,39 49,45 49,70 40,79 26,81 17,75 19,66 29,60 39,61
trophy|31,23 69,23 69,32 88,32 88,47 79,57 64,61 55,67 55,74 67,77 67,84 33,84 33,77 45,74 45,67 36,61 21,57 12,47 12,32 31,32
speech|13,34 26,27 74,27 87,34 91,46 87,59 72,66 49,66 26,80 29,65 16,60 09,48
flame|16,65 16,51 27,36 31,46 45,32 50,16 63,28 71,44 76,35 83,48 85,62 79,74 65,81 42,82 27,77
map-pin|18,37 26,25 40,19 60,19 74,25 82,37 82,51 70,66 50,84 30,66 18,51
open-book|09,33 25,26 39,27 50,34 61,27 75,26 91,33 91,72 75,67 61,68 50,75 39,68 25,67 09,72
"""

COLORS = {
    'animals': 0xB57087, 'water': 0x537DAE, 'vehicles': 0xA1663F,
    'objects': 0x967CA8, 'nature': 0x68906B, 'architecture': 0xAC885C,
    'food': 0xB47147, 'symbols': 0x8182BC,
}


def segment_distance(point, a, b):
    """Distance to a finite segment on a 4:5 portrait playing area."""
    dx, dy = .8 * (b[0] - a[0]), b[1] - a[1]
    px, py = .8 * (point[0] - a[0]), point[1] - a[1]
    t = max(0, min(1, (px * dx + py * dy) / (dx * dx + dy * dy)))
    return hypot(px - t * dx, py - t * dy)


def inside(x, y, points):
    crossings = 0
    for a, b in zip(points, points[1:] + points[:1]):
        if (a[1] > y) != (b[1] > y):
            if x < a[0] + (y - a[1]) * (b[0] - a[0]) / (b[1] - a[1]):
                crossings += 1
    return crossings % 2 == 1


def route_for(points, edges):
    """Find an Euler trail that can also be traced through the touch targets."""
    by_vertex = defaultdict(list)
    for edge, (a, b) in enumerate(edges):
        by_vertex[a].append((b, edge))
        by_vertex[b].append((a, edge))
    odd = [v for v in range(len(points)) if len(by_vertex[v]) % 2]
    if len(odd) not in (0, 2):
        return None

    def walk(vertex, remaining, route, ids):
        if not remaining:
            return route, ids
        a = points[vertex]
        for target, edge in by_vertex[vertex]:
            if edge not in remaining:
                continue
            b = points[target]
            nearby = [
                points[other] for other, e in by_vertex[vertex]
                if e in remaining and other != target
            ]
            # Leave enough space to pass adjacent playable nodes with a finger.
            if any(segment_distance(other, a, b) < 6.2 for other in nearby):
                continue
            found = walk(target, remaining - {edge}, route + [target], ids + [edge])
            if found:
                return found
        return None

    for start in odd or range(len(points)):
        found = walk(start, set(range(len(edges))), [start], [])
        if found:
            return found
    return None


def puzzle(points, chapter, slug, number):
    edges = [(i, (i + 1) % len(points)) for i in range(len(points))]
    chords = {}
    for a, b in combinations(range(len(points)), 2):
        if b == a + 1 or (a == 0 and b == len(points) - 1):
            continue
        pa, pb = points[a], points[b]
        samples = [
            (pa[0] + (pb[0] - pa[0]) * t / 16, pa[1] + (pb[1] - pa[1]) * t / 16)
            for t in range(1, 16)
        ]
        if not all(inside(x, y, points) for x, y in samples):
            continue
        clearance = min(segment_distance(p, pa, pb) for i, p in enumerate(points) if i not in (a, b))
        if clearance >= 7.5:
            chords[a, b] = clearance

    # Triangular facets add a choice of direction while keeping all their degrees even.
    triangles = []
    for a, b, c in combinations(range(len(points)), 3):
        triangle = [(a, b), (b, c), (a, c)]
        if all(edge in chords for edge in triangle):
            triangles.append((min(chords[e] for e in triangle), triangle))
    choices = [value for _, value in sorted(triangles, reverse=True)[:6]]
    choices += [[edge] for edge in sorted(chords, key=chords.get, reverse=True)[:8]]
    choices.append([])
    route = None
    for internal in choices:
        route = route_for(points, edges + internal)
        if route:
            edges += internal
            break
    if not route:
        raise ValueError(f'No clear trace for {slug}')
    vertices, passes = route
    return {
        'id': f'one-line:silhouette:{slug}',
        'level': number,
        'seed': 'flutter-pilot',
        'difficulty': len(edges) * 4,
        'vertices': [
            {'id': f'v{i}', 'x': x / 100, 'y': y / 100} for i, (x, y) in enumerate(points)
        ],
        'edges': [{'id': f'e{i}', 'a': f'v{a}', 'b': f'v{b}'} for i, (a, b) in enumerate(edges)],
        'silhouetteColor': COLORS[chapter],
        'isCircuit': vertices[0] == vertices[-1],
        'startHintVertexId': None,
        'generatorVersion': 'one-line-generator-v1',
        'solution': {'vertexIds': [f'v{i}' for i in vertices], 'edgeIds': [f'e{i}' for i in passes]},
    }


def main():
    root = Path(__file__).resolve().parents[2]
    source = root / 'frontend/src/games/one-line/core/illustrated-levels.json'
    chapter = None
    levels = []
    for line in OUTLINES.splitlines():
        if not line:
            continue
        if '|' not in line:
            chapter = line
            continue
        slug, coords = line.split('|')
        points = [tuple(map(int, point.split(','))) for point in coords.split()]
        assert len(points) == len(set(points)), slug
        levels.append(puzzle(points, chapter, slug, 39 + len(levels)))
    assert len(levels) == 88 and len({l['id'] for l in levels}) == 88
    # Validate the authored subset. The shared course exporter owns the
    # bundled Flutter copy and cannot silently rewrite published boards.
    stored = [level for level in json.loads(source.read_text())
              if level['id'].startswith('one-line:silhouette:')]
    if stored != levels:
        raise ValueError('Published silhouette boards differ from the authored outlines')
    print(f'{len(levels)} new silhouettes, {sum(len(l["edges"]) > len(l["vertices"]) for l in levels)} with internal paths')


if __name__ == '__main__':
    main()
