// Возраст Синапса: те же рисунки и движения, другие пропорции — и у тела, и у деталей морды.
// Рисунок не подменяется: у взрослого морда точно по эталону, у младших её точки сдвинуты.
// © 2026 Denis Onosov (ODV999). All rights reserved. Proprietary.
import 'dart:math' as math;

import 'look_dress.dart' show Json;

/// Сколько Синапсу «лет». Порядок — порядок взросления.
enum SynapseAge {
  /// Котёнок: крошечный, голова больше тела, лапы и хвост короткие.
  kitten,

  /// Ребёнок: уже бегает, но голова всё ещё крупная.
  child,

  /// Подросток: вытянулся, лапы и хвост длинные, сам узкий.
  teen,

  /// Взрослый: рисунок как есть.
  adult;

  bool operator >=(SynapseAge other) => index >= other.index;

  /// Со скольких дней вместе начинается возраст. День считается, если кота кормили, мыли, гладили или с ним играли.
  static const childFrom = 7, teenFrom = 21, adultFrom = 60;

  static SynapseAge at(int days) => days >= adultFrom
      ? adult
      : days >= teenFrom
          ? teen
          : days >= childFrom
              ? child
              : kitten;
}

/// Пропорции возраста. Менять вид — только здесь.
class AgeShape {
  const AgeShape({required this.size, required this.head, required this.wide, required this.tall, required this.tail,
      this.eyes = 1, this.ears = 1, this.nose = 1, this.antennae = 1});

  /// Весь кот вместе с предметами; голова поверх этого; ширина и рост тела; хвост.
  final double size, head, wide, tall, tail;

  /// Детали морды относительно неё самой: глаза, уши, нос, светящиеся усики.
  final double eyes, ears, nose, antennae;

  static const of = <SynapseAge, AgeShape>{
    SynapseAge.kitten: AgeShape(size: .70, head: 1.27, wide: .92, tall: .84, tail: .66, eyes: 1.26, ears: 1.2, nose: .84, antennae: .8),
    SynapseAge.child: AgeShape(size: .83, head: 1.14, wide: .95, tall: .92, tail: .82, eyes: 1.13, ears: 1.12, nose: .91, antennae: .9),
    SynapseAge.teen: AgeShape(size: .93, head: .90, wide: .87, tall: 1.11, tail: 1.12, eyes: .96, ears: 1.14, nose: 1, antennae: 1.04),
  };
}

const _ground = [560, 1108];

/// Меняет пропорции готовой позы. Взрослый — поза без изменений.
void agePose(String name, Json d, SynapseAge age) {
  final s = AgeShape.of[age];
  if (s == null) return;
  final layers = (d['layers'] as List).cast<Json>();
  Json? layer(bool Function(Json l) f) {
    for (final l in layers) {
      if (f(l)) return l;
    }
    return null;
  }

  // Лежащего на боку и на спине не сплющиваем: там «рост» — это уже длина.
  final upright = !name.startsWith('sleep-');
  final wide = upright ? s.wide : (s.wide + s.tall) / 2, tall = upright ? s.tall : wide;
  final root = layer((l) => l['ind'] == 1), cat = layer((l) => l['ind'] == 2), head = layer((l) => l['ind'] == 100);
  if (root == null || cat == null) return;
  _scale(root, s.size, s.size);
  // Тело растёт от пола: лапы короче, а предметы на полу (они в root) остаются круглыми.
  _pivot(cat, _ground);
  _scale(cat, wide, tall);
  _face(layers, s);
  if (head != null) {
    _scale(head, s.head / wide, s.head / tall);
    // Крупная голова над миской: приподнята, чтобы еду было видно.
    if (name == 'eat') _each(head['ks']['p'] as Json, (v) => <dynamic>[v[0], (v[1] as num) - math.max(0, s.head - 1) * 270, 0]);
  }
  final tail = layer((l) => l['nm'] == 'tail' && l['parent'] == 2), body = layer((l) => l['nm'] == 'body');
  if (tail != null && body != null) {
    _pivot(tail, _root(tail, body));
    _scale(tail, s.tail, s.tail);
  }
}

void _each(Json p, List<dynamic> Function(List<dynamic> v) f) {
  if (p['a'] == 1) {
    for (final k in p['k'] as List) {
      if (k['s'] != null) k['s'] = f(k['s'] as List);
    }
  } else {
    p['k'] = f(p['k'] as List);
  }
}

void _scale(Json l, double x, double y) =>
    _each(l['ks']['s'] as Json, (v) => <dynamic>[(v[0] as num) * x, (v[1] as num) * y, 100]);

/// Переносит точку опоры слоя, не сдвигая сам слой (у слоя единичный масштаб и нет поворота).
void _pivot(Json l, List<num> at) {
  final ks = l['ks'] as Json, a = ks['a']['k'] as List;
  final dx = at[0] - (a[0] as num), dy = at[1] - (a[1] as num);
  ks['a'] = <String, dynamic>{'a': 0, 'k': <dynamic>[at[0], at[1], 0]};
  _each(ks['p'] as Json, (v) => <dynamic>[(v[0] as num) + dx, (v[1] as num) + dy, 0]);
}

/// Корень хвоста: его точка, ближайшая к середине тела.
List<num> _root(Json tail, Json body) {
  List<List<num>> points(Json l) => [
        for (final g in l['shapes'] as List)
          for (final s in g['it'] as List)
            if (s['ty'] == 'sh')
              for (final v in ((s['ks']['a'] == 1 ? s['ks']['k'][0]['s'][0] : s['ks']['k'])['v'] as List)) [v[0] as num, v[1] as num],
      ];
  final b = points(body), t = points(tail);
  final cx = b.fold<num>(0, (s, v) => s + v[0]) / b.length, cy = b.fold<num>(0, (s, v) => s + v[1]) / b.length;
  num far(List<num> v) => (v[0] - cx) * (v[0] - cx) + (v[1] - cy) * (v[1] - cy);
  return t.reduce((a, b) => far(a) <= far(b) ? a : b);
}

// ---- Морда. Глаза видны сквозь прорезь в рисунке головы, поэтому растягивается сама область:
// вместе с глазом растут прорезь и веки, щелей не остаётся.

const _warped = {'head', 'eyeback', 'eyeL', 'eyeR', 'lidL', 'lidR', 'shutL', 'shutR', 'dirt', 'nomouth'};

/// Центр, во сколько раз, докуда одинаково, где сходит на нет.
typedef _Lens = (double x, double y, double zoom, double inner, double outer);

void _face(List<Json> layers, AgeShape s) {
  final lenses = <_Lens>[
    (515, 519, s.eyes, 95, 185),
    (777, 536, s.eyes, 90, 180),
    (648, 600, s.nose, 26, 92),
  ];
  List<double> warp(num x, num y) {
    var dx = 0.0, dy = 0.0;
    for (final (cx, cy, zoom, inner, outer) in lenses) {
      final vx = x - cx, vy = y - cy, r = math.sqrt(vx * vx + vy * vy);
      if (r >= outer) continue;
      final t = r <= inner ? 0.0 : (r - inner) / (outer - inner);
      final k = (zoom - 1) * (1 - t * t * (3 - 2 * t));
      dx += vx * k;
      dy += vy * k;
    }
    return [x + dx, y + dy];
  }

  double tidy(num x) => (x * 10).round() / 10;
  void path(Json z) {
    final v = z['v'] as List, i = z['i'] as List, o = z['o'] as List;
    for (var n = 0; n < v.length; n++) {
      final x = v[n][0] as num, y = v[n][1] as num, to = warp(x, y);
      for (final t in [i, o]) {
        if (t[n][0] == 0 && t[n][1] == 0) continue;
        final e = warp(x + (t[n][0] as num), y + (t[n][1] as num));
        t[n] = <dynamic>[tidy(e[0] - to[0]), tidy(e[1] - to[1])];
      }
      v[n] = <dynamic>[tidy(to[0]), tidy(to[1])];
    }
  }

  for (final l in layers) {
    if (l['parent'] != 100) continue;
    final name = l['nm'] as String;
    if (name == 'earL' || name == 'earR') _scale(l, s.ears, s.ears);
    if (name == 'antL' || name == 'antR') _scale(l, s.antennae, s.antennae);
    if (name == 'specs' || name == 'shades') _scale(l, 1 + (s.eyes - 1) * .5, 1 + (s.eyes - 1) * .5);
    if (!_warped.contains(name) || l['shapes'] == null) continue;
    for (final g in l['shapes'] as List) {
      for (final q in g['it'] as List) {
        if (q['ty'] == 'sh') {
          final ks = q['ks'] as Json;
          if (ks['a'] == 1) {
            for (final k in ks['k'] as List) {
              if (k['s'] != null) path(k['s'][0] as Json);
            }
          } else {
            path(ks['k'] as Json);
          }
        } else if (q['ty'] == 'el' && q['p']['a'] != 1 && q['s']['a'] != 1) {
          final c = q['p']['k'] as List, to = warp(c[0] as num, c[1] as num);
          final e = warp((c[0] as num) + 1, c[1] as num), zoom = e[0] - to[0];
          q['p']['k'] = <dynamic>[tidy(to[0]), tidy(to[1])];
          q['s']['k'] = <dynamic>[for (final v in q['s']['k'] as List) tidy((v as num) * zoom)];
        }
      }
    }
    // Веко закрывается от своего верхнего края: край переехал — переезжает и опора.
    final a = l['ks']['a']['k'] as List;
    if (name.startsWith('lid')) _pivot(l, warp(a[0] as num, a[1] as num));
  }
}
