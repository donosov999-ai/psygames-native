// Облик Синапса поверх любой позы: вес, грязь, грусть. Точный перенос tools/synapse_looks.js —
// сверка чисел: tool/compare_looks.mjs. Правишь одно — правь второе.
// © 2026 Denis Onosov (ODV999). All rights reserved. Proprietary.
import 'dart:math' as math;

typedef Json = Map<String, dynamic>;

dynamic copyJson(dynamic x) => x is Map
    ? <String, dynamic>{for (final e in x.entries) e.key as String: copyJson(e.value)}
    : x is List
        ? <dynamic>[for (final v in x) copyJson(v)]
        : x;
num _n(dynamic x) => x as num;
double _fix(num x, int d) => double.parse(x.toStringAsFixed(d));
int _rnd(num x) => (x + .5).floor();
Json _st(dynamic k) => <String, dynamic>{'a': 0, 'k': k};
bool _an(Json p) => p['a'] == 1;

Json _lin(List<Json> k, [bool shape = false]) => <String, dynamic>{
      'a': 1,
      'k': <dynamic>[
        for (var i = 0; i < k.length; i++)
          <String, dynamic>{
            ...k[i],
            if (i < k.length - 1) ...{
              'i': shape ? {'x': 1, 'y': 1} : {'x': [1], 'y': [1]},
              'o': shape ? {'x': 0, 'y': 0} : {'x': [0], 'y': [0]},
            },
          }
      ]
    };

dynamic _mix(dynamic a, dynamic b, double q) {
  if (a is num) return a + (_n(b) - a) * q;
  if (a is List) return <dynamic>[for (var i = 0; i < a.length; i++) _mix(a[i], (b as List)[i], q)];
  if (a is Map) {
    return <String, dynamic>{
      for (final k in const ['i', 'o', 'v']) k: _mix(a[k], (b as Map)[k], q),
      'c': a['c'],
    };
  }
  return a;
}

/// Значение свойства в момент t: ключи набора линейные.
dynamic _val(Json p, num t) {
  if (!_an(p)) return copyJson(p['k']);
  final k = p['k'] as List;
  var i = 0;
  while (i < k.length - 2 && _n(k[i + 1]['t']) <= t) {
    i++;
  }
  final a = k[i], b = i + 1 < k.length ? k[i + 1] : a;
  final q = identical(a, b) || a['t'] == b['t'] ? 0.0 : math.min(1.0, math.max(0.0, (t - _n(a['t'])) / (_n(b['t']) - _n(a['t']))));
  return _mix(a['s'], b['s'], q.toDouble());
}

void _dense(Json p, List<double> times, bool shape) {
  p.addAll(_lin([
    for (final t in times)
      <String, dynamic>{
        't': t,
        's': _an(p)
            ? _val(p, t)
            : shape
                ? <dynamic>[_val(p, t)]
                : p['k'] is List
                    ? _val(p, t)
                    : <dynamic>[p['k']],
      }
  ], shape));
}

void _each(Json p, List<dynamic> Function(List<dynamic>) f) {
  if (_an(p)) {
    for (final k in p['k'] as List) {
      if (k['s'] != null) k['s'] = f(k['s'] as List);
    }
  } else {
    p['k'] = p['k'] is List ? f(p['k'] as List) : f(<dynamic>[p['k']])[0];
  }
}

List<Json> _paths(Json l) => [
      for (final g in l['shapes'] as List)
        for (final s in g['it'] as List)
          if (s['ty'] == 'sh') s['ks'] as Json
    ];
Json _at(Json p, int j) => (_an(p) ? p['k'][math.min(j, (p['k'] as List).length - 1)]['s'][0] : p['k']) as Json;

Json _soft(List<List<num>> v) {
  final n = v.length;
  double r(num x) => (x * 10 + .5).floor() / 10;
  final t = [
    for (var i = 0; i < n; i++)
      [r((v[(i + 1) % n][0] - v[(i + n - 1) % n][0]) / 6), r((v[(i + 1) % n][1] - v[(i + n - 1) % n][1]) / 6)]
  ];
  return <String, dynamic>{
    'i': <dynamic>[for (final q in t) <dynamic>[-q[0], -q[1]]],
    'o': <dynamic>[for (final q in t) <dynamic>[q[0], q[1]]],
    'v': <dynamic>[for (final q in v) <dynamic>[r(q[0]), r(q[1])]],
    'c': true,
  };
}

Json _tr0() => <String, dynamic>{'ty': 'tr', 'p': _st(<dynamic>[0, 0]), 'a': _st(<dynamic>[0, 0]), 's': _st(<dynamic>[100, 100]), 'r': _st(0), 'o': _st(100)};
Json _fill(List<num> c, num o) => <String, dynamic>{'ty': 'fl', 'c': _st(<dynamic>[...c]), 'o': _st(o), 'r': 1};
Json _group(String nm, List<Json> it) => <String, dynamic>{'ty': 'gr', 'nm': nm, 'it': <dynamic>[...it, _tr0()]};
Json _sharp(List<List<num>> v, {bool closed = true, List<List<num>>? i, List<List<num>>? o}) => <String, dynamic>{
      'i': <dynamic>[for (var k = 0; k < v.length; k++) <dynamic>[...(i?[k] ?? const [0, 0])]],
      'o': <dynamic>[for (var k = 0; k < v.length; k++) <dynamic>[...(o?[k] ?? const [0, 0])]],
      'v': <dynamic>[for (final q in v) <dynamic>[...q]],
      'c': closed,
    };
List<List<num>> _pts(dynamic p) => [for (final v in p as List) [_n(v[0]), _n(v[1])]];

List<double> _recolor(List c, List<double> coat) {
  final r = _n(c[0]).toDouble(), g = _n(c[1]).toDouble(), b = _n(c[2]).toDouble();
  final hi = math.max(r, math.max(g, b)), d = hi - math.min(r, math.min(g, b));
  if (d < .04) return [r, g, b];
  final h = 60 * (hi == r ? ((g - b) / d + 6) % 6 : hi == g ? (b - r) / d + 2 : (r - g) / d + 4);
  final q = math.max(0.0, math.min(1.0, math.min((h - 228) / 14, (322 - h) / 14)));
  if (q <= 0) return [r, g, b];
  final lt = .3 * coat[0] + .55 * coat[1] + .15 * coat[2], l = .3 * r + .55 * g + .15 * b;
  final dark = math.pow(math.min(1, l / .44), 1 - .35 * lt), up = math.max(0, (l - .44) / .56) * (.5 + .4 * lt);
  double mix(double x, double v) {
    final t = v * (1 - .15 * lt * lt) * dark;
    return x + (t + (1 - t) * up - x) * q;
  }

  return [mix(r, coat[0]), mix(g, coat[1]), mix(b, coat[2])];
}

const _front = {'legFL': [-36, 14], 'legFR': [112, -52], 'legBL': [-150, 84], 'legBR': [40, -28]};
const _side = {'tail': [-118, 14], 'legBL': [-60, 0], 'legBR': [-20, 0], 'legFL': [34, 0], 'legFR': [70, 0]};

/// [weight] −1 (кожа да кости) … 1 (шарик); с [weightTo] кот толстеет или худеет за одно проигрывание.
Json dressPose(String name, Json d, Json looks, Json art, {double weight = 0, double? weightTo, double dirt = 0, double sad = 0, List<double>? coat}) {
  final grow = weightTo != null;
  final w = grow ? 1.0 : weight;
  if (w == 0 && dirt == 0 && sad == 0 && coat == null) return d;
  final top = grow ? math.max(weight, weightTo) : w, low = grow ? math.min(weight, weightTo) : w;
  final op = _n(d['op']);
  final side = RegExp(r'^(side-|lie-)').hasMatch(name) && name != 'lie-down';
  final whole = const {'sleep-back': 'sback', 'sleep-side': 'sside'}[name];
  final eats = RegExp(r'(eat|lick)$').hasMatch(name), asleep = RegExp('sleep|doze|wake').hasMatch(name);
  // предмет в лапах: у толстого лапы не съезжают с клавиш и черенка
  final held = name == 'dig' || name == 'work' || name == 'phone';
  final sk = {
    'body': whole ?? (side ? 'storso' : 'torso'), 'tail': 'tail',
    'legFL': side ? 'sfl' : 'legFL', 'legFR': side ? 'sfl' : 'legFR',
    'legBL': side ? 'sbl' : 'legBL', 'legBR': side ? 'sbl' : 'legFR',
  };
  double ez(double x) {
    x = math.min(1, math.max(0, (x - .12) / .76));
    return x * x * (3 - 2 * x);
  }

  double at(num t) => grow ? weight + (weightTo - weight) * ez(t / op) : w;
  final grid = [for (var i = 0; i < 11; i++) _fix(op * i / 10, 2)];
  String kd(double x) => x > 0 ? 'fat' : 'thin';
  final shift = <String, List<num>>{...(side ? _side : _front), if (!side) 'tail': [whole != null ? -30 : -158, 92], if (held) ...const {'legFL': [-8, 4], 'legFR': [14, -10]}};
  double mv(String n, num t) {
    final x = at(t), s = shift[n];
    return s == null ? 0 : s[x > 0 ? 0 : 1] * x.abs();
  }

  List<double> times(Json? p) => ({
        ...grid,
        if (p != null && _an(p))
          for (final k in p['k'] as List) _n(k['t']).toDouble()
      }.toList()
        ..sort());
  void tmul(Json p, List<dynamic> Function(List<dynamic> s, double x, num t) f) {
    if (grow) {
      _dense(p, times(p), false);
      for (final k in p['k'] as List) {
        k['s'] = f(k['s'] as List, at(_n(k['t'])), _n(k['t']));
      }
    } else {
      _each(p, (s) => f(s, w, 0));
    }
  }

  final layers = d['layers'] as List;
  int idx(String nm) => layers.indexWhere((l) => l['nm'] == nm);
  // у толстого бок закрывает верх задней лапы
  if (!side && whole == null && top > 0 && w != 0) {
    final i = idx('legBL'), b = idx('body');
    if (i >= 0 && i < b) {
      final leg = layers.removeAt(i);
      layers.insert(b, leg);
    }
  }
  Json? first(bool Function(Json l) f) {
    for (final l in layers) {
      if (f(l as Json)) return l;
    }
    return null;
  }

  final head = first((l) => l['ind'] == 100);
  final arts = [for (final l in layers) if (_n(l['ind']) >= 200) l as Json];
  Json? a(String n) {
    for (final l in arts) {
      if (l['nm'] == n) return l;
    }
    return null;
  }

  Json blot(Json ks) => _group('dirt', [<String, dynamic>{'ty': 'sh', 'ks': ks}, _fill([.38, .27, .15, 1], 40 + 38 * dirt)]);

  for (final l in [...layers.cast<Json>()]) {
    final n = sk[l['nm']];
    if (n == null || _n(l['ind']) >= 100 || l['shapes'] == null) continue;
    final ps = _paths(l);
    Json? animated() {
      for (final p in ps) {
        if (_an(p)) return p;
      }
      return null;
    }

    if (grow) {
      final t = times(animated());
      for (final p in ps) {
        _dense(p, t, true);
      }
    }
    final an = animated();
    final ts = an == null ? <num>[0] : [for (final k in an['k'] as List) _n(k['t'])];
    final bind = (looks['bind'] as Map)[n] as List?;
    final shapes = l['shapes'] as List;
    if (w != 0) {
      // поворот части относительно позы привязки — чтобы бока росли вместе с наклоном тела
      final rot = <List<double>>[];
      for (var j = 0; j < ts.length; j++) {
        if (bind == null) {
          rot.add(const [1, 0]);
          continue;
        }
        var i = 0;
        double cx = 0, cy = 0, bx = 0, by = 0;
        final q = <List>[];
        for (final p in ps) {
          for (final v in _at(p, j)['v'] as List) {
            q.add(v as List);
            cx += _n(v[0]);
            cy += _n(v[1]);
            bx += _n(bind[i++]);
            by += _n(bind[i++]);
          }
        }
        final m = q.length;
        double c = 0, s = 0;
        for (var k = 0; k < m; k++) {
          final x = _n(bind[2 * k]) - bx / m, y = _n(bind[2 * k + 1]) - by / m;
          final xx = _n(q[k][0]) - cx / m, yy = _n(q[k][1]) - cy / m;
          c += x * xx + y * yy;
          s += x * yy - y * xx;
        }
        final h = math.sqrt(c * c + s * s), r = h == 0 ? 1.0 : h;
        rot.add([c / r, s / r]);
      }
      for (var j = 0; j < ts.length; j++) {
        var i = 0;
        final c = rot[j][0], s = rot[j][1], x0 = at(ts[j]), m = x0.abs();
        final delta = (looks['d'] as Map)[n]?[kd(x0)] as List?;
        final dx = mv(l['nm'] as String, ts[j]);
        for (final p in ps) {
          final go = _an(p) || j == 0;
          for (final v in _at(p, j)['v'] as List) {
            if (go) {
              final x = delta == null ? 0.0 : _n(delta[i]) * m, y = delta == null ? 0.0 : _n(delta[i + 1]) * m;
              v[0] = _n(v[0]) + c * x - s * y + dx;
              final ny = _n(v[1]) + s * x + c * y;
              v[1] = ny > 1098 && bind == null ? 1098 + (ny - 1098) * .12 : ny;
            }
            i += 2;
          }
        }
      }
    }
    // пушистый круг под рисунком торса: растёт изнутри тела вместе с весом
    final pf = (looks['puff'] as Map?)?[n];
    Json? puff;
    if (pf != null && w != 0 && top > 0) {
      final pick = {for (final i in pf['i'] as List) _n(i).toInt()};
      final delta = looks['d'][n]['fat'] as List, pp = _pts(pf['p']), c = pf['c'] as List, o = pf['o'] as List;
      final z = <Json>[];
      for (var j = 0; j < ts.length; j++) {
        final x = math.max(0.0, at(ts[j]));
        var i = 0;
        double sx = 0, sy = 0;
        for (final p in ps) {
          for (final v in _at(p, j)['v'] as List) {
            if (pick.contains(i)) {
              sx += _n(v[0]) - _n(delta[2 * i]) * x;
              sy += _n(v[1]) - _n(delta[2 * i + 1]) * x;
            }
            i++;
          }
        }
        final m = pick.length, k = .3 + .7 * x;
        final cx = _n(c[0]) + (_n(o[0]) - _n(c[0])) * x + sx / m - _n(c[0]);
        final cy = _n(c[1]) + (_n(o[1]) - _n(c[1])) * x + sy / m - _n(c[1]);
        z.add(_sharp([for (final q in pp) [_rnd(cx + q[0] * k), _rnd(math.min(1100, cy + q[1] * k))]]));
      }
      final fl = copyJson((shapes.last['it'] as List).firstWhere((s) => s['ty'] == 'fl')) as Json;
      puff = _group('puff', [
        <String, dynamic>{
          'ty': 'sh',
          'ks': an != null ? _lin([for (var j = 0; j < ts.length; j++) {'t': ts[j], 's': <dynamic>[z[j]]}], true) : _st(z[0]),
        },
        fl,
      ]);
    }
    final thin = math.max(0.0, -low);
    final ribs = thin > .35 ? ((looks['rib'] as Map)[n] as List?) ?? const [] : const [];
    final mud = dirt > 0 ? ((looks['spot'] as Map)[n] as List?) ?? const [] : const [];
    if (ribs.isNotEmpty || mud.isNotEmpty) {
      final g = <Json>[], big = .75 + .75 * dirt;
      for (final (q, rib) in [
        for (final q in ribs) (q, true),
        for (final q in mud.take((mud.length * dirt).ceil())) (q, false),
      ]) {
        final pick = {for (final i in q['i'] as List) _n(i).toInt()}, c0 = _n(q['c'][0]), c1 = _n(q['c'][1]);
        final f = <List<double>>[];
        for (var j = 0; j < ts.length; j++) {
          var i = 0;
          double x = 0, y = 0;
          for (final p in ps) {
            for (final v in _at(p, j)['v'] as List) {
              if (pick.contains(i)) {
                x += _n(v[0]);
                y += _n(v[1]);
              }
              i++;
            }
          }
          f.add([x / pick.length - c0, y / pick.length - c1]);
        }
        Json mk(dynamic p, List<double> o) {
          final z = rib ? 1.0 : big;
          return _soft([for (final v in _pts(p)) [c0 + (v[0] - c0) * z + o[0], math.min(1104, c1 + (v[1] - c1) * z + o[1])]]);
        }

        for (final p in q['p'] as List) {
          final b = blot(an != null
              ? _lin([for (var j = 0; j < ts.length; j++) {'t': ts[j], 's': <dynamic>[mk(p, f[j])]}], true)
              : _st(mk(p, f[0])));
          if (rib) {
            int o(double x) => _rnd(46 * math.max(0, math.min(1, (-x - .35) / .5)));
            b['it'][1]['c'] = _st(<dynamic>[.22, .11, .34, 1]);
            b['it'][1]['o'] = grow ? _lin([for (final t in grid) {'t': t, 's': <dynamic>[o(at(t))]}]) : _st(o(w));
          }
          g.add(b);
        }
      }
      shapes.insertAll(0, g);
    }
    if (puff != null) shapes.add(puff);
  }

  if (w != 0) {
    final h = a('head');
    if (h != null) {
      var i = 0;
      for (final p in _paths(h)) {
        if (grow) _dense(p, grid, true);
        final i0 = i;
        for (final (z, t) in _an(p) ? [for (final k in p['k'] as List) (k['s'][0], _n(k['t']))] : [(p['k'], 0 as num)]) {
          final x = at(t), delta = looks['d']['head'][kd(x)] as List;
          i = i0;
          for (final v in z['v'] as List) {
            v[0] = _n(v[0]) + _n(delta[i++]) * x.abs();
            v[1] = _n(v[1]) + _n(delta[i++]) * x.abs();
          }
        }
      }
    }
    if (head != null) {
      tmul(head['ks']['s'] as Json, (s, x, _) {
        final f = 1 + (x > 0 ? (whole != null ? .02 : -.11) : .05) * x;
        return <dynamic>[_n(s[0]) * f, _n(s[1]) * f, 100];
      });
      final o = whole == 'sback' ? const [46, 84] : whole != null ? const [0, 0] : const [0, 6];
      tmul(head['ks']['p'] as Json, (p, x, _) {
        final k = math.max(0.0, -x);
        return <dynamic>[_n(p[0]) + o[0] * k, _n(p[1]) + o[1] * k, 0];
      });
    }
    for (final (m, leg) in const [('palm', 'legFR'), ('suds', 'legFR'), ('palm2', 'legFL')]) {
      final l = a(m);
      if (l != null) tmul(l['ks']['p'] as Json, (p, _, t) => <dynamic>[_n(p[0]) + mv(side ? '' : leg, t), p[1], 0]);
    }
    final shadow = first((l) => l['nm'] == 'shadow');
    if (shadow != null) {
      final ks = shadow['ks'] as Json;
      ks['a'] = _st(<dynamic>[560, 1114, 0]);
      ks['p'] = _st(<dynamic>[560, 1114, 0]);
      ks['s'] = _st(<dynamic>[100, 100, 100]);
      tmul(ks['s'] as Json, (_, x, __) => <dynamic>[100 + (x > 0 ? 55 : 20) * x, 100, 100]);
    }
  }

  // окрас: лиловая шерсть → любой цвет с теми же тенями и бликами; розовое, глаза и бирюза остаются
  void paint(List shapes) {
    if (coat == null) return;
    for (final g in shapes) {
      if (g['nm'] == 'dirt') continue;
      for (final s in g['it'] as List) {
        if (s['ty'] == 'fl' && s['c']['a'] != 1) s['c'] = _st(<dynamic>[for (final x in _recolor(s['c']['k'] as List, coat)) _fix(x, 3), 1]);
      }
    }
  }

  // цвет: пыль и тоска глушат шерсть; глаза, рот, язык и предметы не трогаем
  void gray(Json l, double k, List<double> to, double dim) {
    for (final g in l['shapes'] as List? ?? const []) {
      if (g['nm'] == 'dirt') continue;
      for (final s in g['it'] as List) {
        if (s['ty'] != 'fl' || s['c']['a'] == 1) continue;
        final c = s['c']['k'] as List, m = .3 * _n(c[0]) + .55 * _n(c[1]) + .15 * _n(c[2]) + .05;
        s['c'] = _st(<dynamic>[for (var i = 0; i < 3; i++) _fix((_n(c[i]) + (m * to[i] - _n(c[i])) * k) * dim, 3), 1]);
      }
    }
  }

  const dust = [1.16, .98, .80], gloom = [1.0, .98, 1.1];
  final furry = RegExp('^(head|ear|lid|shut|nomouth|ant|palm)');
  for (final l in layers.cast<Json>()) {
    if (l['shapes'] != null && ((_n(l['ind']) < 100 && sk[l['nm']] != null) || furry.hasMatch(l['nm'] as String))) paint(l['shapes'] as List);
  }
  for (final l in layers.cast<Json>()) {
    final nm = l['nm'] as String, ant = nm.startsWith('ant');
    if (!((_n(l['ind']) < 100 && sk[nm] != null) || furry.hasMatch(nm)) || l['shapes'] == null) continue;
    if (dirt > 0) gray(l, .56 * dirt, ant ? const [.72, 1, .86] : dust, 1 - .16 * dirt);
    if (sad > 0) gray(l, (ant || nm == 'tail' ? .42 : .16) * sad, gloom, 1 - (ant ? .12 : .05) * sad);
  }
  final blush = a('blush');
  if (blush != null && (dirt > 0 || sad > 0)) blush['ks']['o'] = _st(100 - 55 * math.max(dirt, sad));
  if (head == null) return d;

  Json tr(num px, num py, [num r = 0, num sx = 100, num sy = 100]) => <String, dynamic>{
        'a': _st(<dynamic>[px, py, 0]), 'p': _st(<dynamic>[px, py, 0]), 'r': _st(r), 's': _st(<dynamic>[sx, sy, 100]), 'o': _st(100),
      };
  Json lay(String nm, int ind, List<dynamic> shapes, Json ks) => <String, dynamic>{
        'ddd': 0, 'ty': 4, 'nm': nm, 'ind': ind, 'parent': 100, 'ks': ks, 'ip': 0, 'op': op + 1, 'st': 0, 'bm': 0, 'shapes': shapes,
      };
  void put(Json? before, List<Json> l) => layers.insertAll(math.max(0, before == null ? -1 : layers.indexOf(before)), l);

  if (dirt > 0) {
    final heads = looks['head'] as List, s = <dynamic>[];
    for (final v in heads.take((heads.length * dirt).ceil())) {
      final f = _pts(v[0]), z = .8 + .45 * dirt;
      final cx = f.fold<double>(0, (s, q) => s + q[0] / f.length), cy = f.fold<double>(0, (s, q) => s + q[1] / f.length);
      for (final p in v as List) {
        s.add(blot(_st(_soft([for (final q in _pts(p)) [cx + (q[0] - cx) * z, cy + (q[1] - cy) * z]]))));
      }
    }
    if (dirt > .6) {
      for (final (x, y, r) in const [(892, 655, .5), (352, 560, -.7), (560, 262, .3)]) {
        final c = math.cos(r), n = math.sin(r);
        final g = blot(_st(_sharp([for (final q in const [[-26, 0], [-6, -7], [26, -2], [-4, 6]]) [x + q[0] * c - q[1] * n, y + q[0] * n + q[1] * c]])));
        g['it'][1] = _fill([.42, .50, .25, 1], 100);
        s.insert(0, g);
      }
    }
    put(a('head'), [lay('dirt', 300, s, tr(0, 0))]);
    if (dirt > .6) {
      for (final (q, ph, rx, ry, cy, ln) in [
        const (0, .1, 270, 55, 150, 1), const (1, .62, 340, 60, 270, -1),
        if (dirt > .85) ...const [(2, .35, 300, 70, 210, -1), (3, .85, 230, 50, 110, 1)],
      ]) {
        final turns = math.max(1, _rnd(op / 62)), m = math.max(8, turns * 12);
        final k = <Json>[
          for (var j = 0; j <= m; j++)
            () {
              final r = 2 * math.pi * (ph + ln * turns * j / m);
              return <String, dynamic>{
                't': _fix(op * j / m, 2),
                's': <dynamic>[_fix(640 + rx * math.cos(r), 1), _fix(cy + ry * math.sin(r) + 16 * math.sin(3 * r), 1), 0],
              };
            }()
        ];
        Json e(num x, num y, num sx, num sy, List<num> c, num o) => _group('fly', [
              <String, dynamic>{'ty': 'el', 'p': _st(<dynamic>[x, y]), 's': _st(<dynamic>[sx, sy])},
              _fill([...c, 1], o),
            ]);
        final f = lay('fly', 301 + q, <dynamic>[
          e(0, 0, 36, 25, const [.13, .12, .16], 100),
          e(-12, -16, 30, 19, const [.82, .88, .95], 80),
          e(13, -16, 30, 19, const [.82, .88, .95], 80),
        ], tr(0, 0));
        f['ks']['p'] = _lin(k);
        layers.insert(0, f);
      }
    }
    // запах: три волны над спиной, поднимаются и тают
    if (dirt > .85) {
      for (final (q, x, y) in const [(0, 300, 330), (1, 955, 360), (2, 215, 440)]) {
        final cyc = math.max(1, _rnd(op / 48));
        Json wave(int s) => _sharp([[x, y], [x + 16 * s, y - 45], [x - 16 * s, y - 90], [x + 12 * s, y - 135]],
            closed: false, i: const [[0, 0], [0, 18], [0, 18], [0, 18]], o: const [[0, -18], [0, -18], [0, -18], [0, 0]]);
        final k = <Json>[for (var j = 0; j <= cyc * 4; j++) {'t': _fix(op * j / cyc / 4, 2), 's': <dynamic>[wave(j.isOdd ? -1 : 1)]}];
        final kp = <Json>[], ko = <Json>[];
        for (var j = 0; j < cyc; j++) {
          final from = op * j / cyc, to = op * (j + 1) / cyc - .02;
          for (final (u, p, o) in const [(0.0, 36, 0), (.35, 10, 70), (.7, -16, 55), (1.0, -40, 0)]) {
            final t = _fix(from + (to - from) * u, 2);
            kp.add({'t': t, 's': <dynamic>[0, p, 0]});
            ko.add({'t': t, 's': <dynamic>[o]});
          }
        }
        final l = lay('smell', 306 + q, <dynamic>[
          _group('smell', [
            <String, dynamic>{'ty': 'sh', 'ks': _lin(k, true)},
            <String, dynamic>{'ty': 'st', 'c': _st(<dynamic>[.43, .56, .14, 1]), 'o': _st(100), 'w': _st(14), 'lc': 2, 'lj': 2},
          ])
        ], tr(0, 0));
        l['ks']['p'] = _lin(kp);
        l['ks']['o'] = _lin(ko);
        layers.insert(0, l);
      }
    }
  }

  if (sad > 0) {
    final pose = name.endsWith('sad') ? .45 : 1.0;
    void add(Json? l, double v) {
      if (l != null) _each(l['ks']['r'] as Json, (s) => <dynamic>[_n(s[0]) + v]);
    }

    // ухо опускается от внутреннего края: у макушки не остаётся щели
    for (final (n, x, y, r) in const [('earL', 512, 284, -32), ('earR', 790, 300, 32)]) {
      final l = a(n);
      if (l == null) continue;
      l['ks']['a'] = _st(<dynamic>[x, y, 0]);
      l['ks']['p'] = _st(<dynamic>[x, y, 0]);
      add(l, r * sad * pose);
    }
    add(a('antL'), -16 * sad * pose);
    add(a('antR'), 16 * sad * pose);
    if (whole == null && !asleep) {
      _each(head['ks']['p'] as Json, (p) => <dynamic>[p[0], _n(p[1]) + 22 * sad * pose, 0]);
      if (sad > .5) {
        List<dynamic> shape(String n) {
          final c = copyJson(art[n]) as List;
          if (n != 'frown') paint(c);
          return c;
        }
        if (!eats) {
          for (final x in const ['maw', 'tongue']) {
            final l = a(x);
            if (l != null) l['ks']['o'] = _st(0);
          }
          if (a('frown') == null) {
            final nm = lay('nomouth', 311, shape('nomouth'), tr(0, 0));
            if (dirt > 0) gray(nm, .56 * dirt, dust, 1 - .16 * dirt);
            gray(nm, .16 * sad, gloom, 1 - .05 * sad);
            put(a('blush') ?? a('head'), [lay('frown', 312, shape('frown'), tr(0, 0)), nm]);
          }
        }
        if (!name.endsWith('sad')) {
          for (final (s, ind, cx, y, r) in const [('L', 313, 514, 443, -1), ('R', 314, 777, 458, 1)]) {
            final q = lay('lid$s', ind, shape('lid$s'), tr(cx, y, r * 13 * sad, 100, 26 * sad));
            if (dirt > 0) gray(q, .56 * dirt, dust, 1 - .16 * dirt);
            put(a('eyeL'), [q]);
          }
        }
      }
    }
  }
  return d;
}
