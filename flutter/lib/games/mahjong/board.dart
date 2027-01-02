import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../shell/game_colors.dart';
import '../../shell/l10n.dart';
import 'model.dart';
import 'resume.dart';

/// ОБЪЁМНАЯ ДОСКА (решение Дениса 02.01.2027, задача 5ae8b92d).
///
/// 🔴 ЯРКОСТЬ ЗНАЧИТ ТОЛЬКО ОДНО: можно ли снять плитку. Раньше к тени занятости
/// прибавлялась тень уровня, и свободная плитка внизу (25 %) была темнее занятой
/// наверху (21 %): двойники, которые можно снять, выглядели как запертые. Высоту
/// показывают толщина, сдвиг и тень, а не цвет плитки.
class MahjongGeometry {
  const MahjongGeometry._(this.frame, this.tile, this.aspect);

  factory MahjongGeometry.fit(
    MahjongExtent frame, {
    required double width,
    required double height,
    double padX = 12,
    double padY = 16,
  }) {
    final cols = frame.halfX / 2, rows = frame.halfY / 2, floors = frame.layer + 1;
    final wanted = min(maxTile, (width - padX) / (cols + floors * stepX));
    final free = height - padY;
    // Сначала ужимается высота плитки, и только потом — вся плитка: рисунок квадратный,
    // и на низком поле квадратная кость крупнее вытянутой.
    final ratio = ((free / wanted - floors * stepY - lift) / rows).clamp(1.0, tall);
    final tile = min(wanted, free / (ratio * rows + floors * stepY + lift));
    return MahjongGeometry._(frame, max(2, tile), ratio);
  }

  /// Вытянутость кости, сдвиг слоя вправо и вверх, подъём выбранной — в ширинах плитки.
  static const double tall = 1.28, stepX = 0.05, stepY = 0.13, lift = 0.10;
  static const double maxTile = 76;

  /// Доля ширины плитки под рисунок.
  static const double picture = 0.84;

  final MahjongExtent frame;
  final double tile;
  final double aspect;

  double get tileH => tile * aspect;
  double get sideX => tile * stepX;
  double get sideY => tile * stepY;
  double get rise => tile * lift;
  double get boardW => tile * frame.halfX / 2 + (frame.layer + 1) * sideX;
  double get boardH => tileH * frame.halfY / 2 + (frame.layer + 1) * sideY + rise;

  /// Лицевая грань плитки на доске, без бока и подъёма.
  Rect face(Tile t) => Rect.fromLTWH(
    sideX + t.x * tile / 2 + t.layer * sideX,
    rise + t.y * tileH / 2 + (frame.layer - t.layer) * sideY,
    tile,
    tileH,
  );
}

class MahjongBoard extends StatelessWidget {
  const MahjongBoard({
    super.key,
    required this.tiles,
    required this.alive,
    required this.selected,
    required this.blockers,
    required this.hidden,
    required this.won,
    required this.height,
    this.hint = const [],
    this.onTap,
    this.preview = false,
    this.frame,
    this.numbered = false,
  });

  final List<Tile> tiles;
  final List<bool> alive;
  final int? selected;
  final List<int> blockers;

  /// Пара, которую подсветила подсказка.
  final List<int> hint;
  final bool hidden;
  final bool won;
  final double height;
  final void Function(int)? onTap;
  final bool preview;
  final MahjongExtent? frame;
  final bool numbered;

  static String face(int symbol) =>
      _TileView._faces[symbol.abs() % _TileView._faces.length];

  @override
  Widget build(BuildContext context) {
    final extent = frame ?? mahjongExtent(tiles);
    final free = freeFlags(tiles, alive);
    final tap = onTap;
    // Снизу вверх, внутри слоя — сверху вниз и справа налево: бок плитки закрывает
    // сосед слева и плитка снизу, как у настоящей стопки.
    final order = [
      for (var i = 0; i < tiles.length; i += 1)
        if (alive[i]) i,
    ]..sort((a, b) {
        final byLayer = tiles[a].layer.compareTo(tiles[b].layer);
        if (byLayer != 0) return byLayer;
        final byY = tiles[a].y.compareTo(tiles[b].y);
        return byY != 0 ? byY : tiles[b].x.compareTo(tiles[a].x);
      });

    return LayoutBuilder(
      builder: (context, c) {
        // 🔴 Размер — от того, что дал каркас, а не от окна: окно не знает про шапку.
        final g = MahjongGeometry.fit(
          extent,
          width: c.maxWidth,
          height: height,
          padX: preview ? 4 : 12,
          padY: preview ? 4 : 16,
        );
        return Center(
          child: SizedBox(
            width: g.boardW,
            height: g.boardH,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (var layer = 0; layer <= extent.layer; layer += 1) ...[
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _LayerShadow([
                          for (final i in order)
                            if (tiles[i].layer == layer) g.face(tiles[i]),
                        ], g),
                      ),
                    ),
                  ),
                  for (final i in order)
                    if (tiles[i].layer == layer)
                      _TileView(
                        key: Key('${preview ? 'setup-' : ''}плитка$i'),
                        index: i,
                        tile: tiles[i],
                        geometry: g,
                        numbered: numbered,
                        free: free[i],
                        selected: selected == i,
                        hinted: hint.contains(i),
                        blocking: blockers.contains(i),
                        // Скрытая информация: лицо видно, только когда сверху никто не лежит.
                        faceUp: !hidden || !coveredFromAbove(tiles, alive, i),
                        onTap: won || tap == null ? null : () => tap(i),
                      ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Материал плитки: кость, её кромка, подложка, погашенная кость и тень.
/// Это цвета предмета, а не роли экрана; остальные тона выводятся из них.
abstract final class _Bone {
  static const face = Color(0xFFFFFBEF);
  static const edge = Color(0xFFE3D3A6);
  static const jade = Color(0xFF1F7A5C);
  static const busy = Color(0xFF8C98A3);
  static const ink = Color(0xFF0B1B2B);

  static Color mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;
}

/// Тень слоя ложится на всё, что ниже. Один контур на слой: тени соседей не складываются
/// в тёмные швы.
class _LayerShadow extends CustomPainter {
  const _LayerShadow(this.faces, this.g);

  final List<Rect> faces;
  final MahjongGeometry g;

  @override
  void paint(Canvas canvas, Size size) {
    if (faces.isEmpty) return;
    final path = Path();
    for (final f in faces) {
      path.addRRect(RRect.fromRectAndRadius(
        f.shift(Offset(g.tile * 0.07, g.sideY + g.tile * 0.12)),
        Radius.circular(g.tile * 0.15),
      ));
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = _Bone.ink.withValues(alpha: 0.32)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, max(0.5, g.tile * 0.07)),
    );
  }

  @override
  bool shouldRepaint(_LayerShadow old) =>
      old.g.tile != g.tile || old.g.aspect != g.aspect || !listEquals(old.faces, faces);
}

class _TileBody extends CustomPainter {
  const _TileBody(this.g, {required this.free, required this.raised});

  final MahjongGeometry g;
  final bool free;
  final double raised;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(g.tile * 0.15);
    final face = Rect.fromLTWH(g.sideX, 0, g.tile - 0.5, g.tileH - 0.5);
    final depth = g.sideY + raised;
    final base = free ? _Bone.jade : _Bone.mix(_Bone.jade, _Bone.busy, 0.45);
    final edge = free ? _Bone.edge : _Bone.mix(_Bone.busy, _Bone.ink, 0.15);
    const steps = 7;
    for (var k = steps; k > 0; k -= 1) {
      final z = k / steps;
      final body = RRect.fromRectAndRadius(
        face.shift(Offset(-g.sideX * z, depth * z)),
        radius,
      );
      canvas.drawRRect(body, Paint()..color = z > 0.5 ? base : edge);
      if (k == steps) {
        canvas.drawRRect(
          body,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.9
            ..color = _Bone.mix(_Bone.jade, _Bone.ink, 0.6),
        );
      }
    }
    final plate = RRect.fromRectAndRadius(face, radius);
    canvas.drawRRect(
      plate,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: const Alignment(0, 1),
          colors: free
              ? [Colors.white, _Bone.face, _Bone.mix(_Bone.face, _Bone.edge, 0.35)]
              : [
                  _Bone.mix(_Bone.busy, Colors.white, 0.10),
                  _Bone.busy,
                  _Bone.mix(_Bone.busy, _Bone.ink, 0.10),
                ],
          stops: const [0, 0.55, 1],
        ).createShader(face),
    );
    canvas.drawRRect(
      plate,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = free
            ? _Bone.mix(_Bone.edge, _Bone.ink, 0.35)
            : _Bone.mix(_Bone.busy, _Bone.ink, 0.35),
    );
    canvas.drawRRect(
      plate.deflate(1.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: free ? 0.95 : 0.22),
    );
  }

  @override
  bool shouldRepaint(_TileBody old) =>
      old.free != free || old.raised != raised || old.g.tile != g.tile || old.g.aspect != g.aspect;
}

class _TileView extends StatelessWidget {
  const _TileView({
    super.key,
    required this.index,
    required this.tile,
    required this.geometry,
    required this.free,
    required this.selected,
    required this.hinted,
    required this.blocking,
    required this.faceUp,
    required this.onTap,
    required this.numbered,
  });

  final int index;
  final Tile tile;
  final MahjongGeometry geometry;
  final bool free;
  final bool selected;
  final bool hinted;
  final bool blocking;
  final bool faceUp;
  final VoidCallback? onTap;
  final bool numbered;

  // The original web deck, in the same order: a saved symbol id therefore
  // restores the same artwork instead of being remapped to a different face.
  static const _faces = [
    '🀄',
    '🎋',
    '🌸',
    '🐉',
    '🀙',
    '⭐',
    '🍀',
    '🔥',
    '💎',
    '🌙',
    '🎴',
    '🐲',
    '🍁',
    '🌊',
    '⚡',
    '❄️',
    '☀️',
    '🍎',
    '🍇',
    '🍋',
    '🐟',
    '🦋',
    '🐢',
    '🐧',
    '🐝',
    '🌺',
    '🌵',
    '🍄',
    '🎯',
    '🎲',
    '🔔',
    '⚓',
    '🎵',
    '🌈',
    '🎈',
    '🍒',
  ];

  @override
  Widget build(BuildContext context) {
    final g = geometry;
    final colors = GameColors.of(context);
    final at = g.face(tile);
    final raised = selected || hinted ? g.rise : 0.0;
    final face = faceUp ? MahjongBoard.face(tile.symbol) : '?';
    final name = faceUp ? face : L.t('mjTileHidden');
    final mark = blocking
        ? colors.wrong
        : selected || hinted
        ? colors.highlight
        : null;
    final pic = g.tile * MahjongGeometry.picture;
    return Positioned(
      left: at.left - g.sideX,
      top: at.top - raised,
      width: g.tile + g.sideX,
      height: g.tileH + g.sideY + raised,
      child: Semantics(
        // Ключи — прямо в вызове: сборщик словаря (tools/embed-l10n.mjs) ищет их текстом.
        label: free
            ? L.f('mjTileFreeA11y', {'face': name})
            : L.f('mjTileA11y', {'face': name}),
        value: numbered ? '${index + 1}' : '${at.left.round()},${at.top.round()}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: CustomPaint(
            painter: _TileBody(g, free: free, raised: raised),
            child: Stack(
              children: [
                Positioned(
                  left: g.sideX,
                  top: 0,
                  width: g.tile,
                  height: g.tileH,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (faceUp)
                        SvgPicture.asset(
                          'assets/mahjong_faces/emoji_u${face.runes.first.toRadixString(16)}.svg',
                          width: pic,
                          height: pic,
                          excludeFromSemantics: true,
                        )
                      else
                        ExcludeSemantics(
                          child: Text(
                            '?',
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(fontSize: g.tile * 0.6, color: _Bone.ink, height: 1),
                          ),
                        ),
                      // Рисунок занятой плитки гасится её же костью: двойник, который
                      // снять нельзя, не должен звать глаз. Без слоя прозрачности на плитку.
                      if (!free)
                        Positioned.fill(
                          child: Padding(
                            padding: const EdgeInsets.all(2.5),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: _Bone.busy.withValues(alpha: 0.87),
                                borderRadius: BorderRadius.circular(g.tile * 0.12),
                              ),
                            ),
                          ),
                        ),
                      if (mark != null)
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(g.tile * 0.15),
                              border: Border.all(color: mark, width: max(2.5, g.tile * 0.07)),
                            ),
                          ),
                        ),
                      if (numbered)
                        Positioned(
                          left: 1,
                          bottom: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: _Bone.ink,
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              child: Text(
                                '${index + 1}',
                                style: TextStyle(
                                  fontSize: (g.tile * .24).clamp(8, 13),
                                  color: Colors.white,
                                  height: 1.15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
