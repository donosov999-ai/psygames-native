import 'package:flutter/material.dart';

/// ГАЙКИ НА БОЛТЕ — посадка и порядок наложения.
///
/// 📍 Денис 24.12.2026: «гайки криво ложатся на шуруп, просвечивают». Было три
/// причины: нижние гайки рисовались ПОВЕРХ верхних, и в отверстии виднелась
/// соседка; болт целиком лежал ПОЗАДИ гаек, а не проходил сквозь отверстие;
/// картинки разной высоты вписывались по высоте, и красная выходила уже зелёной.
///
/// Гайка снята СВЕРХУ. Поэтому верхняя закрывает нижнюю (рисуем снизу вверх),
/// а болт после верхней гайки рисуется ещё раз — только та часть, что торчит из
/// её отверстия: ближний край отверстия обязан болт закрывать.
///
/// Все доли сняты с картинок `assets/nuts/`, а не подобраны.
class NutRodGeometry {
  const NutRodGeometry._({
    required this.nutW,
    required this.nutH,
    required this.step,
    required this.base,
    required this.boltW,
    required this.headH,
    required this.tip,
  });

  /// [columnW] и [columnH] — место под столб, [cap] — самый высокий стержень.
  factory NutRodGeometry.fit(double columnW, double columnH, int cap) {
    // Высота полного стержня в долях ширины гайки.
    final perWidth = (1 + (cap - 1) * stepOfNut + tipOfNut - headSink) / aspect + headOfWidth;
    final byHeight = columnH / perWidth;
    final w = columnW < byHeight ? columnW : byHeight;
    final h = w / aspect;
    return NutRodGeometry._(
      nutW: w,
      nutH: h,
      step: h * stepOfNut,
      base: w * headOfWidth - h * headSink,
      boltW: w * shaftOfWidth / shaftInFrame,
      headH: w * headOfWidth,
      tip: h * tipOfNut,
    );
  }

  static const double aspect = 252 / 226;

  /// Толщина гайки: от передней кромки верхней грани до нижней. Шаг столба равен
  /// ей, иначе гайки либо висят с просветом, либо врастают друг в друга.
  static const double stepOfNut = 0.36;

  /// Отверстие в верхней грани (эллипс), доли картинки.
  static const double holeCx = 0.494;
  static const double holeCy = 0.32;
  static const double holeRy = 0.16;

  /// Стержень почти во всё отверстие: гайка накручена, а не надета.
  static const double shaftOfWidth = 0.47;

  /// Болт на картинке: стержень занимает 0,523 её ширины, верхние 0,49 — чистая
  /// резьба, нижние 0,085 — головка.
  static const double shaftInFrame = 0.523;
  static const double threadPart = 0.49;
  static const double headPart = 0.085;
  static const double headOfWidth = shaftOfWidth / shaftInFrame * headPart * 640 / 130;

  /// Насколько нижняя гайка заходит на головку и сколько резьбы видно над полной.
  static const double headSink = 0.20;
  static const double tipOfNut = 0.16;

  final double nutW;
  final double nutH;
  final double step;
  final double base;
  final double boltW;
  final double headH;
  final double tip;

  double nutBottom(int k) => base + k * step;

  /// Болт кончается сразу над последней возможной гайкой: полный стержень обязан
  /// быть ВИДЕН полным (отчёт 17.09.2026, задача 67f58742).
  double boltHeight(int own) => nutBottom(own - 1) + nutH + tip;
}

/// Серый скрытого слоя — один на воду, шары и гайки.
const Color hiddenPieceColor = Color(0xFF6B7280);

/// Камень на дне: место занято навсегда.
const Color stoneColor = Color(0xFF4A4E54);

/// Знак цвета на порции — один на три игры.
TextStyle pieceMarkStyle(double size) => TextStyle(
      fontSize: size,
      color: Colors.white,
      fontWeight: FontWeight.w700,
      shadows: const [Shadow(color: Color(0x99000000), blurRadius: 2)],
    );

class NutRod extends StatelessWidget {
  const NutRod({super.key, required this.geometry, required this.own, required this.nuts, this.stones = 0});

  final NutRodGeometry geometry;

  /// Вместимость этого стержня.
  final int own;

  /// Занятые навсегда нижние места: тёмные гайки без знака, свои ложатся на них.
  final int stones;

  /// Снизу вверх. `asset == null` — цвет скрыт.
  final List<({String? asset, String mark})> nuts;

  @override
  Widget build(BuildContext context) {
    final g = geometry;
    final boltH = g.boltHeight(own);
    final bolt = _Bolt(geometry: g, height: boltH);
    return SizedBox(
      width: g.nutW,
      height: boltH,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: bolt),
          for (var k = 0; k < stones; k += 1)
            Positioned(
              key: ValueKey('nut-stone-$k'),
              left: 0,
              bottom: g.nutBottom(k),
              width: g.nutW,
              height: g.nutH,
              child: const NutPiece(asset: null, mark: '', tint: stoneColor),
            ),
          for (var k = 0; k < nuts.length; k += 1)
            Positioned(
              key: ValueKey('nut-$k'),
              left: 0,
              bottom: g.nutBottom(stones + k),
              width: g.nutW,
              height: g.nutH,
              child: NutPiece(asset: nuts[k].asset, mark: nuts[k].mark),
            ),
          if (stones + nuts.length > 0)
            Positioned.fill(
              key: const ValueKey('bolt-front'),
              child: NutBoltFront(
                geometry: g,
                height: boltH,
                nutTop: boltH - g.nutBottom(stones + nuts.length - 1) - g.nutH,
              ),
            ),
        ],
      ),
    );
  }
}

/// Shows the thread through the top nut while its front rim covers the stem.
class NutBoltFront extends StatelessWidget {
  const NutBoltFront({
    super.key,
    required this.geometry,
    required this.height,
    required this.nutTop,
  });

  final NutRodGeometry geometry;
  final double height;
  final double nutTop;

  @override
  Widget build(BuildContext context) => ClipPath(
        clipper: _AboveHole(geometry, nutTop),
        child: _Bolt(geometry: geometry, height: height),
      );
}

class NutPiece extends StatelessWidget {
  const NutPiece({super.key, required this.asset, required this.mark, this.tint = hiddenPieceColor});

  final String? asset;
  final String mark;

  /// Цвет гайки без своей картинки.
  final Color tint;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => Stack(
          children: [
            Positioned.fill(
              // `fill`: картинки цветов разной высоты (225–236), а гайки на
              // болте обязаны быть одного размера.
              child: Image.asset(
                asset ?? 'assets/nuts/nut-white.webp',
                fit: BoxFit.fill,
                color: asset == null ? tint : null,
                colorBlendMode: asset == null ? BlendMode.modulate : null,
              ),
            ),
            // Знак — на передней грани: она видна у каждой гайки столба.
            Positioned(
              left: 0,
              right: 0,
              top: c.maxHeight * 0.66,
              height: c.maxHeight * 0.31,
              child: Center(
                child: Text(
                  mark,
                  textScaler: TextScaler.noScaling,
                  style: pieceMarkStyle((c.maxHeight * 0.22).clamp(9, 18)),
                ),
              ),
            ),
          ],
        ),
      );
}

/// Болт из двух кусков одной картинки: резьба тянется под вместимость, головка
/// остаётся своей пропорции.
class _Bolt extends StatelessWidget {
  const _Bolt({required this.geometry, required this.height});

  final NutRodGeometry geometry;
  final double height;

  @override
  Widget build(BuildContext context) {
    final g = geometry;
    final left = g.nutW * NutRodGeometry.holeCx - g.boltW / 2;
    Widget part(Alignment side, double share, double h) => ClipRect(
          child: OverflowBox(
            alignment: side,
            minHeight: h / share,
            maxHeight: h / share,
            child: Image.asset('assets/nuts/bolt.webp', width: g.boltW, height: h / share, fit: BoxFit.fill),
          ),
        );
    // Стык спрятан: резьба заходит за головку.
    final shaftH = height - g.headH * 0.9;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: left,
          top: 0,
          width: g.boltW,
          height: shaftH,
          child: part(Alignment.topCenter, NutRodGeometry.threadPart, shaftH),
        ),
        Positioned(
          left: left,
          bottom: 0,
          width: g.boltW,
          height: g.headH,
          child: part(Alignment.bottomCenter, NutRodGeometry.headPart, g.headH),
        ),
      ],
    );
  }
}

/// Всё, что выше отверстия верхней гайки, плюс само отверстие до ближнего края.
class _AboveHole extends CustomClipper<Path> {
  const _AboveHole(this.g, this.nutTop);

  final NutRodGeometry g;
  final double nutTop;

  @override
  Path getClip(Size size) {
    final cx = g.nutW * NutRodGeometry.holeCx;
    final rx = g.nutW * NutRodGeometry.shaftOfWidth / 2 + 0.5;
    final cy = nutTop + g.nutH * NutRodGeometry.holeCy;
    final ry = g.nutH * NutRodGeometry.holeRy;
    return Path()
      ..addRect(Rect.fromLTRB(cx - rx, 0, cx + rx, cy))
      ..addOval(Rect.fromLTRB(cx - rx, cy - ry, cx + rx, cy + ry));
  }

  @override
  bool shouldReclip(_AboveHole old) => old.nutTop != nutTop || old.g.nutW != g.nutW;
}
