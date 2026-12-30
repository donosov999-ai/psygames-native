// Вещи Синапса: картинка-слой на кости головы, поэтому держится в любой позе и при любом облике.
// © 2026 Denis Onosov (ODV999). All rights reserved. Proprietary.
import 'look_dress.dart';

/// Середина вещи в координатах головы, поворот и ширина. [under] — под подбородком, позади головы.
const _place = <String, ({double x, double y, double r, double size, bool under})>{
  'party_hat': (x: 652, y: 118, r: 2, size: 330, under: false),
  'bow': (x: 652, y: 246, r: 3, size: 400, under: false),
  'glasses': (x: 646, y: 533, r: 3.6, size: 548, under: false),
  'bow_tie': (x: 640, y: 752, r: 2, size: 300, under: true),
};

const wearImage = 'wear', wearPixels = 320;

void putWear(Json d, String wear) {
  final at = _place[wear], layers = d['layers'] as List;
  final head = layers.indexWhere((l) => l['ind'] == 100);
  if (at == null || head < 0) return;
  bool has(String n) => layers.any((l) => l['nm'] == n);
  // В танце и за ноутбуком у кота свои очки.
  if (wear == 'glasses' && (has('shades') || has('specs'))) return;
  Json st(dynamic k) => <String, dynamic>{'a': 0, 'k': k};
  final scale = at.size / wearPixels * 100;
  d['assets'] = <dynamic>[
    ...d['assets'] as List? ?? const [],
    <String, dynamic>{'id': wearImage, 'w': wearPixels, 'h': wearPixels, 'u': '', 'p': '$wear.png', 'e': 0},
  ];
  // Усики поверх колпака и очков, бант — поверх усиков; бабочка — сразу за головой.
  final top = wear == 'bow' ? 0 : layers.lastIndexWhere((l) => '${l['nm']}'.startsWith('ant')) + 1;
  layers.insert(at.under ? head + 1 : top, <String, dynamic>{
    'ddd': 0, 'ty': 2, 'nm': 'wear', 'ind': 320, 'parent': 100, 'refId': wearImage,
    'ks': <String, dynamic>{
      'a': st(<dynamic>[wearPixels / 2, wearPixels / 2, 0]),
      'p': st(<dynamic>[at.x, at.y, 0]),
      'r': st(at.r),
      's': st(<dynamic>[scale, scale, 100]),
      'o': st(100),
    },
    'ip': 0, 'op': (d['op'] as num) + 1, 'st': 0, 'bm': 0,
  });
}
