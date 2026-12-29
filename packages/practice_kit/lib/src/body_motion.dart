import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'practices.dart';

/// Наборы, у которых вместо фигуры из палочек — светящееся тело в движении.
const bodyMotionSets = {'mobility', 'relaxation', 'isometrics', 'feldenkrais'};

/// Координаты тела: доли ШИРИНЫ исходника `body-master-v1.webp` (2:3), поэтому
/// x идёт от 0 до 1, а y — от 0 до 1,5. Точки сняты с самого рисунка.
///
/// Тело стоит лицом к человеку и работает как зеркало: «левая стопа» — слева
/// на экране.
const _neck = Offset(.5, .235), _chest = Offset(.5, .41);
const _navel = Offset(.5, .6), _pelvis = Offset(.5, .72);
const _shoulders = [Offset(.335, .3), Offset(.665, .3)];
const _wrists = [Offset(.168, .73), Offset(.832, .73)];
const _palms = [Offset(.13, .79), Offset(.87, .79)];
const _knees = [Offset(.4, 1.04), Offset(.6, 1.04)];
const _thighs = [Offset(.4, .85), Offset(.6, .85)];
const _shins = [Offset(.39, 1.2), Offset(.61, 1.2)];
const _ankles = [Offset(.38, 1.36), Offset(.62, 1.36)];
const _feet = [Offset(.36, 1.43), Offset(.64, 1.43)];
const _head = Offset(.5, .115);

enum BodyMove {
  none,
  breathe,
  shoulderRolls,
  shrug,
  shouldersBack,
  headTilt,
  headTurn,
  torsoTurn,
  handsClose,
  handsCircle,
  handsShake,
  footCircleLeft,
  footCircleRight,
  feetFlex,
}

enum BodyHint {
  none,
  shoulderCircles,
  shouldersUp,
  shouldersOut,
  tilt,
  turn,
  turnLeft,
  turnRight,
  handCircles,
  inward,
  footLeft,
  footRight,
  feetUpDown,
  feetDown,
}

/// Что показать на шаге: какая часть тела в кадре, что светится и как движется.
class BodyScene {
  const BodyScene(
    this.center,
    this.side, {
    this.zones = const [],
    this.move = BodyMove.none,
    this.hint = BodyHint.none,
    this.effort = false,
    this.amount = 1,
    this.hands = false,
  });

  /// Центр и сторона квадрата кадра.
  final Offset center;
  final double side;

  /// Что светится в полную силу; остальное тело приглушено. Пусто — всё тело.
  final List<(Offset, double)> zones;
  final BodyMove move;
  final BodyHint hint;

  /// «Напрячь, подержать, отпустить» вместо качания туда-обратно.
  final bool effort;
  final double amount;

  /// Две кисти крупно, половина кадра на каждую.
  final bool hands;
}

const _upper = Offset(.5, .27), _legs = Offset(.5, 1.27);
List<(Offset, double)> _spots(List<Offset> points, double r) => [
  for (final p in points) (p, r),
];

BodyScene bodyScene(String program, String step) {
  final shoulders = _spots(_shoulders, .17);
  final palms = _spots(_palms, .16);
  final feet = _spots(_feet, .15);
  const whole = BodyScene(Offset(.5, .75), 1.6, move: BodyMove.breathe);
  switch ('$program/$step') {
    case 'neck-shoulders/shoulder-rolls':
      return BodyScene(
        _upper,
        .68,
        zones: shoulders,
        move: BodyMove.shoulderRolls,
        hint: BodyHint.shoulderCircles,
      );
    case 'neck-shoulders/side':
      return const BodyScene(
        _upper,
        .68,
        zones: [(_neck, .13), (_head, .17)],
        move: BodyMove.headTilt,
        hint: BodyHint.tilt,
      );
    case 'neck-shoulders/turn':
      return const BodyScene(
        _upper,
        .68,
        zones: [(_neck, .13), (_head, .17)],
        move: BodyMove.headTurn,
        hint: BodyHint.turn,
      );
    case 'neck-shoulders/release':
      return const BodyScene(_upper, .68, move: BodyMove.breathe);
    case 'thoracic-chair/open':
      return const BodyScene(
        Offset(.5, .4),
        .86,
        zones: [(_chest, .27)],
        move: BodyMove.shouldersBack,
        hint: BodyHint.shouldersOut,
      );
    case 'thoracic-chair/rotate-left':
    case 'thoracic-chair/rotate-right':
      final left = step == 'rotate-left';
      return BodyScene(
        const Offset(.5, .4),
        .86,
        zones: const [(_chest, .27)],
        move: BodyMove.torsoTurn,
        hint: left ? BodyHint.turnLeft : BodyHint.turnRight,
        amount: left ? -1 : 1,
      );
    case 'thoracic-chair/neutral':
      return const BodyScene(Offset(.5, .4), .86, move: BodyMove.breathe);
    case 'ankle-seated/circles-left':
      return BodyScene(
        _legs,
        .52,
        zones: [(_feet[0], .16)],
        move: BodyMove.footCircleLeft,
        hint: BodyHint.footLeft,
      );
    case 'ankle-seated/circles-right':
      return BodyScene(
        _legs,
        .52,
        zones: [(_feet[1], .16)],
        move: BodyMove.footCircleRight,
        hint: BodyHint.footRight,
      );
    case 'ankle-seated/flex':
      return BodyScene(
        _legs,
        .52,
        zones: feet,
        move: BodyMove.feetFlex,
        hint: BodyHint.feetUpDown,
      );
    case 'ankle-seated/rest':
      return const BodyScene(_legs, .52);
    case 'wrists-desk/open-close':
      return BodyScene(
        _palms[0],
        .42,
        zones: palms,
        move: BodyMove.handsClose,
        hands: true,
      );
    case 'wrists-desk/circles':
      return BodyScene(
        _palms[0],
        .42,
        zones: palms,
        move: BodyMove.handsCircle,
        hint: BodyHint.handCircles,
        hands: true,
      );
    case 'wrists-desk/shake':
      return BodyScene(
        _palms[0],
        .42,
        zones: palms,
        move: BodyMove.handsShake,
        hands: true,
      );
    case 'pmr-groups/hands':
      return BodyScene(
        _palms[0],
        .42,
        zones: palms,
        move: BodyMove.handsClose,
        effort: true,
        hands: true,
      );
    case 'pmr-groups/shoulders':
      return BodyScene(
        _upper,
        .68,
        zones: shoulders,
        move: BodyMove.shrug,
        hint: BodyHint.shouldersUp,
        effort: true,
      );
    case 'pmr-groups/face':
      return const BodyScene(
        Offset(.5, .16),
        .42,
        zones: [(_head, .13)],
        effort: true,
      );
    case 'pmr-groups/abdomen':
      return const BodyScene(
        Offset(.5, .55),
        .62,
        zones: [(_navel, .16)],
        effort: true,
      );
    case 'pmr-groups/legs':
      return BodyScene(
        const Offset(.5, 1.08),
        .92,
        zones: [
          ..._spots(_thighs, .16),
          ..._spots(_knees, .13),
          ..._spots(_shins, .13),
        ],
        effort: true,
      );
    case 'body-scan-short/feet':
      return BodyScene(_legs, .52, zones: feet);
    case 'body-scan-short/legs':
      return BodyScene(
        const Offset(.5, 1.08),
        .92,
        zones: [
          ..._spots(_thighs, .16),
          ..._spots(_knees, .13),
          ..._spots(_shins, .13),
        ],
      );
    case 'body-scan-short/torso':
      return const BodyScene(
        Offset(.5, .5),
        .8,
        zones: [(_chest, .22), (_navel, .2)],
        move: BodyMove.breathe,
      );
    case 'body-scan-short/face':
      return const BodyScene(Offset(.5, .16), .42, zones: [(_head, .13)]);
    case 'autogenic-short/weight':
      return BodyScene(
        whole.center,
        whole.side,
        zones: [
          ...palms,
          ..._spots(const [Offset(.27, .55), Offset(.73, .55)], .14),
          ..._spots(_thighs, .15),
          ..._spots(_shins, .15),
          ...feet,
        ],
      );
    case 'autogenic-short/warmth':
      return BodyScene(_palms[0], .42, zones: palms, hands: true);
    case 'autogenic-short/breath':
      return const BodyScene(
        Offset(.5, .5),
        .8,
        zones: [(_chest, .24), (_navel, .16)],
        move: BodyMove.breathe,
      );
    case 'autogenic-short/return':
      return BodyScene(
        _palms[0],
        .42,
        zones: palms,
        move: BodyMove.handsClose,
        amount: .5,
        hands: true,
      );
    case 'glute-seated/squeeze':
      return const BodyScene(
        Offset(.5, .74),
        .66,
        zones: [(_pelvis, .17)],
        hint: BodyHint.inward,
        effort: true,
      );
    case 'glute-seated/release':
      return const BodyScene(Offset(.5, .74), .66);
    case 'general-gentle/palms':
      return BodyScene(
        _palms[0],
        .42,
        zones: palms,
        hint: BodyHint.inward,
        effort: true,
        hands: true,
      );
    case 'general-gentle/feet':
      return BodyScene(
        _legs,
        .52,
        zones: feet,
        hint: BodyHint.feetDown,
        effort: true,
      );
    case 'seated-observation/settle':
    case 'seated-observation/compare':
      return const BodyScene(Offset(.5, .4), .86, move: BodyMove.breathe);
    case 'seated-observation/small-turn':
      return const BodyScene(
        _upper,
        .68,
        zones: [(_neck, .13), (_head, .17)],
        move: BodyMove.headTurn,
        hint: BodyHint.turnLeft,
        amount: -.6,
      );
    case 'seated-observation/shoulder-follow':
      return const BodyScene(
        Offset(.5, .4),
        .86,
        zones: [(_neck, .2), (_chest, .26)],
        move: BodyMove.torsoTurn,
        hint: BodyHint.turnLeft,
        amount: -.6,
      );
    case 'seated-observation/other-side':
      return const BodyScene(
        _upper,
        .68,
        zones: [(_neck, .13), (_head, .17)],
        move: BodyMove.headTurn,
        hint: BodyHint.turnRight,
        amount: .6,
      );
    default:
      // «Отдых», «Всё тело», «Наблюдение»: спокойная фигура целиком.
      return whole;
  }
}

double _smooth(double from, double to, double x) {
  final t = ((x - from) / (to - from)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// Куда уходит точка тела [p] в момент [progress] шага длиной [durationMs].
Offset moveBody(Offset p, BodyScene scene, double progress, int durationMs) {
  final x = p.dx, y = p.dy, k = scene.amount;
  final right = x >= .5, i = right ? 1 : 0, out = right ? 1.0 : -1.0;
  // Плавный вход и выход: шаг начинается и кончается в покое.
  final ease = _smooth(0, .12, progress) * (1 - _smooth(.88, 1, progress));
  // Целое число качаний за шаг, одно — около пяти секунд.
  final turns = math.max(1, (durationMs / 5000).round());
  final a = 2 * math.pi * turns * progress;
  // 0 → 1 → 0: движение в одну сторону с возвратом.
  final there = (1 - math.cos(a)) / 2;
  final effort = bodyEffort(progress);
  switch (scene.move) {
    case BodyMove.none:
      return p;
    case BodyMove.breathe:
      final w = _smooth(.24, .36, y) * (1 - _smooth(.5, .68, y));
      return Offset(
        .5 + (x - .5) * (1 + .035 * there * w),
        y - .006 * there * w,
      );
    case BodyMove.shoulderRolls:
      final w = _shoulderWeight(x, y) * ease;
      return p + Offset(-out * math.sin(a) * .018, -math.cos(a) * .036) * w;
    case BodyMove.shrug:
      return p + Offset(-out * .008, -.045) * (_shoulderWeight(x, y) * effort);
    case BodyMove.shouldersBack:
      final w = _smooth(.22, .32, y) * (1 - _smooth(.5, .72, y));
      return Offset(
        .5 + (x - .5) * (1 + .11 * there * w),
        y - .014 * there * w,
      );
    case BodyMove.headTilt:
      final angle = .3 * k * math.sin(a) * (1 - _smooth(.17, .27, y));
      return _rotate(p, _neck, angle);
    case BodyMove.headTurn:
      final w = 1 - _smooth(.19, .25, y);
      // Лицо скользит по голове, а её край на месте: ширина — по высоте овала.
      final oval = 1 - math.pow((y - .108) / .1, 2);
      final half = math.max(.02, .07 * math.sqrt(math.max(0, oval)));
      final n = ((x - .5) / half).clamp(-1.0, 1.0);
      // Туда-обратно в обе стороны; малый поворот — в одну.
      final s = k.abs() < 1 ? k * there * 1.4 : math.sin(a);
      return p + Offset(s * w * (0.44 * half * (1 - n * n) + .006), 0);
    case BodyMove.torsoTurn:
      final w = 1 - _smooth(.5, .76, y);
      final angle = .62 * k * there * w;
      final n = ((x - .5) / .26).clamp(-1.0, 1.0);
      final depth = .13 * math.sqrt(math.max(0, 1 - n * n));
      return Offset(
        .5 + (x - .5) * math.cos(angle) + depth * math.sin(angle),
        y,
      );
    case BodyMove.handsClose:
      if ((x - .5).abs() < .25 || y < .7) return p;
      final c = (scene.effort ? effort : there) * k;
      // Вдоль кисти укорачиваются пальцы, поперёк прижимается большой палец.
      final along = Offset(out * .44, .9), across = Offset(.9, -out * .44);
      final d = p - (_palms[i] + const Offset(0, .004));
      var l = d.dx * along.dx + d.dy * along.dy;
      var q = d.dx * across.dx + d.dy * across.dy;
      if (l > 0) l *= 1 - .6 * c;
      if (q.abs() > .034) {
        q = q.sign * (.034 + (q.abs() - .034) * (1 - .55 * c));
      }
      return p - d + along * l + across * q;
    case BodyMove.handsCircle:
      final w = _smooth(.7, .77, y) * ease;
      final turned = _rotate(p, _wrists[i], -out * .34 * math.sin(a) * w);
      final flat = 1 - .3 * w * (1 - math.cos(a)) / 2;
      return Offset(
        turned.dx,
        _wrists[i].dy + (turned.dy - _wrists[i].dy) * (y > .73 ? flat : 1),
      );
    case BodyMove.handsShake:
      final fast = math.sin(2 * math.pi * 1.6 * durationMs / 1000 * progress);
      return _rotate(
        p,
        _wrists[i],
        out * .24 * fast * _smooth(.7, .77, y) * ease,
      );
    case BodyMove.footCircleLeft:
    case BodyMove.footCircleRight:
      if (right != (scene.move == BodyMove.footCircleRight)) return p;
      final w = _smooth(1.33, 1.41, y) * ease;
      final turned = _rotate(p, _ankles[i], out * .3 * math.sin(a) * w);
      final flat = 1 - .3 * w * (1 - math.cos(a)) / 2;
      return Offset(
        turned.dx,
        _ankles[i].dy + (turned.dy - _ankles[i].dy) * (y > 1.36 ? flat : 1),
      );
    case BodyMove.feetFlex:
      return y < 1.36 ? p : Offset(x, 1.36 + (y - 1.36) * (1 - .45 * there));
  }
}

/// Усилие шага: плавно набрать, подержать, полностью отпустить.
double bodyEffort(double progress) =>
    _smooth(.04, .22, progress) * (1 - _smooth(.55, .75, progress));

double _shoulderWeight(double x, double y) =>
    _smooth(.05, .16, (x - .5).abs()) *
    _smooth(.2, .28, y) *
    (1 - _smooth(.42, .8, y));

Offset _rotate(Offset p, Offset around, double angle) {
  final d = p - around, c = math.cos(angle), s = math.sin(angle);
  return around + Offset(d.dx * c - d.dy * s, d.dx * s + d.dy * c);
}

/// Светящееся тело, которое само показывает движение шага.
class BodyMotionVisual extends StatefulWidget {
  const BodyMotionVisual({
    super.key,
    required this.cue,
    this.durationMs = 10000,
  });
  final Json cue;
  final int durationMs;

  @override
  State<BodyMotionVisual> createState() => _BodyMotionVisualState();
}

class _BodyMotionVisualState extends State<BodyMotionVisual> {
  static const _asset = AssetImage(
    'packages/practice_kit/assets/cosmic-body/body-master-v1.webp',
  );
  ImageStream? _stream;
  ImageInfo? _info;
  late final _listener = ImageStreamListener((info, _) {
    if (!mounted) return info.dispose();
    setState(() {
      _info?.dispose();
      _info = info;
    });
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = _asset.resolve(createLocalImageConfiguration(context));
    if (next.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = next..addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _info?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: BodyMotionPainter(
      image: _info?.image,
      scene: bodyScene('${widget.cue['programId']}', '${widget.cue['stepId']}'),
      progress: (widget.cue['progress'] as num).toDouble().clamp(0.0, 1.0),
      durationMs: widget.durationMs,
      still: MediaQuery.maybeOf(context)?.disableAnimations ?? false,
    ),
  );
}

class BodyMotionPainter extends CustomPainter {
  const BodyMotionPainter({
    required this.image,
    required this.scene,
    required this.progress,
    required this.durationMs,
    this.still = false,
  });
  final ui.Image? image;
  final BodyScene scene;
  final double progress;
  final int durationMs;

  /// В системе включено «уменьшить движение»: тело стоит, остаются стрелки.
  final bool still;

  static const _columns = 40, _rows = 60;

  Offset _move(Offset p) =>
      still ? p : moveBody(p, scene, progress, durationMs);

  @override
  void paint(Canvas canvas, Size size) {
    final image = this.image;
    if (image == null || size.isEmpty) return;
    final side = math.min(size.width, size.height);
    final box = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: side,
      height: side,
    );
    if (!scene.hands) {
      _body(canvas, image, box, scene.center, side / scene.side);
      return;
    }
    for (var i = 0; i < 2; i++) {
      final half = Rect.fromLTWH(
        box.left + i * side / 2,
        box.top,
        side / 2,
        side,
      );
      // Кисти меняются местами, чтобы предплечья шли от краёв кадра, как свои
      // руки перед собой, а не сходились клином посередине.
      final hand = 1 - i;
      final center = Offset(_palms[hand].dx + (hand == 1 ? -.02 : .02), .78);
      _body(canvas, image, half, center, side / scene.side);
    }
  }

  /// Что в кадр не берём: бёдра рядом с кистями, пальцы рядом с ногами.
  bool _skip(Offset p) {
    final far = (p.dx - .5).abs();
    if (scene.hands) return far < .2 && p.dy > .58;
    return scene.center.dy > 1 && far > .19 && p.dy < 1.1;
  }

  void _body(Canvas canvas, ui.Image image, Rect box, Offset center, double k) {
    canvas.save();
    canvas.clipRect(box);
    canvas.translate(
      box.center.dx - center.dx * k,
      box.center.dy - center.dy * k,
    );
    canvas.scale(k);
    final positions = <Offset>[], texture = <Offset>[], indices = <int>[];
    for (var r = 0; r <= _rows; r++) {
      for (var c = 0; c <= _columns; c++) {
        final p = Offset(c / _columns, 1.5 * r / _rows);
        positions.add(_move(p));
        texture.add(Offset(p.dx * image.width, p.dy / 1.5 * image.height));
        if (r < _rows && c < _columns && !_skip(p)) {
          final i = r * (_columns + 1) + c;
          indices.addAll([
            i,
            i + 1,
            i + _columns + 1,
            i + 1,
            i + _columns + 2,
            i + _columns + 1,
          ]);
        }
      }
    }
    final vertices = ui.Vertices(
      ui.VertexMode.triangles,
      positions,
      textureCoordinates: texture,
      indices: indices,
    );
    final paint = Paint()
      ..shader = ui.ImageShader(
        image,
        ui.TileMode.clamp,
        ui.TileMode.clamp,
        Matrix4.identity().storage,
        filterQuality: FilterQuality.medium,
      );
    final area = Rect.fromCenter(
      center: center,
      width: box.width / k,
      height: box.height / k,
    );
    if (scene.zones.isEmpty) {
      canvas.drawVertices(vertices, BlendMode.srcOver, paint);
    } else {
      // Всё тело приглушено, рабочая часть — в полную яркость.
      canvas.saveLayer(area, Paint()..color = const Color(0x73ffffff));
      canvas.drawVertices(vertices, BlendMode.srcOver, paint);
      canvas.restore();
      final glow = scene.effort && !still
          ? .45 + .55 * bodyEffort(progress)
          : 1.0;
      canvas.saveLayer(area, Paint());
      canvas.drawVertices(vertices, BlendMode.srcOver, paint);
      canvas.saveLayer(area, Paint()..blendMode = BlendMode.dstIn);
      for (final (point, radius) in scene.zones) {
        final at = _move(point);
        canvas.drawCircle(
          at,
          radius,
          Paint()
            ..shader = ui.Gradient.radial(
              at,
              radius,
              [
                Colors.white.withValues(alpha: glow),
                Colors.white.withValues(alpha: glow),
                Colors.white.withValues(alpha: 0),
              ],
              [0, .6, 1],
            ),
        );
      }
      canvas.restore();
      canvas.restore();
    }
    vertices.dispose();
    _hint(canvas);
    canvas.restore();
  }

  void _hint(Canvas canvas) {
    final s = scene.side;
    void arc(
      Offset at,
      double r,
      double from,
      double sweep, {
      double flat = 1,
    }) {
      final path = Path()
        ..addArc(
          Rect.fromCenter(center: at, width: 2 * r, height: 2 * r * flat),
          from,
          sweep,
        );
      final end = from + sweep;
      final tip = at + Offset(r * math.cos(end), r * flat * math.sin(end));
      final way =
          Offset(-math.sin(end), flat * math.cos(end)) *
          (sweep > 0 ? 1.0 : -1.0);
      _arrow(canvas, path, tip, way.direction, s);
    }

    void line(Offset from, Offset to) => _arrow(
      canvas,
      Path()
        ..moveTo(from.dx, from.dy)
        ..lineTo(to.dx, to.dy),
      to,
      (to - from).direction,
      s,
    );

    const pi = math.pi;
    switch (scene.hint) {
      case BodyHint.none:
        break;
      case BodyHint.shoulderCircles:
        // Вверх у шеи, назад и вниз снаружи — у обоих плеч зеркально.
        arc(const Offset(.245, .235), .05, .75 * pi, 1.5 * pi);
        arc(const Offset(.755, .235), .05, .25 * pi, -1.5 * pi);
      case BodyHint.shouldersUp:
        line(const Offset(.27, .235), const Offset(.27, .15));
        line(const Offset(.73, .235), const Offset(.73, .15));
      case BodyHint.shouldersOut:
        line(const Offset(.27, .2), const Offset(.16, .2));
        line(const Offset(.73, .2), const Offset(.84, .2));
      case BodyHint.tilt:
        arc(_neck, .235, -.64 * pi, -.2 * pi);
        arc(_neck, .235, -.36 * pi, .2 * pi);
      case BodyHint.turn:
        arc(const Offset(.5, .03), .15, -.45 * pi, -.45 * pi, flat: .35);
        arc(const Offset(.5, .03), .15, -.55 * pi, .45 * pi, flat: .35);
      case BodyHint.turnLeft:
      case BodyHint.turnRight:
        final left = scene.hint == BodyHint.turnLeft;
        if (scene.move == BodyMove.torsoTurn) {
          // Вокруг пояса, по ближней к человеку стороне.
          const at = Offset(.5, .64);
          left
              ? arc(at, .2, .1 * pi, .8 * pi, flat: .35)
              : arc(at, .2, .9 * pi, -.8 * pi, flat: .35);
        } else {
          const at = Offset(.5, .03);
          left
              ? arc(at, .15, -.15 * pi, -.7 * pi, flat: .35)
              : arc(at, .15, -.85 * pi, .7 * pi, flat: .35);
        }
      case BodyHint.handCircles:
        arc(const Offset(.125, .925), .052, .85 * pi, -1.5 * pi, flat: .5);
        arc(const Offset(.875, .925), .052, .15 * pi, 1.5 * pi, flat: .5);
      case BodyHint.inward:
        if (scene.hands) {
          line(const Offset(.18, .95), const Offset(.07, .95));
          line(const Offset(.82, .95), const Offset(.93, .95));
        } else {
          line(const Offset(.24, .72), const Offset(.33, .72));
          line(const Offset(.76, .72), const Offset(.67, .72));
        }
      case BodyHint.footLeft:
        arc(const Offset(.5, 1.41), .042, .85 * pi, 1.5 * pi);
      case BodyHint.footRight:
        arc(const Offset(.5, 1.41), .042, .15 * pi, -1.5 * pi);
      case BodyHint.feetUpDown:
        line(const Offset(.5, 1.39), const Offset(.5, 1.32));
        line(const Offset(.5, 1.41), const Offset(.5, 1.48));
      case BodyHint.feetDown:
        line(const Offset(.29, 1.28), const Offset(.29, 1.37));
        line(const Offset(.71, 1.28), const Offset(.71, 1.37));
    }
  }

  /// Белая стрелка с тёмным краем: читается и на теле, и на светлом фоне.
  void _arrow(Canvas canvas, Path path, Offset tip, double way, double s) {
    final head = s * .035;
    for (final side in const [-2.5, 2.5]) {
      path
        ..moveTo(tip.dx, tip.dy)
        ..relativeLineTo(
          head * math.cos(way + side),
          head * math.sin(way + side),
        );
    }
    for (final (color, width) in const [
      (Color(0xb3120a2e), .022),
      (Color(0xffffffff), .012),
    ]) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(BodyMotionPainter old) =>
      old.image != image ||
      old.progress != progress ||
      old.scene != scene ||
      old.durationMs != durationMs ||
      old.still != still;
}
