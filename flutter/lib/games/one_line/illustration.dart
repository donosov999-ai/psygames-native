part of 'board.dart';

/// Colored paper facets sit behind the playable edges, with the same vertices.
enum _OneLineIllustration {
  kite(StencilMaterialPalette.kitePaperOnLight, StencilMaterialPalette.kitePaperOnDark),
  letter(StencilMaterialPalette.letterPaperOnLight, StencilMaterialPalette.letterPaperOnDark),
  fox(StencilMaterialPalette.foxPaperOnLight, StencilMaterialPalette.foxPaperOnDark),
  lighthouse(StencilMaterialPalette.lighthousePaperOnLight, StencilMaterialPalette.lighthousePaperOnDark),
  anchor(StencilMaterialPalette.anchorPaperOnLight, StencilMaterialPalette.anchorPaperOnDark),
  paperBoat(StencilMaterialPalette.paperBoatPaperOnLight, StencilMaterialPalette.paperBoatPaperOnDark),
  whale(StencilMaterialPalette.whalePaperOnLight, StencilMaterialPalette.whalePaperOnDark),
  cottage(StencilMaterialPalette.cottagePaperOnLight, StencilMaterialPalette.cottagePaperOnDark),
  star(StencilMaterialPalette.starPaperOnLight, StencilMaterialPalette.starPaperOnDark),
  hourglass(StencilMaterialPalette.hourglassPaperOnLight, StencilMaterialPalette.hourglassPaperOnDark),
  fish(StencilMaterialPalette.fishPaperOnLight, StencilMaterialPalette.fishPaperOnDark),
  tent(StencilMaterialPalette.tentPaperOnLight, StencilMaterialPalette.tentPaperOnDark),
  butterfly(StencilMaterialPalette.butterflyPaperOnLight, StencilMaterialPalette.butterflyPaperOnDark),
  snowflake(StencilMaterialPalette.snowflakePaperOnLight, StencilMaterialPalette.snowflakePaperOnDark),
  sailboat(StencilMaterialPalette.sailboatPaperOnLight, StencilMaterialPalette.sailboatPaperOnDark),
  shield(StencilMaterialPalette.shieldPaperOnLight, StencilMaterialPalette.shieldPaperOnDark),
  flower(StencilMaterialPalette.flowerPaperOnLight, StencilMaterialPalette.flowerPaperOnDark),
  owl(StencilMaterialPalette.owlPaperOnLight, StencilMaterialPalette.owlPaperOnDark),
  mushroom(StencilMaterialPalette.mushroomPaperOnLight, StencilMaterialPalette.mushroomPaperOnDark),
  balloon(StencilMaterialPalette.balloonPaperOnLight, StencilMaterialPalette.balloonPaperOnDark),
  rabbit(StencilMaterialPalette.rabbitPaperOnLight, StencilMaterialPalette.rabbitPaperOnDark),
  guitar(StencilMaterialPalette.guitarPaperOnLight, StencilMaterialPalette.guitarPaperOnDark),
  turtle(StencilMaterialPalette.turtlePaperOnLight, StencilMaterialPalette.turtlePaperOnDark),
  kettle(StencilMaterialPalette.kettlePaperOnLight, StencilMaterialPalette.kettlePaperOnDark),
  train(StencilMaterialPalette.trainPaperOnLight, StencilMaterialPalette.trainPaperOnDark);

  const _OneLineIllustration(this.lightInk, this.darkInk);

  final Color lightInk;
  final Color darkInk;

  static _OneLineIllustration? forLevel(String? id) => switch (id) {
    'one-line:authored:kite' => kite,
    'one-line:authored:envelope' => letter,
    'one-line:illustrated:fox' => fox,
    'one-line:illustrated:lighthouse' => lighthouse,
    'one-line:authored:anchor' => anchor,
    'one-line:illustrated:paper-boat' => paperBoat,
    'one-line:illustrated:whale' => whale,
    'one-line:authored:house-cross' => cottage,
    'one-line:authored:star-pent' => star,
    'one-line:authored:hourglass' => hourglass,
    'one-line:authored:fish' => fish,
    'one-line:authored:tent' => tent,
    'one-line:authored:butterfly' => butterfly,
    'one-line:authored:snowflake' => snowflake,
    'one-line:authored:boat' => sailboat,
    'one-line:authored:shield' => shield,
    'one-line:authored:flower' => flower,
    'one-line:stencil:owl' => owl,
    'one-line:stencil:mushroom' => mushroom,
    'one-line:stencil:balloon' => balloon,
    'one-line:stencil:rabbit' => rabbit,
    'one-line:stencil:guitar' => guitar,
    'one-line:stencil:turtle' => turtle,
    'one-line:stencil:kettle' => kettle,
    'one-line:stencil:train' => train,
    _ => null,
  };

  Color ink(ColorScheme scheme) =>
      scheme.brightness == Brightness.dark ? darkInk : lightInk;

  void paint(
    Canvas canvas,
    ColorScheme scheme,
    bool finished,
    Offset Function(int) vertex,
    Path Function(List<int>) outline,
    double dot,
  ) {
    final accent = ink(scheme);
    void facet(List<int> corners, double opacity, {Color? color}) {
      canvas.drawPath(
        outline(corners),
        Paint()..color = (color ?? accent).withValues(alpha: opacity),
      );
    }

    void eye(Offset center) {
      canvas.drawCircle(center, dot * .71, Paint()..color = scheme.surface);
      canvas.drawCircle(center, dot * .38, Paint()..color = scheme.onSurface);
    }

    final intensity = finished ? .23 : 0.0;
    switch (this) {
      case kite:
        facet([0, 1, 4], .16 + intensity);
        facet([0, 4, 2], .33 + intensity);
        facet([1, 4, 3], .28 + intensity);
        facet([4, 2, 3], .14 + intensity);
        final bottom = vertex(3);
        final tail = Path()
          ..moveTo(bottom.dx, bottom.dy)
          ..relativeQuadraticBezierTo(dot * 1.7, dot * .8, dot * .2, dot * 1.8)
          ..relativeQuadraticBezierTo(
            -dot * 1.2,
            dot * .8,
            dot * .8,
            dot * 1.9,
          );
        canvas.drawPath(
          tail,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = dot * .22
            ..color = accent.withValues(alpha: .35 + intensity),
        );
      case letter:
        facet([0, 1, 2, 3], .16 + intensity);
        facet([3, 4, 2], .32 + intensity);
        facet([0, 1, 4], .12 + intensity);
      case fox:
        facet([1, 2, 3, 0, 4, 5], .26 + intensity);
        facet([1, 2, 0, 5], .28 + intensity);
        facet([0, 3, 2], .10 + intensity);
        facet([0, 4, 5], .10 + intensity);
        final center = vertex(1);
        final nose = vertex(0);
        final eyeY = (center.dy + nose.dy) / 2;
        for (final direction in [-1, 1]) {
          canvas.drawCircle(
            Offset(center.dx + direction * dot * 1.6, eyeY),
            dot * .33,
            Paint()..color = scheme.onSurface.withValues(alpha: .72),
          );
        }
      case lighthouse:
        final light = vertex(4);
        final tower = Path()
          ..moveTo(light.dx - dot * 3.7, light.dy)
          ..lineTo(light.dx + dot * 3.7, light.dy)
          ..lineTo(vertex(3).dx, vertex(3).dy)
          ..lineTo(vertex(2).dx, vertex(2).dy)
          ..close();
        canvas.save();
        canvas.clipPath(tower);
        final paint = Paint()
          ..color = accent.withValues(alpha: .13 + intensity);
        canvas.drawPath(tower, paint);
        for (final fraction in [.24, .63]) {
          final y = light.dy + (vertex(1).dy - light.dy) * fraction;
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(light.dx, y),
              width: dot * 20,
              height: dot * 2,
            ),
            Paint()..color = accent.withValues(alpha: .32 + intensity),
          );
        }
        canvas.restore();
        facet([4, 5, 6], .45 + intensity, color: StencilMaterialPalette.paperDetail1);
        final beam = Path()
          ..moveTo(light.dx + dot * 2, light.dy - dot * 2)
          ..relativeLineTo(dot * 9, -dot * 4)
          ..relativeLineTo(0, dot * 6)
          ..close();
        canvas.drawPath(
          beam,
          Paint()
            ..color = StencilMaterialPalette.paperDetail2
                .withValues(alpha: .17 + intensity),
        );
      case anchor:
        facet([3, 4, 2], .26 + intensity);
        final loop = vertex(0) - Offset(0, dot * 1.4);
        canvas.drawCircle(
          loop,
          dot * 1.25,
          Paint()..color = accent.withValues(alpha: .30 + intensity),
        );
        canvas.drawCircle(loop, dot * .65, Paint()..color = scheme.surface);
      case paperBoat:
        facet([1, 2, 3, 5], .18 + intensity);
        facet([1, 2, 3], .30 + intensity);
        facet([0, 4, 6], .35 + intensity);
        facet([0, 5, 3, 2, 4], .12 + intensity);
      case whale:
        facet([0, 1, 5, 2], .34 + intensity);
        facet([0, 3, 6, 4], .29 + intensity);
        facet([3, 4, 6], .12 + intensity);
        final forehead = vertex(1);
        final fountain = Path()
          ..moveTo(forehead.dx + dot * 1.2, forehead.dy - dot * 1.4)
          ..relativeQuadraticBezierTo(0, -dot * 3.8, -dot * 2.5, -dot * 4.0)
          ..moveTo(forehead.dx + dot * 1.2, forehead.dy - dot * 1.4)
          ..relativeQuadraticBezierTo(
            dot * .5,
            -dot * 4.2,
            dot * 3.1,
            -dot * 4.5,
          );
        canvas.drawPath(
          fountain,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = dot * .25
            ..color = accent.withValues(alpha: .48 + intensity),
        );
        eye(Offset.lerp(vertex(5), vertex(2), .20)! - Offset(dot * 1.7, 0));
      case cottage:
        facet([3, 4, 2], .39 + intensity);
        facet([0, 1, 2, 3], .13 + intensity);
        final wall = Offset.lerp(vertex(0), vertex(2), .5)!;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: wall + Offset(0, dot * 2.7),
              width: dot * 1.9,
              height: dot * 2.7,
            ),
            Radius.circular(dot * .3),
          ),
          Paint()..color = accent.withValues(alpha: .38 + intensity),
        );
      case star:
        facet([0, 2, 4, 1, 3], .26 + intensity, color: StencilMaterialPalette.paperDetail3);
      case hourglass:
        facet([0, 1, 4], .17 + intensity);
        facet([2, 3, 4], .28 + intensity);
        final sand = Offset.lerp(vertex(2), vertex(3), .5)!;
        canvas.drawOval(
          Rect.fromCenter(
            center: sand - Offset(0, dot),
            width: dot * 8,
            height: dot * .8,
          ),
          Paint()..color = accent.withValues(alpha: .41 + intensity),
        );
      case fish:
        facet([0, 1, 2], .33 + intensity);
        facet([1, 3, 5, 4, 2], .19 + intensity);
        eye(
          Offset.lerp(vertex(3), vertex(5), .35)! +
              Offset(-dot * .5, dot * 1.2),
        );
      case tent:
        facet([0, 1, 2], .17 + intensity);
        facet([3, 4, 5], .28 + intensity);
        facet([1, 3, 5], .13 + intensity);
      case butterfly:
        final body = vertex(0);
        final antennae = Path();
        for (final side in [-1, 1]) {
          antennae
            ..moveTo(body.dx + side * dot * .5, body.dy - dot * .7)
            ..relativeQuadraticBezierTo(
              side * dot * .3,
              -dot * 3.1,
              side * dot * 2.0,
              -dot * 3.7,
            );
          final upperTip = vertex(side < 0 ? 1 : 3);
          final lowerTip = vertex(side < 0 ? 2 : 4);
          final wing = Path()
            ..moveTo(body.dx, body.dy)
            ..quadraticBezierTo(
              upperTip.dx,
              upperTip.dy - dot * 5,
              upperTip.dx,
              upperTip.dy,
            )
            ..quadraticBezierTo(
              upperTip.dx + side * dot * 2.8,
              body.dy,
              lowerTip.dx,
              lowerTip.dy,
            )
            ..quadraticBezierTo(
              lowerTip.dx,
              lowerTip.dy + dot * 2.6,
              body.dx,
              body.dy,
            )
            ..close();
          canvas.drawPath(
            wing,
            Paint()..color = accent.withValues(alpha: .16 + intensity),
          );
        }
        canvas.drawPath(
          antennae,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = dot * .22
            ..color = accent.withValues(alpha: .62),
        );
        facet([0, 1, 2], .25 + intensity);
        facet([0, 3, 4], .33 + intensity);
        facet([0, 5, 3], .16 + intensity);
        facet([0, 6, 4], .16 + intensity);
      case snowflake:
        facet([0, 1, 2], .29 + intensity);
        facet([0, 3, 4], .20 + intensity);
        facet([0, 4, 5], .29 + intensity);
        facet([0, 6, 1], .20 + intensity);
      case sailboat:
        facet([0, 1, 3, 2], .30 + intensity);
        facet([4, 5, 1], .24 + intensity);
        facet([4, 5, 6], .23 + intensity);
      case shield:
        facet([0, 1, 3, 5, 4, 2], .19 + intensity);
        facet([0, 2, 6, 4, 5], .14 + intensity);
      case flower:
        final center = vertex(0);
        for (var i = 1; i <= 6; i++) {
          final tip = vertex(i);
          final delta = tip - center;
          final across =
              Offset(-delta.dy, delta.dx) / delta.distance * (dot * 2.2);
          final petal = Path()
            ..moveTo(center.dx, center.dy)
            ..quadraticBezierTo(
              tip.dx + across.dx,
              tip.dy + across.dy,
              tip.dx + delta.dx * .1,
              tip.dy + delta.dy * .1,
            )
            ..quadraticBezierTo(
              tip.dx - across.dx,
              tip.dy - across.dy,
              center.dx,
              center.dy,
            );
          canvas.drawPath(
            petal,
            Paint()..color = accent.withValues(alpha: .23 + intensity),
          );
        }
        canvas.drawCircle(
          center,
          dot * 1.85,
          Paint()
            ..color = StencilMaterialPalette.paperDetail4
                .withValues(alpha: .47 + intensity),
        );
        facet([0, 1, 6], .24 + intensity);
        facet([0, 2, 3], .32 + intensity);
        facet([0, 4, 5], .32 + intensity);
        facet([0, 5, 6], .17 + intensity);
      case owl:
        facet([0, 1, 2, 3, 4, 5], .32 + intensity);
        facet([1, 2, 3, 6], .20 + intensity);
        final beak = vertex(6) + Offset(0, dot * 1.2);
        for (final side in [-1, 1]) {
          final center = beak + Offset(side * dot * 2.6, -dot * 3.1);
          canvas.drawCircle(
            center,
            dot * 1.8,
            Paint()..color = StencilMaterialPalette.paperDetail5,
          );
          canvas.drawCircle(
            center,
            dot * .72,
            Paint()..color = StencilMaterialPalette.paperDetail6,
          );
        }
        canvas.drawPath(
          Path()
            ..moveTo(beak.dx - dot * .65, beak.dy - dot * .4)
            ..relativeLineTo(dot * 1.3, 0)
            ..relativeLineTo(-dot * .65, dot)
            ..close(),
          Paint()..color = StencilMaterialPalette.paperDetail7,
        );
      case mushroom:
        facet([0, 1, 2, 3, 6], .56 + intensity);
        facet([3, 4, 5, 6], .40 + intensity, color: StencilMaterialPalette.paperDetail8);
        final cap = Offset.lerp(vertex(1), vertex(6), .48)!;
        for (final (x, y, radius) in [
          (-1.7, 0.0, .78),
          (1.2, -.4, .62),
          (3.0, 1.1, .45),
        ]) {
          canvas.drawCircle(
            cap + Offset(dot * x, dot * y),
            dot * radius,
            Paint()..color = StencilMaterialPalette.paperDetail9,
          );
        }
      case balloon:
        facet([0, 1, 2, 3], .47 + intensity);
        facet([4, 5, 6, 7, 8], .40 + intensity, color: StencilMaterialPalette.paperDetail10);
        final middle = Offset.lerp(vertex(0), vertex(2), .48)!;
        canvas.drawOval(
          Rect.fromCenter(
            center: middle,
            width: dot * 5,
            height: (vertex(2).dy - vertex(0).dy) * .79,
          ),
          Paint()..color = StencilMaterialPalette.paperDetail11,
        );
      case rabbit:
        facet([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10], .37 + intensity);
        facet([0, 1, 7, 8, 9, 10], .13 + intensity);
        eye(
          Offset.lerp(vertex(5), vertex(6), .45)! + Offset(-dot * .5, dot * .9),
        );
        final tail =
            Offset.lerp(vertex(0), vertex(10), .55)! + Offset(dot * .8, 0);
        canvas.drawCircle(
          tail,
          dot * .87,
          Paint()..color = StencilMaterialPalette.paperDetail12,
        );
      case guitar:
        facet([0, 1, 2, 3, 4, 5, 6, 7, 8, 10], .43 + intensity);
        final hole = vertex(9);
        canvas.drawCircle(
          hole,
          dot * 1.55,
          Paint()..color = StencilMaterialPalette.paperDetail13,
        );
        final head = Offset.lerp(vertex(0), vertex(1), .52)!;
        final bridge = Offset.lerp(vertex(5), vertex(9), .37)!;
        for (final string in [-1, 0, 1]) {
          final offset = Offset(dot * string * .26, 0);
          canvas.drawLine(
            head + offset,
            bridge + offset,
            Paint()
              ..color = StencilMaterialPalette.paperDetail14
              ..strokeWidth = dot * .14,
          );
        }
      case turtle:
        facet([0, 1, 2, 3, 4, 5, 6, 7, 8, 9], .31 + intensity);
        facet([1, 2, 10], .35 + intensity);
        facet([1, 10, 2, 5, 7, 9], .12 + intensity);
        eye(Offset.lerp(vertex(3), vertex(4), .57)! + Offset(0, dot));
      case kettle:
        facet([0, 1, 4, 5, 6, 7, 8], .40 + intensity);
        facet([2, 11, 3], .46 + intensity);
        facet([4, 9, 10, 5], .14 + intensity);
        final gleam = Offset.lerp(vertex(1), vertex(5), .36)!;
        canvas.drawOval(
          Rect.fromCenter(center: gleam, width: dot * 4.8, height: dot * 1.15),
          Paint()..color = StencilMaterialPalette.paperDetail15,
        );
      case train:
        facet([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11], .47 + intensity);
        facet([2, 3, 4, 5], .25 + intensity);
        facet([10, 11, 12], .35 + intensity, color: StencilMaterialPalette.paperDetail16);
        facet([8, 13, 14], .35 + intensity, color: StencilMaterialPalette.paperDetail17);
        final window = Offset.lerp(vertex(3), vertex(5), .5)!;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: window, width: dot * 3, height: dot * 2),
            Radius.circular(dot * .3),
          ),
          Paint()..color = StencilMaterialPalette.paperDetail18,
        );
    }
  }
}
