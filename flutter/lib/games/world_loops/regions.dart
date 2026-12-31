import 'mode.dart';
import 'model.dart';

/// Разрезание поля на области. Ход хранится теми же битами: включённое ребро
/// соединяет две клетки, область — связный кусок.
enum RegionRule with RegionMode implements WorldMode {
  doubleChoco('WW-007', 'double-choco', 'DoubleChoco'),
  compass('WW-065', 'compass', 'Compass'),
  singularCompass('WW-255', 'singular-compass', 'SingularCompass'),
  sashigane('WW-239', 'sashigane', 'Sashigane'),
  geminiRegions('WW-123', 'gemini-regions', 'GeminiRegions'),
  deshon('WW-005', 'deshon', 'Deshon'),
  sashiganeDeshon('WW-240', 'sashigane-deshon', 'SashiganeDeshon'),
  doubleChocoDeshon('WW-089', 'double-choco-deshon', 'DoubleChocoDeshon'),
  pentominousDeshon('WW-210', 'pentominous-deshon', 'PentominousDeshon'),
  recto('WW-021', 'recto', 'Recto'),
  araf('WW-040', 'araf', 'Araf');

  const RegionRule(this.ww, this.slug, this._key);
  @override
  final String ww, slug;
  final String _key;
  @override
  String get route => '/games/world-$slug';
  @override
  String get gameId => 'world_${slug.replaceAll('-', '_')}';
  @override
  String get titleKey => 'worldRegion$_key';
  @override
  String get ruleKey => 'worldRegion${_key}Rules';

  bool get choco => this == doubleChoco || this == doubleChocoDeshon;
  bool get corners => this == sashigane || this == sashiganeDeshon;
  bool get compasses => this == compass || this == singularCompass;
  bool get outside => index >= deshon.index && index < recto.index;

  int get smallest => switch (this) {
    pentominousDeshon => 5,
    sashigane || sashiganeDeshon => 3,
    compass || singularCompass => 1,
    _ => 2,
  };

  @override
  bool ready(LoopBoard b, int joins) => regionList(b.grid, joins).every(
    (r) =>
        r.length >= smallest &&
        (this != araf || b.clues.where((c) => r.contains(c.at)).length > 1) &&
        (this != recto || b.clues.any((c) => r.contains(c.at))) &&
        (!compasses || r.length > 1 || b.clues.any((c) => c.at == r.single)),
  );

  @override
  bool solved(LoopBoard b, int joins) {
    final all = regionList(b.grid, joins);
    return all.every((r) => regionOk(b, r)) && _together(b, all);
  }

  /// Годится ли область сама по себе.
  bool regionOk(LoopBoard b, List<int> r) {
    final g = b.grid;
    final set = r.toSet();
    final clues = [
      for (final c in b.clues)
        if (c.kind != 'edge' && set.contains(c.at)) c,
    ];
    switch (this) {
      case doubleChoco || doubleChocoDeshon:
        final dark = r.where(b.shaded.contains).toList();
        final light = r.where((c) => !b.shaded.contains(c)).toList();
        if (dark.length != light.length || dark.isEmpty) return false;
        if (!connected(g, dark) || !connected(g, light)) return false;
        if (freeShape(g, dark) != freeShape(g, light)) return false;
        if (clues.any((c) => c.n != dark.length)) return false;
      case compass || singularCompass:
        if (clues.map((c) => c.at).toSet().length != 1) return false;
        if (clues.any((c) => compassCount(g, r, c.at, c.text) != c.n)) {
          return false;
        }
        if (this == singularCompass) {
          // Нет числа — значит, там любое другое.
          final said = {for (final c in clues) c.text};
          for (final way in const ['u', 'r', 'd', 'l']) {
            if (!said.contains(way) &&
                compassCount(g, r, clues.first.at, way) == b.number) {
              return false;
            }
          }
        }
      case sashigane || sashiganeDeshon:
        final corner = cornerOf(g, r);
        if (corner == null) return false;
        for (final c in clues) {
          if (c.kind == 'round') {
            if (c.at != corner || c.n >= 0 && c.n != r.length) return false;
          } else {
            // Стрелка стоит на конце и смотрит на угол.
            final near = r.where((x) => g.neighbours(c.at).contains(x));
            if (c.at == corner || near.length != 1) return false;
            if (g.step(c.at, sideOf(c.text)) != near.single) return false;
          }
        }
      case geminiRegions:
        if (r.length < 2 || clues.length != 1) return false;
      case pentominousDeshon:
        if (r.length != 5) return false;
        final shape = freeShape(g, r);
        if (clues.any((c) => pentominoNames[c.text] != shape)) return false;
      case recto:
        // Число — ширина плюс высота, а не площадь; оно в прямоугольнике одно.
        final x = r.map((c) => c % g.w).toSet(),
            y = r.map((c) => c ~/ g.w).toSet();
        if (x.length * y.length != r.length || clues.length != 1) return false;
        if (clues.single.n != x.length + y.length) return false;
      case araf:
        if (clues.length != 2) return false;
        final (a, z) = (clues.first.n, clues.last.n);
        if (r.length <= (a < z ? a : z) || r.length >= (a < z ? z : a)) {
          return false;
        }
      case deshon:
        break;
    }
    return !outside || epicentres(b, r).isNotEmpty;
  }

  bool _together(LoopBoard b, List<List<int>> all) {
    final g = b.grid;
    if (this == deshon) return all.length == b.number;
    if (this == geminiRegions) {
      final byLetter = <String, String>{};
      for (final r in all) {
        final c = b.clues.firstWhere((c) => r.contains(c.at));
        final form = '${fixedShape(g, r)} @${_place(g, r, c.at)}';
        if ((byLetter[c.text] ??= form) != form) return false;
      }
      return byLetter.values.toSet().length == byLetter.length;
    }
    if (this == pentominousDeshon) {
      final shape = List.filled(g.size, ''), owner = List.filled(g.size, -1);
      for (final (i, r) in all.indexed) {
        final s = freeShape(g, r);
        for (final c in r) {
          shape[c] = s;
          owner[c] = i;
        }
      }
      for (var c = 0; c < g.size; c++) {
        for (final side in const [loopRight, loopDown]) {
          final n = g.step(c, side);
          if (n >= 0 && owner[n] != owner[c] && shape[n] == shape[c]) {
            return false;
          }
        }
      }
    }
    return true;
  }

  @override
  List<int> broken(LoopBoard b, int joins) {
    final all = regionList(b.grid, joins);
    final bad = {
      for (final r in all)
        if (!regionOk(b, r)) ...r,
    };
    return [
      for (final (i, c) in b.clues.indexed)
        if (bad.contains(c.kind == 'edge' ? edgeCell(b.grid, c) : c.at)) i,
    ];
  }
}

List<List<int>> regionList(LoopGrid g, int joins) {
  final mask = g.masks(joins);
  final seen = <int>{};
  final found = <List<int>>[];
  for (var c = 0; c < g.size; c++) {
    if (!seen.add(c)) continue;
    final region = [c];
    for (var i = 0; i < region.length; i++) {
      for (final side in const [loopUp, loopRight, loopDown, loopLeft]) {
        if (mask[region[i]] & side == 0) continue;
        final next = g.step(region[i], side);
        if (seen.add(next)) region.add(next);
      }
    }
    found.add(region..sort());
  }
  return found;
}

int joinsOf(LoopGrid g, Iterable<int> region) {
  final set = region.toSet();
  var joins = 0;
  for (final c in set) {
    for (final side in const [loopRight, loopDown]) {
      final n = g.step(c, side);
      if (set.contains(n)) joins |= 1 << g.between(c, n);
    }
  }
  return joins;
}

/// Палец перетягивает клетку [to] в область клетки [from].
int takeCell(LoopGrid g, int joins, int from, int to) {
  final region = regionList(g, joins).firstWhere((r) => r.contains(from));
  if (region.contains(to)) return joins;
  final freed = freeCell(g, joins, to);
  var next = freed;
  for (final n in g.neighbours(to)) {
    if (region.contains(n)) next |= 1 << g.between(to, n);
  }
  return next;
}

int freeCell(LoopGrid g, int joins, int cell) {
  for (final n in g.neighbours(cell)) {
    joins &= ~(1 << g.between(cell, n));
  }
  return joins;
}

bool connected(LoopGrid g, List<int> cells) {
  final left = cells.toSet()..remove(cells.first);
  final queue = [cells.first];
  while (queue.isNotEmpty) {
    for (final n in g.neighbours(queue.removeLast())) {
      if (left.remove(n)) queue.add(n);
    }
  }
  return left.isEmpty;
}

String _norm(Iterable<(int, int)> cells) {
  final left = cells.map((c) => c.$1).reduce((a, b) => a < b ? a : b);
  final top = cells.map((c) => c.$2).reduce((a, b) => a < b ? a : b);
  final out = [for (final (x, y) in cells) (y - top) * 16 + x - left]..sort();
  return out.join('.');
}

String fixedShape(LoopGrid g, List<int> r) =>
    _norm([for (final c in r) (c % g.w, c ~/ g.w)]);

int _place(LoopGrid g, List<int> r, int at) {
  final left = r.map((c) => c % g.w).reduce((a, b) => a < b ? a : b);
  final top = r.map((c) => c ~/ g.w).reduce((a, b) => a < b ? a : b);
  return (at ~/ g.w - top) * 16 + at % g.w - left;
}

/// Форма с точностью до поворота и отражения.
String freeShape(LoopGrid g, List<int> r) =>
    _free([for (final c in r) (c % g.w, c ~/ g.w)]);

String _free(List<(int, int)> cells) {
  final forms = <String>[];
  for (var k = 0; k < 8; k++) {
    forms.add(_norm(cells));
    cells = k == 3
        ? [for (final (x, y) in cells) (-x, y)]
        : [for (final (x, y) in cells) (-y, x)];
  }
  return forms.reduce((a, b) => a.compareTo(b) < 0 ? a : b);
}

final pentominoNames = {
  for (final e in const {
    'F': [(1, 0), (2, 0), (0, 1), (1, 1), (1, 2)],
    'I': [(0, 0), (1, 0), (2, 0), (3, 0), (4, 0)],
    'L': [(0, 0), (0, 1), (0, 2), (0, 3), (1, 3)],
    'N': [(1, 0), (1, 1), (0, 2), (1, 2), (0, 3)],
    'P': [(0, 0), (1, 0), (0, 1), (1, 1), (0, 2)],
    'T': [(0, 0), (1, 0), (2, 0), (1, 1), (1, 2)],
    'U': [(0, 0), (2, 0), (0, 1), (1, 1), (2, 1)],
    'V': [(0, 0), (0, 1), (0, 2), (1, 2), (2, 2)],
    'W': [(0, 0), (0, 1), (1, 1), (1, 2), (2, 2)],
    'X': [(1, 0), (0, 1), (1, 1), (2, 1), (1, 2)],
    'Y': [(1, 0), (0, 1), (1, 1), (1, 2), (1, 3)],
    'Z': [(0, 0), (1, 0), (1, 1), (1, 2), (2, 2)],
  }.entries)
    e.key: _free(e.value),
};

/// Угол «уголка» шириной в клетку или null, если форма другая.
int? cornerOf(LoopGrid g, List<int> r) {
  final set = r.toSet();
  int degree(int c) => g.neighbours(c).where(set.contains).length;
  if (r.length < 3 || r.any((c) => degree(c) > 2)) return null;
  if (r.where((c) => degree(c) == 1).length != 2) return null;
  final turns = [
    for (final c in r)
      if (degree(c) == 2)
        if (g.neighbours(c).where(set.contains).toList() case [final a, final b]
            when (a - c).abs() != (b - c).abs())
          c,
  ];
  return turns.length == 1 ? turns.single : null;
}

int compassCount(LoopGrid g, List<int> r, int at, String way) => r.where((c) {
  final dx = c % g.w - at % g.w, dy = c ~/ g.w - at ~/ g.w;
  return switch (way) {
    'u' => dy < 0,
    'r' => dx > 0,
    'd' => dy > 0,
    _ => dx < 0,
  };
}).length;

/// Клетка, в которую входит путь от числа за краем. [LoopClue.at] — номер
/// строки или столбца, [LoopClue.text] — сторона, с которой число стоит.
int edgeCell(LoopGrid g, LoopClue c) => switch (c.text) {
  'u' => c.at,
  'd' => (g.h - 1) * g.w + c.at,
  'l' => c.at * g.w,
  _ => c.at * g.w + g.w - 1,
};

/// Клетки, до которых от каждого числа области есть путь нужной длины.
/// Длина считает и первую клетку, и сам эпицентр.
Set<int> epicentres(LoopBoard b, List<int> r) {
  final g = b.grid;
  final set = r.toSet();
  var centres = {...r};
  for (final c in b.clues) {
    if (c.kind != 'edge') continue;
    final start = edgeCell(g, c);
    if (!set.contains(start)) continue;
    centres = centres.intersection(_reach(g, set, start, c.n));
    if (centres.isEmpty) break;
  }
  return centres;
}

Set<int> _reach(LoopGrid g, Set<int> region, int start, int length) {
  final found = <int>{};
  final used = {start};
  void go(int at, int left) {
    if (left == 1) {
      found.add(at);
      return;
    }
    for (final n in g.neighbours(at)) {
      if (!region.contains(n) || !used.add(n)) continue;
      go(n, left - 1);
      used.remove(n);
    }
  }

  if (length > 0 && length <= region.length) go(start, length);
  return found;
}
