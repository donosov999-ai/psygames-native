// Сборка позы из облегчённого набора: общие рисунки, мех разностями ключей, обратные движения.
// © 2026 Denis Onosov (ODV999). All rights reserved. Proprietary.
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'age.dart';
import 'look_dress.dart';
import 'wear.dart';

Json readGz(Uint8List gz) => jsonDecode(utf8.decode(const GZipDecoder().decodeBytes(gz))) as Json;

/// Поза → обычный Lottie. Рисунки головы копируются: облик правит точки на месте.
void unpackPose(Json d, Json art) {
  for (final l in d['layers'] as List) {
    if (l['shapes'] is String) {
      l['shapes'] = copyJson(art[l['shapes']]);
      continue;
    }
    for (final g in l['shapes'] as List? ?? const []) {
      for (final s in g['it'] as List) {
        final ks = s['ks'];
        if (ks is! Map || ks['d'] == null) continue;
        final times = ks['t'] as List, steps = ks['d'] as List;
        final cur = [for (final x in ks['v'] as List) x as num];
        final keys = <dynamic>[];
        for (var j = 0; j < times.length; j++) {
          if (j > 0) {
            final q = steps[j - 1] as List;
            for (var n = 0; n < cur.length; n++) {
              cur[n] += q[n] as num;
            }
          }
          final v = <dynamic>[for (var i = 0; i < cur.length; i += 2) <dynamic>[cur[i], cur[i + 1]]];
          final zero = <dynamic>[for (var i = 0; i < v.length; i++) const <dynamic>[0, 0]];
          keys.add(<String, dynamic>{
            't': times[j],
            's': <dynamic>[<String, dynamic>{'i': zero, 'o': zero, 'v': v, 'c': true}],
            'i': {'x': 1, 'y': 1},
            'o': {'x': 0, 'y': 0},
          });
        }
        s['ks'] = <String, dynamic>{'a': 1, 'k': keys};
      }
    }
  }
}

/// Проигрывание задом наперёд прямо в ключах: «встал» = «лёг» наоборот. Ключи набора линейные или ступенька.
void reversePose(Json d) {
  final op = d['op'] as num;
  void walk(dynamic x) {
    if (x is List) {
      x.forEach(walk);
    } else if (x is Map) {
      final k = x['k'];
      if (x['a'] == 1 && k is List && k.isNotEmpty && k.first is Map) {
        final out = <dynamic>[], hold = k.any((q) => (q as Map)['h'] == 1);
        for (var i = k.length - 1; i >= 0; i--) {
          final q = Map<String, dynamic>.from(k[i] as Map);
          // ступенька держит значение ДО следующего ключа — в обратную сторону граница сдвигается на соседа
          q['t'] = hold ? (i + 1 < k.length ? op - (k[i + 1]['t'] as num) : 0) : op - (q['t'] as num);
          out.add(q);
        }
        x['k'] = out;
      } else {
        x.values.forEach(walk);
      }
    }
  }

  (d['layers'] as List).forEach(walk);
}

/// Всё, что нужно фоновому изоляту: сжатые файлы и облик.
class PoseJob {
  const PoseJob(this.name, this.pose, this.reversed, this.art, this.looks, this.weight, this.weightTo, this.dirt, this.sad, [this.coat, this.wear, this.age = SynapseAge.adult]);
  final String name;
  final Uint8List pose, art;
  final bool reversed;
  final Uint8List? looks;
  final double weight, dirt, sad;
  final double? weightTo;

  /// Красный, зелёный, синий 0..1.
  final List<double>? coat;
  final String? wear;
  final SynapseAge age;
}

Uint8List buildPose(PoseJob j) {
  final d = readGz(j.pose), art = readGz(j.art);
  unpackPose(d, art);
  if (j.reversed) reversePose(d);
  final looks = j.looks;
  final out = looks == null ? d : dressPose(j.name, d, readGz(looks), art, weight: j.weight, weightTo: j.weightTo, dirt: j.dirt, sad: j.sad, coat: j.coat);
  agePose(j.name, out, j.age);
  if (j.wear != null) putWear(out, j.wear!);
  return utf8.encode(jsonEncode(out));
}
