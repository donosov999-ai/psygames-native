// «Числовой забег» в 3D — перенос сцены веба `frontend/src/games/number-run/runner-scene.mjs` (VER 8) на
// движок flutter_scene (задача 84bcf2c9, Денис 05.11.2026: «вариант Б, настоящий 3D… механика была сложнее —
// трамплины, мостики и прочее, из веб-версии вытащить это»).
//
// ЛОГИКИ ЗДЕСЬ НЕТ: всё, что происходит, — ядро `runner/road.dart` (то же, что двигало плоскую дорогу).
// Сцена только рисует ряд курса так же, как `buildRow` веба, и ведёт кадр по состоянию ядра, как `render`:
// настил по полосам с провалами, мосты (доски, перила, стойки), трамплины, столб между стопками, стены
// операций, блоки с уроном, арки ответов с табло, шкала с флажком, знаки памяти, «ровно N», клетка финиша,
// «Страж» над горизонтом, финальная лестница стен, искры и всплывающие «+8 / −30» по событиям ядра.
//
// Цифры — выдавленные, из того же шрифта и с теми же параметрами, что в вебе: геометрию снимает
// `frontend/scripts/gen-runner-numerals-mesh.mjs` из three.js в `assets/number_run/numerals.json`.
//
// Где Flutter GPU нет (тесты, веб, старый телефон), экран рисует прежнюю плоскую дорогу — [Road3d.available].
import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Material;
import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../runner/answer_cue.dart';
import '../runner/answer_feedback_adapter.dart';
import '../runner/object_tracker_road.dart' show TrackingOrb;
import '../runner/road.dart';
import '../runner/road_surface.dart';
import '../runner/road_theme.dart';
import '../../shell/js_compat.dart' show jsRound;
import '../../shell/game_clock.dart' show isGameHeld;
import '../../shell/game_colors.dart' show CandyPalette;
import 'screen.dart' show finaleBroken, finaleDistance, finaleWalls, finaleGap, finaleSpeed, pileOf, numberRunWater;
import 'visual_geometry.dart';

/// sRGB-цвет веба (0xRRGGBB) → линейный, как ждут материалы движка.
vm.Vector3 lin(int rgb) {
  double c(int v) {
    final s = v / 255;
    return s <= .04045 ? s / 12.92 : math.pow((s + .055) / 1.055, 2.4).toDouble();
  }

  return vm.Vector3(c(rgb >> 16 & 255), c(rgb >> 8 & 255), c(rgb & 255));
}

/// 24-bit scene palette -> opaque Canvas label color (one conversion).
Color _labelColor(int rgb) => Color(0xFF000000 | rgb);

// Константы и цвета — из runner-scene.mjs.
const double _lane = 2.4;
const int _guardColor = 0x7c3aed, _partColor = 0xd97706;
const int _plusColor = 0x443bff, _minusColor = 0xff1839;
const Map<String, int> _wall = {'−': 0xff4d6d, '+': 0x4f7bff, '×': 0x9b6bff};
const List<int> _ladder = [
  0xffe14d, 0xf4e84a, 0xdcee52, 0xbcf05c, 0x98ec69, //
  0x78e27c, 0x5dd697, 0x4fcab4, 0x4cc0d1, 0x53b5ea,
];

/// Палитра набора дизайна (реф Кодекса 06.11, `UI_Tokens.json`) в 24-битном виде сцены.
int _rgb(Color c) => c.toARGB32() & 0xffffff;
final int _tilePlus = _rgb(CandyPalette.blue), _tileMinus = _rgb(CandyPalette.red), _tilePart = _rgb(CandyPalette.amber);
final int _tileReserve = _rgb(CandyPalette.violet), _arch = _rgb(CandyPalette.blue), _archPanel = _rgb(CandyPalette.navy);
final int _gold = _rgb(CandyPalette.gold), _mint = _rgb(CandyPalette.mint);
const int _stone = 0xece5d8, _stoneDark = 0xe2d9ca, _dash = 0xfffbf3;

// Вода и тёплое небо (реф: бирюзовое море в ряби, голубой зенит, кремовая дымка у горизонта).
const int _waterBase = 0x1fc0d2, _waterLight = 0xb8f4ef, _zenith = 0x4fb6ea, _horizon = 0xfcefd6, _haze = 0xd4f0ee;
const double _waterPeriod = 6, _waterDepth = 96, _waterWidth = 110;

/// Рябь: одинаковый рисунок в каждом периоде, поэтому сдвиг плоскости на остаток от периода бесшовен.
Future<Texture2D> _waterTexture({int base = _waterBase, int light = _waterLight}) async {
  const px = 1024.0, periods = _waterDepth / _waterPeriod, cell = px / periods;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec)..drawRect(const Rect.fromLTWH(0, 0, px, px), Paint()..color = _labelColor(base));
  final wave = Paint()
    ..color = _labelColor(light).withValues(alpha: .55)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.2
    ..strokeCap = StrokeCap.round;
  final rng = math.Random(11);
  final marks = [for (var i = 0; i < 26; i++) (rng.nextDouble() * px, rng.nextDouble() * cell, 14 + rng.nextDouble() * 22)];
  for (var p = 0; p < periods; p++) {
    for (final (x, y, w) in marks) {
      final top = p * cell + y;
      c.drawPath(
        Path()
          ..moveTo(x - w, top)
          ..quadraticBezierTo(x - w / 2, top - 5, x, top)
          ..quadraticBezierTo(x + w / 2, top + 5, x + w, top),
        wave,
      );
    }
  }
  return Texture2D.fromImage(await rec.endRecording().toImage(px.toInt(), px.toInt()));
}

/// Полукольцо арки в плоскости XY (верх ворот): от +X через +Y к −X, трубка радиуса [tube].
MeshGeometry _halfTorus(double radius, double tube, {int segments = 20, int sides = 10}) {
  final pos = <double>[], nor = <double>[], idx = <int>[];
  for (var i = 0; i <= segments; i++) {
    final u = math.pi * i / segments, cu = math.cos(u), su = math.sin(u);
    for (var j = 0; j <= sides; j++) {
      final v = 2 * math.pi * j / sides, cv = math.cos(v), sv = math.sin(v);
      final r = radius + tube * cv;
      pos.addAll([r * cu, r * su, tube * sv]);
      nor.addAll([cv * cu, cv * su, sv]);
    }
  }
  for (var i = 0; i < segments; i++) {
    for (var j = 0; j < sides; j++) {
      final a = i * (sides + 1) + j, b = a + sides + 1;
      idx.addAll([a, b, a + 1, b, b + 1, a + 1]);
    }
  }
  return MeshGeometry.fromArrays(positions: Float32List.fromList(pos), normals: Float32List.fromList(nor), indices: idx);
}

String _num(double v) {
  final r = jsRound(v);
  final s = r == r.roundToDouble() ? r.toInt().abs().toString() : r.abs().toString();
  return r < 0 ? '−$s' : s;
}

vm.Quaternion _rot(double x, double y, double z) {
  final q = vm.Quaternion.identity();
  if (x != 0) q.setAxisAngle(vm.Vector3(1, 0, 0), x);
  if (y != 0) q.setAxisAngle(vm.Vector3(0, 1, 0), y);
  if (z != 0) q.setAxisAngle(vm.Vector3(0, 0, 1), z);
  return q;
}

// ── Цифры: выдавленные знаки из общего пула ────────────────────────────────────────────────────────

class _Glyph {
  _Glyph(this.face, this.side, this.width);
  final MeshGeometry face, side;
  final double width;
}

/// Перенос `createNumerals`: тринадцать знаков, общая геометрия, материалы по цвету (лицо и бок темнее).
class RunnerNumerals {
  RunnerNumerals._(this._glyphs);

  final Map<String, _Glyph> _glyphs;
  final Map<int, (Material, Material)> _materials = {};
  static final Expando<double> widthOf = Expando('numeralWidth');

  static Future<RunnerNumerals>? _loading;
  static Future<RunnerNumerals> load() => _loading ??= _load();

  static Future<RunnerNumerals> _load() async {
    final data = jsonDecode(await rootBundle.loadString('assets/number_run/numerals.json')) as Map<String, dynamic>;
    MeshGeometry part(Map<String, dynamic> p) {
      final pos = Float32List.fromList([for (final v in p['p'] as List) (v as num).toDouble()]);
      final nor = Float32List.fromList([for (final v in p['n'] as List) (v as num).toDouble()]);
      return MeshGeometry.fromArrays(positions: pos, normals: nor);
    }

    final glyphs = <String, _Glyph>{};
    (data['glyphs'] as Map<String, dynamic>).forEach((char, g) {
      final m = g as Map<String, dynamic>;
      glyphs[char] = _Glyph(
        part(m['face'] as Map<String, dynamic>),
        part(m['side'] as Map<String, dynamic>),
        (m['width'] as num).toDouble(),
      );
    });
    return RunnerNumerals._(glyphs);
  }

  (Material, Material) _material(int rgb) => _materials.putIfAbsent(rgb, () {
    final c = lin(rgb);
    final front = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(c.x, c.y, c.z, 1)
      ..roughnessFactor = .32
      ..metallicFactor = .12;
    final s = lin(rgb) * .6;
    final side = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(s.x, s.y, s.z, 1)
      ..roughnessFactor = .42
      ..metallicFactor = .12;
    return (front, side);
  });

  /// Число как группа знаков по центру; ширина — [widthOf] (как `userData.width` в вебе).
  Node make(String text, int rgb) {
    final normalized = text.replaceAll('−', '-').replaceAll('×', 'x');
    final group = Node();
    final (front, side) = _material(rgb);
    var x = 0.0;
    final children = <Node>[];
    for (final ch in normalized.split('')) {
      final g = _glyphs[ch];
      if (g == null) continue;
      final n = Node()
        ..addMesh(Mesh(g.face, front))
        ..addMesh(Mesh(g.side, side))
        ..position = vm.Vector3(x, 0, 0);
      children.add(n);
      x += g.width + .07;
    }
    final width = math.max(.1, x - .07);
    for (final n in children) {
      n.position = n.position..x -= width / 2;
      group.add(n);
    }
    widthOf[group] = width;
    return group;
  }
}

// ── Подписи: картинка на квадрате, всегда лицом к камере (как Sprite веба) ──────────────────────────

class _LabelSpec {
  const _LabelSpec({this.ink = 0xffffff, this.background, this.font = 125, this.pile, this.stroke, this.solid = false});
  final int ink;
  final int? background;

  /// Тёмная обводка без свечения — надпись на плитке числа (реф: белое «+20» с синим кантом).
  final int? stroke;
  final double font;

  /// Кучка «рамки десяти» вместо цифры: (десятков, единиц) и цвет плашки.
  final (int, int, int)? pile;

  final bool solid;

  String key(String text) => '$text|$ink|$background|$font|$pile|$stroke|$solid';
}

class _Labels {
  final Map<String, Future<Texture2D>> _cache = {};
  static final Expando<Sprite> spriteOf = Expando('labelSprite');

  Future<Texture2D> _texture(String text, _LabelSpec s) => _cache.putIfAbsent(s.key(text), () async {
    const w = 512, h = 256;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    // Мир отражён по X (см. [_Road3dState._world]) — квадрат подписи тоже; картинку рисуем зеркально.
    c
      ..translate(w.toDouble(), 0)
      ..scale(-1, 1);
    final pile = s.pile;
    if (pile != null) {
      _drawPile(c, pile.$1, pile.$2, _labelColor(pile.$3));
    } else {
      if (s.background != null) {
        final paint = Paint()..color = _labelColor(s.background!);
        if (s.solid) {
          c.drawRect(const Rect.fromLTWH(0, 0, 512, 256), paint);
        } else {
          c.drawRRect(RRect.fromLTRBR(5, 7, 507, 249, const Radius.circular(36)), paint);
        }
      }
      TextPainter painter(Paint? foreground, Color? color, [List<Shadow>? shadows]) => TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: s.font,
            fontWeight: FontWeight.w800,
            foreground: foreground,
            color: color,
            shadows: shadows,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      var fill = painter(null, _labelColor(s.ink));
      final k = fill.width > 480 ? 480 / fill.width : 1.0;
      c.save();
      c.translate(256, 136);
      c.scale(k);
      final o = Offset(-fill.width / 2, -fill.height / 2);
      if (s.background == null && s.stroke != null) {
        painter(
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 14
            ..strokeJoin = StrokeJoin.round
            ..color = _labelColor(s.stroke!),
          null,
        ).paint(c, o.translate(0, 6));
        painter(
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 12
            ..strokeJoin = StrokeJoin.round
            ..color = _labelColor(s.stroke!),
          null,
        ).paint(c, o);
      } else if (s.background == null) {
        // Без плашки — обводка и свечение, как у подписей стен в вебе.
        painter(null, Colors.transparent, const [Shadow(color: Color(0xFFAC8BFF), blurRadius: 28)]).paint(c, o);
        painter(
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 9
            ..color = const Color(0xFF332255),
          null,
        ).paint(c, o);
      }
      fill.paint(c, o);
      c.restore();
    }
    final img = await rec.endRecording().toImage(w, h);
    return Texture2D.fromImage(img);
  });

  Future<void> ready() async {
    await Future.wait(_cache.values);
  }

  /// An arch sign is a fixed mesh face. A rotating billboard would cut its
  /// letters against the frame at close range.
  Node fixedSign(String text, int background) {
    const w = 1.056, h = .286;
    final surface = MeshGeometry.fromArrays(
      positions: Float32List.fromList([-w, -h, 0, w, -h, 0, w, h, 0, -w, h, 0]),
      normals: Float32List.fromList([0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1]),
      // Label textures are mirrored for billboard sprites; the fixed plate
      // uses the opposite U direction so the lettering reads left to right.
      texCoords: Float32List.fromList([1, 1, 0, 1, 0, 0, 1, 0]),
      indices: [0, 1, 2, 0, 2, 3],
    );
    final c = lin(background);
    final material = UnlitMaterial()
      ..doubleSided = true
      ..baseColorFactor = vm.Vector4(c.x, c.y, c.z, 1);
    unawaited(_texture(text, _LabelSpec(background: background, font: 182, solid: true)).then((texture) {
      material
        ..baseColorFactor = vm.Vector4.all(1)
        ..baseColorTexture = texture;
    }));
    return Node(mesh: Mesh(surface, material))..shadowCastingMode = ShadowCastingMode.off;
  }

  static void _drawPile(Canvas canvas, int tens, int ones, Color color) {
    // Тот же рисунок, что у плоской дороги (`RoadPainter._pile`), крупно: рамки десяти на плашке.
    const cell = 34.0, gap = 9.0, frameGap = 22.0, pad = 26.0;
    const frameW = 2 * cell + gap, frameH = 5 * cell + 4 * gap;
    final frames = tens + (ones > 0 ? 1 : 0);
    final w = math.min(500.0, 2 * pad + frames * frameW + (frames - 1) * frameGap);
    final k = w / (2 * pad + frames * frameW + (frames - 1) * frameGap);
    canvas.save();
    canvas.translate(256 - w / 2, 128 - (frameH + 2 * pad) * k / 2);
    canvas.scale(k);
    final rect = Rect.fromLTWH(0, 0, w / k, frameH + 2 * pad);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(40)), Paint()..color = color);
    final full = Paint()..color = Colors.white;
    final empty = Paint()
      ..color = Colors.white.withValues(alpha: .6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;
    for (var f = 0; f < frames; f++) {
      final left = pad + f * (frameW + frameGap);
      final filled = f < tens ? 10 : ones;
      for (var i = 0; i < 10; i++) {
        final r = Rect.fromLTWH(left + (i % 2) * (cell + gap), pad + (i ~/ 2) * (cell + gap), cell, cell);
        if (i < filled) {
          canvas.drawRect(r, full);
        } else {
          canvas.drawRect(r.deflate(3), empty);
        }
      }
    }
    canvas.restore();
  }

  /// Узел с подписью. Пока картинка не готова, квадрат прозрачный — никакого белого мигания.
  Node node(String text, _LabelSpec spec, {double w = 2.1, double h = 1.1}) {
    final sprite = Sprite(width: w, height: h, color: vm.Vector4(1, 1, 1, 0));
    final n = Node(mesh: sprite.mesh);
    spriteOf[n] = sprite;
    set(n, text, spec);
    return n;
  }

  /// Новая надпись на той же подписи (всплывающие «+8», счётчик «3 / 10»).
  void set(Node n, String text, _LabelSpec spec, {double alpha = 1}) {
    final sprite = spriteOf[n]!;
    _texture(text, spec).then((t) {
      sprite.material.colorTexture = t;
      sprite.color = vm.Vector4(1, 1, 1, alpha);
    });
  }
}

// ── Сцена ──────────────────────────────────────────────────────────────────────────────────────────

class _RowArt {
  _RowArt(this.row, this.root, this.items);
  final RoadRow row;
  final Node root, items;
  final Map<int, Node> pickups = {};
  final Map<int, Node> lanes = {};
  Node? flag;
}

class _Spark {
  double life = 0, x = 0, y = -60, z = 0, vx = 0, vy = 0, vz = 0;
  vm.Vector4 color = vm.Vector4(1, 1, 1, 1);
}

class _Popup {
  _Popup(this.node);
  final Node node;
  double life = 0;
  double y = 2.2;
}

/// Трёхмерная дорога. Ядро ведёт экран, сцена смотрит на его состояние каждый кадр.
class Road3d extends StatefulWidget {
  const Road3d({super.key, required this.course, required this.state, this.finaleT = 0, required this.fallback, this.screenReadouts = false, this.theme, this.onReady, this.onError, this.avatarNumber, this.avatarTint, this.avatarOverride, this.avatarFoodColors = const [], this.avatarLabel, this.trackingOrbs = const [], this.answerParticles = true, this.extendStagedTrack = false, this.hidePlaceholderGates = false, this.gateColors = const [], this.guided = false, this.guide, this.rivalLead});
  final List<int> gateColors;
  final bool guided;
  final ({double x, double y, double diameter})? guide;
  final int? rivalLead;

  final RunnerRoadTheme? theme;
  final VoidCallback? onReady;
  final VoidCallback? onError;
  /// Puzzle runners can carry a digit independently of their progress score.
  final int? avatarNumber;
  final int? avatarTint;
  final RunnerRoadAvatar? avatarOverride;
  final List<int> avatarFoodColors;
  final String? avatarLabel;
  final List<TrackingOrb> trackingOrbs;

  /// The actual game supplies fixed, unfogged exact/guardian readouts. The
  /// standalone scene keeps its old labels; never duplicate both counters.
  final bool screenReadouts;
  /// Multi-gate answers (e.g. memory rows) wait for the whole submission.
  final bool answerParticles;

  /// Board games only publish the current gate. Extend the visible surface
  /// behind it without publishing extra stations or colliders in RoadCourse.
  final bool extendStagedTrack;
  final bool hidePlaceholderGates;

  final RoadCourse course;
  final RoadState state;

  /// Время финала (с) — ведёт его экран, как адаптер веба.
  final double finaleT;

  /// Что рисовать, если 3D не поднялось: прежняя плоская дорога.
  final Widget fallback;

  /// Есть ли где рисовать: Flutter GPU на iOS и Android; в тестах и вебе — нет.
  static bool get available {
    return nativePlatform && !_failed;
  }

  static bool get nativePlatform {
    if (kIsWeb) return false;
    if (Platform.environment.containsKey('FLUTTER_TEST')) return false;
    return Platform.isIOS || Platform.isAndroid;
  }

  static bool _failed = false;

  /// 🔴 13.11.2026, Денис: «запускается через голубой экран». Сцена при каждом старте грузила движок,
  /// цифры и 12 моделей окружения ПО ОЧЕРЕДИ, а экран всё это время был заливкой воды. Теперь всё
  /// грузится ОДИН раз за жизнь приложения, модели — параллельно, и начинается заранее: экран забега
  /// зовёт [prewarm] ещё на настройке, к «Старту» сцене остаётся только собрать узлы.
  static Future<void>? _warm;
  static Future<void> prewarm() {
    if (!available) return Future.value();
    return _warm ??= () async {
      await Scene.initializeStaticResources();
      await RunnerNumerals.load();
      await envModels();
    }();
  }

  static const _envNames = [
    'pillar-stone', 'lantern', 'tree-high-round', 'flag-banner-long', 'tower-square-arch', 'tree-large', //
    'flower_purpleA', 'flower_purpleB', 'flower_redA', 'plant_bushLarge', 'plant_bushDetailed', 'cliff_waterfall_stone',
  ];
  static Future<Map<String, Node>>? _env;
  static final _extraModels = <String, Future<Node>>{};
  /// Модели окружения — общие на все партии (в сцене живут их клоны).
  static Future<Map<String, Node>> envModels() => _env ??= () async {
    final nodes = await Future.wait(_envNames.map((n) => Node.fromGlbAsset('assets/number_run/env/$n.glb')));
    return Map.fromIterables(_envNames, nodes);
  }();

  @override
  State<Road3d> createState() => _Road3dState();
}

class _Road3dState extends State<Road3d> {
  Size _viewport = const Size(390, 600);
  final scene = Scene();

  /// Весь мир — под этим узлом с X = −1: у flutter_scene ось X смотрит в другую сторону, чем у three.js,
  /// и без отражения цифры шли зеркально, а полоса +1 оказывалась слева (кадр стенда 06.11).
  final Node _world = Node()..scale = vm.Vector3(-1, 1, 1);
  final _labels = _Labels();
  RunnerNumerals? _numerals;
  bool _ready = false;
  bool _broken = false;
  bool _notifiedReady = false;

  late final Node _hero = Node();
  Node? _guideOrb;
  Node? _trackerArena;
  final _trackingMeshes = <({Node root, Node normal, Node marked, Node picked, Node sign})>[];
  Node? _rival;
  Node? _digit;
  double? _lastNumber;
  int? _lastNumberTint;
  late Node _startPlatform;
  Node? _previewDeck;
  final Map<int, _RowArt> _rows = {};
  RoadCourse? _course;
  double _visualScale = 1, _compactScale = 1, _time = 0, _bump = 0;
  int _seenEvents = 0;
  Node? _guard;
  _Finale? _finale;
  late Node _counter;
  String _partText = '';
  final List<_Popup> _popups = [];
  final List<_Spark> _sparks = List.generate(280, (_) => _Spark());
  int _sparkNext = 0;
  late BillboardGeometry _sparkGeometry;
  final _rng = math.Random(7);
  bool _reduced = false;
  bool get _market => widget.theme?.setting == RunnerRoadSetting.lanternMarket;
  final List<Node> _birdWings = [];
  Material? _amberGlass;
  PhysicallyBasedMaterial? _animatedWater;
  Texture2D? _stoneNormal;
  final _waterFlow = TextureTransform(scale: vm.Vector2(5, 4));
  final _pavement = <(int, double), PhysicallyBasedMaterial>{};

  // Кольцо под числом и мятный след (реф Кодекса: число едет по светящемуся следу).
  late final Node _ring;
  final List<Node> _trail = [];
  final List<double> _trailX = List.filled(40, 0);
  MeshGeometry? _archTop;
  late Node _water;

  /// Окружение (Kenney, CC0): пулы по бокам дороги, едут с ней по кругу — [_EnvBand].
  final List<_EnvBand> _env = [];

  final Map<String, MeshGeometry> _boxes = {};
  final Map<int, Material> _mats = {};

  Mesh _box(double w, double h, double d, int rgb, {double rough = .35, double metal = .18}) =>
      Mesh(_boxes.putIfAbsent('$w|$h|$d', () => CuboidGeometry(vm.Vector3(w, h, d))), _mat(rgb, rough: rough, metal: metal));

  Material _mat(int rgb, {double rough = .35, double metal = .18}) {
    return _mats.putIfAbsent(rgb * 1000 + (rough * 100).round() + (metal * 10).round(), () {
      final c = lin(rgb);
      return PhysicallyBasedMaterial()
        ..baseColorFactor = vm.Vector4(c.x, c.y, c.z, 1)
        ..roughnessFactor = rough
        ..metallicFactor = metal;
    });
  }

  Node _boxNode(
    double w,
    double h,
    double d,
    int rgb,
    double x,
    double y,
    double z, {
    vm.Quaternion? rotation,
    double rough = .35,
    double metal = .18,
  }) {
    final n = Node(
      mesh: _box(w, h, d, rgb, rough: rough, metal: metal),
    )..position = vm.Vector3(x, y, z);
    if (rotation != null) n.rotation = rotation;
    return n;
  }

  /// Плитка числа (реф: глянцевая плашка «+20» с белой надписью в синем канте). Наклонена к камере;
  /// подпись — квадрат перед лицом плитки. Ширина — по логической ширине предмета, как была у цифр.
  Node _tile(String text, int rgb, double width, {double height = .95}) {
    const depth = .4;
    final face = Node()..rotation = _rot(-.32, 0, 0);
    face.add(_boxNode(width, height, depth, rgb, 0, 0, 0, rough: .26, metal: .06));
    face.add(_boxNode(width - .08, .07, depth - .06, _rgb(Color.lerp(_labelColor(rgb), Colors.white, .35)!), 0, height / 2, 0, rough: .2, metal: .05));
    // Подпись — квадрат, повёрнутый к камере, поэтому вынесена вперёд: у крайних полос его край
    // уходил в лицо плитки и срезал «+» (кадр 11.11).
    final lw = math.min(height * 2.04, width + .1);
    face.add(
      _labels.node(text, _LabelSpec(stroke: _rgb(Color.lerp(_labelColor(rgb), Colors.black, .45)!), font: 210), w: lw, h: lw / 2)
        ..position = vm.Vector3(0, .0, depth / 2 + .32),
    );
    return Node()..add(face..position = vm.Vector3(0, height / 2 + .05, 0));
  }

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    scene.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      await Road3d.prewarm();
      if (!mounted) return;
      _numerals = await RunnerNumerals.load();
    } catch (e) {
      Road3d._failed = true;
      if (mounted) {
        setState(() => _broken = true);
        widget.onError?.call();
      }
      return;
    }
    // Небо и туман — цвет фона веба: дальняя дорога растворяется в нём (Fog 28…68).
    scene.skybox = Skybox(
      GradientSkySource()
        ..zenithColor = lin(widget.theme?.zenith ?? _zenith)
        ..horizonColor = lin(widget.theme?.horizon ?? _horizon)
        ..groundColor = lin(_market ? 0x315d87 : _waterBase),
    );
    scene.fog
      ..enabled = true
      ..mode = FogMode.linear
      ..start = 30
      ..end = 74
      ..color = lin(widget.theme?.haze ?? _haze);
    scene.directionalLight = DirectionalLight(direction: vm.Vector3(8, -14, -9)..normalize(), intensity: 2.2, castsShadow: true);
    scene.add(_world);
    // Свечение — только у того, что ярче 1 (кольцо под числом), остальная сцена не «плывёт».
    scene.postProcess.bloom
      ..enabled = !_reduced && !const bool.fromEnvironment('NR_NO_BLOOM')
      ..threshold = 1.0
      ..intensity = .3;
    final water = PhysicallyBasedMaterial(
      baseColorTexture: _market
          ? await _waterTexture(base: 0x376d95, light: 0xa7cfe1)
          : await _waterTexture(),
    )
      ..roughnessFactor = .18
      ..metallicFactor = 0;
    if (!mounted) return;
    if (_market) {
      _stoneNormal = makeRunnerNormal(water: false);
      _animatedWater = water
        ..normalTexture = makeRunnerNormal(water: true)
        ..normalTextureTransform = _waterFlow
        ..normalScale = .74
        ..roughnessFactor = .24;
    }
    _water = Node(mesh: Mesh(PlaneGeometry(width: _waterWidth, depth: _waterDepth), water))
      ..shadowCastingMode = ShadowCastingMode.off;
    _world.add(_water);
    _startPlatform = _boxNode(7.2, .35, 18, widget.theme?.trackAlternate ?? 0xdce1ef, 0, -.22, 0);
    _world.add(_startPlatform);
    _world.add(_hero);
    final m = lin(widget.theme?.trail ?? _mint);
    _ring = Node(
      mesh: Mesh(
        RingGeometry(innerRadius: .82, outerRadius: 1.04, segments: 48),
        PhysicallyBasedMaterial()
          ..baseColorFactor = vm.Vector4(m.x, m.y, m.z, 1)
          ..emissiveFactor = vm.Vector4(m.x, m.y, m.z, 1)
          ..emissiveStrength = _market ? 1.5 : 2.4,
      ),
    )
      ..position = vm.Vector3(0, .03, 0)
      ..shadowCastingMode = ShadowCastingMode.off;
    _hero.add(_ring);
    // Adjacent translucent segments neither overlap nor share end faces.
    final ribbon = CuboidGeometry(vm.Vector3(1, .02, .318));
    for (var i = 0; i < _trailX.length; i++) {
      final a = (_market ? .40 : .78) * (1 - i / _trailX.length);
      final n = Node(
        mesh: Mesh(
          ribbon,
          UnlitMaterial()
            ..baseColorFactor = vm.Vector4(m.x, m.y, m.z, a)
            ..alphaMode = AlphaMode.blend,
        ),
      )..shadowCastingMode = ShadowCastingMode.off;
      _trail.add(n);
      _world.add(n);
    }
    // Искры и осколки — один пул квадратиков-билбордов на всю сцену, как пул точек веба.
    _sparkGeometry = BillboardGeometry(capacity: _sparks.length);
    _world.add(Node(mesh: Mesh(_sparkGeometry, SpriteMaterial()))..frustumCulled = false);
    for (var i = 0; i < (widget.screenReadouts ? 1 : 6); i++) {
      final n = _labels.node(' ', const _LabelSpec(font: 140), w: 1.7, h: .85)..visible = false;
      _world.add(n);
      _popups.add(_Popup(n));
    }
    _counter = _labels.node(' ', const _LabelSpec(background: 0x78350f, font: 120), w: 1.9, h: .8)..visible = false;
    _world.add(_counter);
    try {
      // Замер стоимости кадра: NR_NO_ENV / NR_NO_BLOOM выключают окружение и свечение (стенд, A/B).
      if (!const bool.fromEnvironment('NR_NO_ENV')) await _loadEnvironment();
    } catch (e, st) {
      // Без окружения игра та же — дорога, числа, вода; модели — украшение.
      debugPrint('number-run env: $e\n$st');
    }
    if (!mounted) return;
    _load(widget.course);
    _frame(0);
    if (_market) await _labels.ready();
    if (!mounted) return;
    setState(() => _ready = true);
  }

  /// Окружение по рефу Кодекса: светлые террасы с балюстрадой вдоль дороги, на них столбы с баннерами,
  /// фонари и клумбы; дальше — острова с деревьями и аркой; у горизонта — скалы с водопадом.
  /// Модели — Kenney Castle/Fantasy Town/Nature Kit (CC0, `assets/number_run/env/LICENSE-*`).
  Future<void> _loadEnvironment() async {
    final m = await Road3d.envModels();
    if (!mounted) return;
    if (_market) {
      await _loadLanternMarket(m);
      return;
    }
    Node put(String n, double scale, double x, double y, double z, {double yaw = 0}) => m[n]!.clone()
      ..scale = vm.Vector3.all(scale)
      ..position = vm.Vector3(x, y, z)
      ..rotation = _rot(0, yaw, 0);
    const ivory = 0xf4ecdd, ledge = 0xe9dfcc;
    // Террасы — сплошные, им ехать не нужно; столбики балюстрады и всё, что на террасе, — едут.
    for (final side in const [-1.0, 1.0]) {
      _world.add(_boxNode(1.9, 1.1, 120, ledge, side * 4.75, -.6, -40, rough: .85, metal: 0));
      _world.add(_boxNode(.18, .14, 120, ivory, side * 5.55, .72, -40, rough: .6, metal: 0));
    }
    _env.add(_EnvBand(2.4, 38, (i, side) => Node()..add(_boxNode(.2, .72, .2, ivory, side * 5.55, .3, 0, rough: .6, metal: 0))));
    Node flowers(double side, int k) {
      final g = Node();
      g.add(put('plant_bushDetailed', 2.6, side * 4.7, -.05, 0));
      final f = k.isEven ? 'flower_purpleA' : 'flower_redA';
      for (final (dx, dz) in const [(-.45, .35), (.35, -.3), (.1, .5), (-.25, -.45)]) {
        g.add(put(dx > 0 ? f : 'flower_purpleB', 3.2, side * (4.7 + dx), -.05, dz, yaw: dx * 3));
      }
      return g;
    }
    _env.add(
      _EnvBand(6, 15, (i, side) {
        final k = i + (side > 0 ? 2 : 0);
        switch (k % 4) {
          case 0:
            final g = Node()..add(put('pillar-stone', 2.6, side * 4.9, -.05, 0));
            g.add(_boxNode(.3, .3, .3, _gold, side * 4.9, 2.62, 0, rough: .3, metal: .6));
            g.add(put('flag-banner-long', 1.05, side * 4.72, .2, 0, yaw: side > 0 ? math.pi : 0));
            return g;
          case 2:
            return Node()..add(put('lantern', 1.5, side * 4.9, -.05, 0));
          default:
            return flowers(side, k);
        }
      }),
    );
    _env.add(
      _EnvBand(19, 6, (i, side) {
        final x = side * (11 + (i * 37 % 5));
        final g = Node()..add(_boxNode(4.2, 1.4, 4.2, ledge, x, -1.4, 0, rough: .9, metal: 0));
        switch ((i + (side > 0 ? 1 : 0)) % 3) {
          case 0:
            g.add(put('tree-high-round', 2.2, x, -.7, 0));
          case 1:
            g.add(put('tower-square-arch', 3.4, x, -.7, 0, yaw: math.pi / 2));
          default:
            g.add(put('tree-large', 2.1, x - .8, -.7, .6));
            g.add(put('plant_bushDetailed', 3, x + 1, -.7, -.6));
        }
        return g;
      }),
    );
    for (final side in const [-1.0, 1.0]) {
      _world.add(put('cliff_waterfall_stone', 9, side * 17, -1.6, -66, yaw: side > 0 ? -.5 : .5));
    }
    await _addRoadsideMarketModel();
    if (!mounted) return;
    for (final band in _env) {
      for (final n in band.nodes) {
        _world.add(n);
      }
    }
  }

  Future<void> _addRoadsideMarketModel() async {
    final path = widget.theme?.roadsideModel;
    if (path == null) return;
    final model = await Road3d._extraModels.putIfAbsent(path, () => Node.fromGlbAsset(path));
    if (!mounted) return;
    _env.add(_EnvBand(28, 4, (i, side) {
      final x = side * (i.isEven ? 7.6 : 9.2);
      return Node()
        ..add(_boxNode(3.5, .85, 3.7, 0x435476, x, -.64, 0))
        ..add(model.clone()
          ..position = vm.Vector3(x, -.2, 0)
          ..scale = vm.Vector3.all(.27)
          ..rotation = _rot(0, side * .32, 0));
    }));
  }

  Material get _lampMaterial {
    final a = lin(0xffbc68);
    return _amberGlass ??= PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(a.x, a.y, a.z, 1)
      ..emissiveFactor = vm.Vector4(a.x, a.y, a.z, 1)
      ..emissiveStrength = 1.3;
  }

  Future<void> _loadLanternMarket(Map<String, Node> models) async {
    const brass = 0xc28d54, indigo = 0x25365b, stone = 0x4e6181;
    final glow = CuboidGeometry(vm.Vector3(.28, .45, .28));
    final roof = CylinderGeometry(bottomRadius: 1.47, topRadius: .18, height: .8, radialSegments: 4);
    final gem = CylinderGeometry(bottomRadius: .29, topRadius: 0, radialSegments: 5, height: .79);
    for (final side in const [-1.0, 1.0]) {
      _world.add(_boxNode(1.26, .8, 145, indigo, side * 4.22, -.66, -45));
      _world.add(_boxNode(.12, .10, 145, brass, side * 4.82, -.22, -45, metal: .45));
    }
    _env.add(_EnvBand(7, 12, (i, side) {
      final x = side * 4.38;
      return Node()
        ..add(_boxNode(.6, .17, .7, stone, x, -.18, 0))
        ..add(_boxNode(.16, 1.62, .17, indigo, x, .68, 0))
        ..add(Node(mesh: Mesh(glow, _lampMaterial))..position = vm.Vector3(x, 1.52, 0))
        ..add(_boxNode(.46, .10, .45, brass, x, 1.78, 0))
        ..add(_boxNode(.36, .10, .36, indigo, x, 1.86, 0));
    }));
    _env.add(_EnvBand(20, 5, (i, side) {
      final x = side * (10 + i % 2 * 2);
      final body = Node()
        ..add(_boxNode(3.2, .66, 3.4, indigo, x, -1.13, 0))
        ..add(_boxNode(2.88, .22, 2.96, stone, x, -.72, 0));
      if ((i + (side > 0 ? 1 : 0)) % 3 == 0) {
        for (final (dx, dz) in const [(-.76, -.73), (-.76, .73), (.76, -.73), (.76, .73)]) {
          body.add(_boxNode(.17, 1.84, .17, brass, x + dx, .26, dz));
        }
        body
          ..add(Node(mesh: Mesh(roof, _mat(i.isOdd ? 0x326d74 : 0x9a555e)))
            ..position = vm.Vector3(x, 1.62, 0)..rotation = _rot(0, math.pi / 4, 0))
          ..add(Node(mesh: Mesh(glow, _lampMaterial))..position = vm.Vector3(x, .74, .55));
      } else {
        body.add(models['tree-high-round']!.clone()
          ..scale = vm.Vector3.all(2.3)
          ..position = vm.Vector3(x, -.62, -.45));
        for (final (dx, dz) in const [(-.68, .62), (.06, .85), (.71, .55)]) {
          body.add(Node(mesh: Mesh(gem, _mat(i.isEven ? 0x327a8c : 0x8b719c, rough: .28, metal: .2)))
            ..position = vm.Vector3(x + dx, -.15, dz)
            ..rotation = _rot(dx * .35, 0, dx * .45));
        }
      }
      return body;
    }));
    await _addRoadsideMarketModel();
    if (!mounted) return;
    for (final band in _env) {
      for (final node in band.nodes) {
        _world.add(node);
      }
    }
  }

  Node _marketPavement(double x, double length, double z, int color) {
    final m = _pavement.putIfAbsent((color, length), () {
      final c = lin(color);
      return PhysicallyBasedMaterial(normalTexture: _stoneNormal)
        ..baseColorFactor = vm.Vector4(c.x, c.y, c.z, 1)
        ..normalTextureTransform = TextureTransform(scale: vm.Vector2(1, length / 5))
        ..normalScale = .63
        ..roughnessFactor = .67;
    });
    return Node(mesh: Mesh(
      _boxes.putIfAbsent('pavement|$length', () => CuboidGeometry(vm.Vector3(_lane, .55, length))),
      m,
    ))..position = vm.Vector3(x, -.32, z);
  }

  Node _buildPreviewDeck() {
    const length = 90.0;
    final deck = Node();
    for (var i = -1; i <= 1; i++) {
      final x = i * _lane;
      final color = widget.theme?.track ?? _stone;
      deck.add(_market
          ? _marketPavement(x, length, -length / 2, color)
          : _boxNode(_lane, .55, length, color, x, -.32, -length / 2, rough: .8, metal: 0));
      if (i != 0) {
        deck.add(_boxNode(.2, .26, length, _gold, x + i * (_lane / 2 + .1), .02, -length / 2, rough: .3, metal: .55));
      }
    }
    for (final side in [-1, 1]) {
      for (var z = 1.6; z < 42; z += 2.6) {
        final mark = _market
            ? _boxNode(.055, .026, .48, 0xb99b79, side * _lane / 2, -.03, -z, rough: .48, metal: .34)
            : _boxNode(.12, .03, 1.2, _dash, side * _lane / 2, -.035, -z, rough: .6, metal: 0);
        deck.add(mark..shadowCastingMode = ShadowCastingMode.off);
      }
    }
    _world.add(deck);
    return deck;
  }

  void _load(RoadCourse course) {
    for (final r in _rows.values) {
      _world.remove(r.root);
    }
    _rows.clear();
    if (_finale != null) _world.remove(_finale!.root);
    _finale = null;
    if (_guard != null) _world.remove(_guard!);
    _guard = null;
    _course = course;
    _lastNumber = null;
    _lastNumberTint = null;
    _visualScale = numberScale(course.start);
    _seenEvents = 0;
    _bump = 0;
    // «Страж» виден весь уровень: огромное число над горизонтом — столько нужно набрать к финишу.
    final boss = course.finale?.boss;
    if (boss != null) {
      final g = _numerals!.make(_num(boss), _guardColor);
      final s = math.min(2.6, 7 / RunnerNumerals.widthOf[g]!);
      g
        ..scale = vm.Vector3.all(s)
        ..position = vm.Vector3(0, 3.2, -52);
      _world.add(g);
      _guard = g;
    }
  }

  // ── Ряд — перенос buildRow ──────────────────────────────────────────────────────────────────────

  _RowArt _buildRow(RoadCourse course, RoadRow row) {
    final root = Node(), group = Node();
    root.add(group);
    final art = _RowArt(row, root, group);
    final previous = row.id > 0 ? course.rows[row.id - 1] : null;
    final length = row.z - (previous?.z ?? 0), span = row.span;
    for (var i = 0; i < 3; i++) {
      final lx = (i - 1) * _lane;
      final hole = span > 0 && row.penalties.length == 3 && row.penalties[i] > 0;
      final deckLength = length - (hole ? span : 0), middle = (length + (hole ? span : 0)) / 2;
      if (deckLength > 0) {
        // Каменный настил (реф: тёплый светлый камень), золотой бортик по внешним краям дороги.
        final theme = widget.theme;
        final deck = row.id.isOdd ? (theme?.track ?? _stone) : (theme?.trackAlternate ?? _stoneDark);
        root.add(_market
            ? _marketPavement(lx, math.max(.001, deckLength - .03), middle, deck)
            : _boxNode(_lane, .55, deckLength, deck, lx, -.32, middle, rough: .8, metal: 0));
        if (i != 1) root.add(_boxNode(.2, .26, deckLength, _gold, lx + (i - 1) * (_lane / 2 + .1), .02, middle, rough: .3, metal: .55));
      }
      if (span > 0 && !hole) {
        for (final dx in const [-1.13, 1.13]) {
          root.add(_boxNode(.09, .12, span, 0xffb345, lx + dx, .7, span / 2));
          for (var z = .3; z < span; z += 2) {
            root.add(_boxNode(.09, .8, .09, 0x456aa1, lx + dx, .3, z));
          }
        }
        if (row.terrain == 'bridge') {
          for (var z = .3; z < span; z += .65) {
            root.add(_boxNode(2.2, .035, .38, 0xc3a780, lx, -.02, z));
          }
        }
      }
    }
    // Пунктир между полосами — там, где по обе стороны есть настил.
    final holes = [for (var i = 0; i < 3; i++) span > 0 && row.penalties.length == 3 && row.penalties[i] > 0];
    for (var b = 0; b < 2; b++) {
      if (holes[b] || holes[b + 1]) continue;
      for (var z = .9; z < length - .6; z += 2.6) {
        root.add(_market
            ? _boxNode(.055, .026, .48, 0xb99b79, (b - .5) * _lane, -.03, z, rough: .48, metal: .34)
            : _boxNode(.12, .03, 1.2, _dash, (b - .5) * _lane, -.035, z, rough: .6, metal: 0));
      }
    }
    final show = row.show;
    if (row.kind == 'pickups' && show != null) {
      // Знак показа: не собирается и не сталкивается — висит над дорогой, пока ряд впереди.
      for (var i = 0; i < show.symbols.length; i++) {
        group.add(
          _labels.node(show.symbols[i], const _LabelSpec(background: 0x0f766e, font: 190), w: 1.7, h: 1.7)
            ..position = vm.Vector3(0, 2.7, -show.dzs[i]),
        );
      }
    }
    if (row.kind == 'pickups' && row.recall) {
      for (var i = 0; i < row.items.length; i++) {
        final it = row.items[i];
        final n = _labels.node(it.symbol ?? '', const _LabelSpec(background: 0x134e4a, font: 180), w: 1.35, h: 1.35)
          ..position = vm.Vector3(it.x * _lane, .85, -(it.dz ?? 0));
        art.pickups[i] = n;
        group.add(n);
      }
    } else if (row.kind == 'pickups') {
      for (var i = 0; i < row.items.length; i++) {
        final it = row.items[i];
        final color = it.part ? _partColor : (it.value < 0 ? _minusColor : _plusColor);
        final pile = pileOf(course, row, i);
        final Node n;
        if (pile != null) {
          // Кучка «рамки десяти» (нативная ось с L22): стоит плашкой там же, где стояла бы цифра.
          final frames = pile.$1 + (pile.$2 > 0 ? 1 : 0);
          final w = math.min(2.3, .55 + frames * .42);
          n = _labels.node(
            '',
            _LabelSpec(pile: (pile.$1, pile.$2, color)),
            w: w * 2,
            h: w,
          )..position = vm.Vector3(it.x * _lane, .7, -(it.dz ?? 0));
        } else if (it.reserve != null) {
          // «×2» в запас: фиолетовая плитка операции.
          n = _tile(it.reserve!, _tileReserve, 1.75)..position = vm.Vector3(it.x * _lane, 0, -(it.dz ?? 0));
        } else {
          // Плитка: синяя — прибавить, красная — отнять, янтарная — часть «ровно N» (без знака, как на рефе).
          final half = it.half ?? .18;
          final rgb = it.part ? _tilePart : (it.value < 0 ? _tileMinus : _tilePlus);
          final text = it.part ? _num(it.value) : (it.value < 0 ? _num(it.value) : '+${_num(it.value)}');
          // Ширина — по логической ширине: стопка в полдороги, большое красное через всю дорогу.
          var w = half >= 1 ? 6.6 : (half >= .5 ? 2.2 : 1.7);
          // Соседи в том же ряду (сетка «+25 +50 +25») — плитка не шире промежутка, иначе слипаются в блок.
          for (final o in row.items) {
            if (identical(o, it) || ((o.dz ?? 0) - (it.dz ?? 0)).abs() > .8) continue;
            final gap = (o.x - it.x).abs() * _lane;
            if (gap > 0) w = math.min(w, gap - .14);
          }
          n = _tile(text, rgb, w, height: half >= 1 ? 1.15 : .95)..position = vm.Vector3(it.x * _lane, 0, -(it.dz ?? 0));
        }
        art.pickups[i] = n;
        group.add(n);
      }
    } else if (row.kind == 'answer') {
      final count = row.options.length;
      final wide = count > 3;
      for (var i = 0; i < row.options.length; i++) {
        final v = row.options[i];
        if (widget.hidePlaceholderGates && v == '—') continue;
        final painted = decodeRoadColorAnswer(v);
        final colour = painted?.rgb ?? (i < widget.gateColors.length ? widget.gateColors[i] : null);
        final arch = colour ?? widget.theme?.gate ?? _arch;
        final sign = colour ?? widget.theme?.gateSign ?? _archPanel;
        // Арка ответа: въезд в неё и есть ответ. Пример — на табло над тремя арками.
        // Реф: крупные синие ворота — две колонны и полукруглый верх, ответ на navy-панели над проездом.
        final lane = Node()..position = vm.Vector3((wide ? roadGateX(i, count) : i - 1) * _lane, 0, 0);
        if (wide) {
          final squeeze = 1.9 / (count - 1);
          lane.scale = vm.Vector3(squeeze, .84, .86);
        }
        if (v == roadUnderpassAnswer) {
          // Distinct, low covered route inside the middle lane, rather than
          // an extra standard answer arch or a fabricated crossing.
          lane.add(_boxNode(1.8, .035, 3.5, 0x25364b, 0, .035, .05));
          for (final side in const [-1, 1]) {
            lane.add(_boxNode(.23, 1.42, 2.05, 0x627787, side * .9, .71, -.2));
            lane.add(_boxNode(.23, .08, 2.18, 0x7dd7d2, side * .9, .10, .08));
          }
          lane.add(_boxNode(2.15, .32, 2.27, 0x475c74, 0, 1.58, -.2));
          lane.add(_labels.node('↘', const _LabelSpec(background: 0x1d3b4e, font: 156), w: 1.16, h: .60)
              ..position = vm.Vector3(0, 1.90, 1.04));
          art.lanes[wide ? i : i - 1] = lane;
          group.add(lane);
          continue;
        }
        final rise = _market ? 1.8 : 1.7;
        for (final x in const [-.9, .9]) {
          lane.add(_boxNode(.38, rise, .5, arch, x, rise / 2, 0, rough: .25, metal: .1));
          if (_market) {
            lane
              ..add(_boxNode(.49, .18, .64, 0x263148, x, .1, 0))
              ..add(_boxNode(.45, .13, .57, 0xc08e59, x, 1.70, 0, metal: .5))
              ..add(_boxNode(.08, 1.13, .08, 0xa98b65, x, .89, .27));
          }
        }
        final top = Node(mesh: Mesh(_archTop ??= _halfTorus(.9, .22), _mat(arch, rough: .25, metal: .1)))
          ..position = vm.Vector3(0, rise, 0);
        lane.add(top);
        if (_market) {
          lane
            ..add(_boxNode(2.25, .69, .28, 0xb99157, 0, 2.55, .22, rough: .3, metal: .45))
            ..add(_boxNode(2.13, .61, .08, sign, 0, 2.55, .38))
            ..add(_boxNode(1.60, .065, .10, 0xf5bd6c, 0, 2.22, .41));
        }
        final word = painted == null ? (v is num ? _num(v.toDouble()) : '$v') : '${painted.symbol}';
        if (painted != null) {
          lane.add(_boxNode(1.05, .84, .16, painted.rgb, 0, 2.18, .24));
        }
        lane.add(_market
            ? (_labels.fixedSign(word, sign)..position = vm.Vector3(0, 2.55, .435))
            : (_labels.node(word, _LabelSpec(background: painted != null ? 0x1d2c3a : sign, font: 160),
                w: painted != null ? .61 : 1.75, h: painted != null ? .56 : .88)
                ..position = vm.Vector3(0, 2.15, .35)));
        art.lanes[wide ? i : i - 1] = lane;
        group.add(lane);
      }
      // Табло примера — в карточке HUD (UI09: «текст не растворяется в тумане»); на арках — ответы.
    } else if (row.kind == 'scale') {
      double toX(double v) => ((v - row.min) / (row.max - row.min) * 2 - 1) * _lane;
      group.add(_boxNode(2 * _lane + .5, .07, .26, 0xe0e7ff, 0, .06, 0));
      final every = row.ticks.length <= 6 ? 1 : 2;
      for (var i = 0; i < row.ticks.length; i++) {
        final v = row.ticks[i];
        group.add(_boxNode(.06, .03, .62, 0x312e81, toX(v), .1, 0));
        if (i % every == 0 || i == row.ticks.length - 1) {
          group.add(
            _labels.node(_num((v * 10).roundToDouble() / 10), const _LabelSpec(background: 0x312e81, font: 120), w: 1.25, h: .62)
              ..position = vm.Vector3(toX(v), .75, .2),
          );
        }
      }
      for (final x in const [-(_lane + .35), _lane + .35]) {
        group.add(_boxNode(.16, 3.2, .16, 0x6366f1, x, 1.6, 0));
      }
      group.add(_boxNode(2 * _lane + .86, .16, .16, 0x6366f1, 0, 3.15, 0));
      // Вопрос шкалы — в карточке HUD, второй копии в сцене нет.
      // Флажок верного ответа — в корне ряда: ворота после проезда гаснут, а флажок остаётся.
      final flag = _boxNode(.12, 1.6, .12, 0x22c55e, toX(row.answer), .8, .05)..visible = false;
      art.flag = flag;
      root.add(flag);
    } else if (row.kind == 'operation' && course.mode == 'journey') {
      for (var i = 0; i < row.options.length; i++) {
        // Стена во всю полосу: цвет — знак операции, надпись — сама операция. Проезд разбивает только твою.
        final op = '${row.options[i]}';
        final lane = Node()..position = vm.Vector3((i - 1) * _lane, 0, 0);
        lane.add(_boxNode(2.3, 1.95, .34, _wall[op.isEmpty ? '' : op[0]] ?? _wall['×']!, 0, .97, 0, rough: .42, metal: .05));
        lane.add(_labels.node(op, const _LabelSpec(font: 150), w: 2.15, h: 1.08)..position = vm.Vector3(0, 1.02, .32));
        art.lanes[i - 1] = lane;
        group.add(lane);
      }
    } else if (row.kind == 'operation') {
      for (var i = 0; i < row.options.length; i++) {
        final op = '${row.options[i]}';
        final lane = Node()..position = vm.Vector3((i - 1) * _lane, 0, 0);
        if (op != '→') {
          lane.add(_tile(op, op.startsWith('−') ? _tileMinus : _tilePlus, 1.85));
        } else {
          lane.add(_boxNode(.6, .025, .12, 0x90a2c6, 0, -.02, 0));
        }
        group.add(lane);
      }
    } else if (row.kind == 'obstacle') {
      for (var i = 0; i < row.penalties.length; i++) {
        final damage = row.penalties[i];
        final lane = Node()..position = vm.Vector3((i - 1) * _lane, 0, 0);
        if (row.span > 0) {
          if (damage > 0) {
            for (final x in const [-.75, 0.0, .75]) {
              lane.add(_boxNode(.36, .025, .12, 0xdf5473, x, .01, row.span + .15));
            }
          }
        } else if (damage > 0) {
          lane.add(_boxNode(2.08, 1.15, 1.45, 0xa63c51, 0, .52, 0));
          for (final x in const [-.64, 0.0, .64]) {
            lane.add(_boxNode(.16, 1.08, .045, 0xffb18b, x, .55, .75, rotation: _rot(0, 0, -.45)));
          }
          lane.add(_boxNode(2.15, .12, 1.5, 0xf28b7d, 0, 1.13, 0));
          lane.add(
            _labels.node('−${_num(damage)}', const _LabelSpec(background: 0x742e40, ink: 0xffe7d7, font: 120), w: 1.85, h: .95)
              ..position = vm.Vector3(0, 1.52, .1),
          );
        } else {
          lane.add(_boxNode(1.85, .025, 1.55, 0x44615e, 0, -.02, 0));
        }
        group.add(lane);
      }
    } else if ((row.checkpoint || row.kind == 'gate') &&
        (widget.theme?.quietCheckpoints ?? false)) {
      final theme = widget.theme!;
      // Gentle markers span every lane: a breath cycle is not a lane test.
      group.add(_boxNode(6.8, .025, .15, theme.trail, 0, .015, 0));
      for (final side in [-1, 1]) {
        group.add(_boxNode(.46, .30, .46, theme.gateSign, side * 3.42, .12, 0));
        group.add(_boxNode(.19, .74, .19, theme.gate, side * 3.42, .56, 0));
        group.add(_boxNode(.37, .37, .37, theme.trail, side * 3.42, 1.05, 0));
      }
    } else if (row.checkpoint || row.kind == 'gate') {
      // Последняя черта — финиш: клетка в два ряда. Промежуточные — одна строка.
      final bands = row.id == course.rows.length - 1 ? 2 : 1;
      for (var r = 0; r < bands; r++) {
        for (var i = 0; i < 12; i++) {
          group.add(_boxNode(.6, .025, .8, (i + r).isOdd ? 0x202839 : 0xffffff, -3.3 + i * .6, .015 + r * .001, -r * .8));
        }
      }
    }
    // «= N» — в карточке HUD («Собери ровно N» со счётчиком), второй копии в сцене нет (UI-реф 06.11).
    final d = row.divider;
    if (d != null) {
      // Столб делит дорогу на время стопок: сторона выбрана там, где он начинается.
      final len = d.toDz - d.fromDz, z = -(d.fromDz + d.toDz) / 2;
      root.add(_boxNode(.24, 1.7, len, 0x6a45ff, 0, .8, z));
      root.add(_boxNode(.26, .1, len, 0x9d86ff, 0, 1.68, z));
    }
    final j = row.jump;
    if (j != null) {
      final ramp = Node()..position = vm.Vector3(j.lane * _lane, 0, j.launchOffset);
      ramp.add(_boxNode(2.2, .23, 2.5, 0x93ef13, 0, .12, 0, rotation: _rot(-.18, 0, 0)));
      for (final z in const [-.65, .35]) {
        for (final sign in const [-1.0, 1.0]) {
          ramp.add(_boxNode(.16, .035, .75, 0xffffff, sign * .22, .4, z, rotation: _rot(0, sign * .65, 0)));
        }
      }
      ramp.add(_labels.node('▲▲', const _LabelSpec(background: 0x45780c, font: 110), w: 1.3, h: .65)..position = vm.Vector3(0, 1, 0));
      root.add(ramp);
    }
    _world.add(root);
    return art;
  }

  void _syncRows(RoadCourse course, int nextRow) {
    // Один пройденный настил и шесть рядов впереди, не все 168.
    final drop = [
      for (final id in _rows.keys)
        if (id < nextRow - 1 || id >= nextRow + 6) id,
    ];
    for (final id in drop) {
      _world.remove(_rows.remove(id)!.root);
    }
    for (var i = math.max(0, nextRow - 1); i < math.min(course.rows.length, nextRow + 6); i++) {
      final existing = _rows[i], row = course.rows[i];
      if (existing != null && identical(existing.row, row)) continue;
      if (existing != null) _world.remove(existing.root);
      _rows[i] = _buildRow(course, row);
    }
  }

  _Finale _buildFinale(RoadCourse course) {
    final root = Node(), walls = finaleWalls(course), boss = course.finale?.boss != null;
    final total = finaleGap * (walls.length + 1) + 40;
    root.add(_boxNode(7.2, .55, total, 0xeef1f7, 0, -.32, -total / 2));
    final slabs = <Node>[];
    for (var i = 0; i < walls.length; i++) {
      final g = Node()..position = vm.Vector3(0, 0, -finaleGap * (i + 1));
      g.add(_boxNode(7.1, boss ? 3.4 : 2.3, boss ? 1.2 : .8, boss ? _guardColor : _ladder[i % _ladder.length], 0, boss ? 1.7 : 1.15, 0));
      g.add(
        _labels.node(_num(walls[i]), const _LabelSpec(font: 170), w: boss ? 4.8 : 3.8, h: boss ? 2.4 : 1.9)
          ..position = vm.Vector3(0, boss ? 1.8 : 1.25, boss ? 1.3 : 1.0),
      );
      root.add(g);
      slabs.add(g);
    }
    _world.add(root);
    return _Finale(root, slabs);
  }

  // ── Эффекты ────────────────────────────────────────────────────────────────────────────────────

  void _burst(double x, double y, double z, int rgb, int count, {double spread = 3.2, double lift = 4, double drift = 0}) {
    if (_reduced) return;
    final c = lin(rgb);
    for (var n = 0; n < count; n++) {
      final p = _sparks[_sparkNext];
      _sparkNext = (_sparkNext + 1) % _sparks.length;
      final a = _rng.nextDouble() * math.pi * 2;
      p
        ..life = .45 + _rng.nextDouble() * .45
        ..vx = math.cos(a) * spread * _rng.nextDouble()
        ..vz = math.sin(a) * spread * _rng.nextDouble() + drift
        ..vy = lift * (.4 + _rng.nextDouble())
        ..x = x
        ..y = y
        ..z = z;
      final shade = .75 + _rng.nextDouble() * .25;
      p.color = vm.Vector4(c.x * shade, c.y * shade, c.z * shade, 1);
    }
  }

  void _stepSparks(double dt) {
    var count = 0;
    for (final p in _sparks) {
      if (p.life <= 0) continue;
      p.life -= dt;
      p.vy -= 9 * dt;
      p.x += p.vx * dt;
      p.y = math.max(-.2, p.y + p.vy * dt);
      p.z += p.vz * dt;
      if (p.life <= 0) continue;
      _sparkGeometry.setInstance(count++, center: vm.Vector3(p.x, p.y, p.z), width: .15, height: .15, color: p.color);
    }
    _sparkGeometry.commit(count);
  }

  void _popup(String text, int ink, double x, {bool compact = false}) {
    final p = _popups.reduce((a, b) => a.life <= b.life ? a : b);
    _labels.set(p.node, text, _LabelSpec(ink: ink, font: 140));
    p
      ..life = compact ? RunnerAnswerCue.lifetime : .8
      ..y = 2.2;
    p.node
      ..visible = true
      ..position = vm.Vector3(x, 2.2, 0)
      ..scale = vm.Vector3.all(compact ? .72 : 1);
  }

  void _stepPopups(double dt) {
    for (final p in _popups) {
      if (p.life <= 0) continue;
      p.life -= dt;
      p.y += dt * 1.6;
      p.node.position = vm.Vector3(p.node.position.x, p.y, 0);
      final sprite = _Labels.spriteOf[p.node];
      if (sprite != null && sprite.material.colorTexture != null) {
        sprite.color = vm.Vector4(1, 1, 1, (p.life / .3).clamp(0, 1).toDouble());
      }
      if (p.life <= 0) p.node.visible = false;
    }
  }

  /// События ядра, случившиеся с прошлого кадра, — в искры и подписи. Смысл — из события, не из картинки.
  void _react(RoadCourse course, RoadState s) {
    if (s.events.length < _seenEvents) _seenEvents = 0;
    final hx = s.x * _lane;
    final lift = jumpHeight(s);
    for (final e in s.events.skip(_seenEvents)) {
      final d = e.data;
      final id = e.id;
      final lane = e.lane ?? 0;
      double n(String k) => (d[k] as num?)?.toDouble() ?? 0;
      void answerAt(double x, {double height = 1.2}) {
        final cue = runnerAnswerFeedback.cueFor(e);
        if (cue == null) return;
        _popup(cue.label, cue.right ? 0xbbf7d0 : 0xffd6dc, x, compact: true);
        _burst(x, height, 0, cue.right ? 0x22c55e : 0xff2d55, 8, spread: 2, lift: 3);
      }
      switch (e.type) {
        case 'pickup':
          final row = id == null ? null : course.rows[id];
          final value = n('value');
          if (d['part'] == true && row != null && row.recall) {
            final it = row.items[d['item'] as int];
            _popup(it.symbol ?? '', it.value > 0 ? 0xbbf7d0 : 0xffd6dc, hx);
            _burst(hx, .9, 0, it.value > 0 ? 0x14b8a6 : 0xff2d55, 8, spread: 2.4, lift: 3.2);
          } else if (d['part'] == true) {
            _popup(_num(value), 0xfde68a, hx);
            _burst(hx, .9, 0, _partColor, 6, spread: 2.4, lift: 3.2);
          } else {
            final good = value > 0;
            _popup('${good ? '+' : '−'}${_num(value.abs())}', good ? 0xdfe6ff : 0xffd6dc, hx);
            _burst(hx, .9 + lift, 0, good ? 0x5b6cff : 0xff2d55, good ? 6 : 12, spread: 2.4, lift: 3.2);
          }
        case 'answer':
          final art = _rows[id];
          art?.lanes[e.gateIndex ?? lane]?.visible = false;
          if (widget.answerParticles) {
            final x = e.gateIndex != null && art != null
                ? roadGateX(e.gateIndex!, art.row.options.length)
                : lane.toDouble();
            answerAt(x * _lane, height: 1.4);
          }
        case 'scale':
          _rows[id]?.flag?.visible = true;
          if (!widget.answerParticles) break;
          final delta = n('delta');
          if (delta == 0) {
            _popup('≈ 0', 0xe0e7ff, n('x') * _lane, compact: true);
          } else {
            answerAt(n('x') * _lane, height: 1);
          }
        case 'pickups':
          answerAt(hx);
        case 'gate':
          if (s.status == RoadStatus.running && widget.answerParticles) answerAt(hx);
        case 'operation':
          _rows[id]?.lanes[lane]?.visible = false;
          final op = '${d['operation']}';
          _popup(op, op.startsWith('−') ? 0xffd6dc : 0xdfe6ff, lane * _lane);
          _burst(lane * _lane, 1, 0, _wall[op.isEmpty ? '' : op[0]] ?? _wall['×']!, 26, spread: 4, lift: 5, drift: 6);
        case 'reserve':
          final op = '${d['op']}';
          if (d['action'] == 'pick') {
            _popup(op, 0xd0acff, hx);
            _burst(hx, 1, 0, _wall['×']!, 14, spread: 2.4, lift: 3.2);
          } else {
            _popup('$op → ${_num(n('after'))}', 0xd0acff, hx);
            _burst(hx, 1.4, 0, _wall['×']!, 40, spread: 4.5, lift: 6);
          }
        case 'obstacle':
          answerAt(lane * _lane, height: .8);
      }
    }
    _seenEvents = s.events.length;
  }

  // ── Кадр — перенос render(state, time, finaleT) ───────────────────────────────────────────────

  Node _paperBird() {
    const cobalt = 0x173777, blue = 0x367eae, gold = 0xffca72;
    final body = SphereGeometry(radius: .5, rings: 7, segments: 12);
    final beak = CylinderGeometry(bottomRadius: .17, topRadius: 0, radialSegments: 4, height: .4);
    Node contour(int color, double x, double y, double z, double sx, double sy, double sz) =>
        Node(mesh: Mesh(body, _mat(color, rough: .31, metal: .22)))
          ..scale = vm.Vector3(sx, sy, sz)
          ..position = vm.Vector3(x, y, z);
    final bird = Node()
      ..add(contour(cobalt, 0, .34, 0, .79, .67, 1.34))
      ..add(contour(blue, 0, .52, -.48, .53, .54, .56))
      ..add(contour(gold, 0, .58, -.57, .33, .19, .42))
      ..add(Node(mesh: Mesh(beak, _mat(gold, rough: .34, metal: .19)))
        ..position = vm.Vector3(0, .48, -.76)
        ..rotation = _rot(-math.pi / 2, 0, 0));
    for (final side in const [-1.0, 1.0]) {
      final wing = Node()..position = vm.Vector3(.21 * side, .44, -.05);
      wing.add(contour(blue, side * .34, .03, 0, .95, .17, .57));
      for (var i = 0; i < 4; i++) {
        final feather = contour(i == 0 ? gold : cobalt, side * (.63 - i * .14), 0, .27 + i * .08,
          .67 - i * .07, .13, .28);
        feather.rotation = _rot(.1, -.37 * side, 0);
        wing.add(feather);
      }
      _birdWings.add(wing);
      bird
        ..add(wing)
        ..add(contour(gold, .12 * side, .31, .61, .21, .13, .65)
          ..rotation = _rot(-.07, -.29 * side, 0));
    }
    return bird;
  }

  Node _cargoCrate() {
    final crate = Node()
      ..add(_boxNode(1.28, .74, .9, 0x764524, 0, .42, 0, rough: .65, metal: 0))
      ..add(_boxNode(1.36, .11, .97, 0xe4aa65, 0, .82, 0, rough: .56, metal: 0));
    for (final x in const [-.45, .45]) {
      crate.add(_boxNode(.12, .79, .05, 0xffcf79, x, .43, .46, rough: .43, metal: .2));
    }
    for (final y in const [.17, .42, .67]) {
      crate.add(_boxNode(1.06, .035, .03, 0xa97145, 0, y, .46, rough: .62, metal: 0));
    }
    return crate;
  }

  Node _slidingTile(int value) {
    final tile = Node()
      ..add(_boxNode(1.18, 1.03, .42, 0x475c82, 0, .54, 0, rough: .36, metal: .32))
      ..add(_boxNode(1.10, .95, .11, 0x77a6cd, 0, .54, .245, rough: .27, metal: .28))
      ..add(_boxNode(.94, .80, .055, value == 0 ? 0x334f71 : 0xd5eafe,
          0, .54, .316, rough: .31, metal: .04));
    if (value != 0) {
      tile.add(_numerals!.make('$value', 0x23354e)
        ..scale = vm.Vector3.all(.55)
        ..position = vm.Vector3(0, .23, .39));
    }
    return tile;
  }

  Node _sokobanWorker(bool pushing) {
    final worker = Node()
      ..add(_boxNode(.59, .52, .40, 0xd48335, 0, .63, .07))
      ..add(_boxNode(.49, .35, .43, 0x637184, 0, 1.05, .055))
      ..add(_boxNode(.59, .14, .49, 0xffc46d, 0, 1.28, .07))
      ..add(_boxNode(.43, .09, .12, 0x853f32, 0, 1.29, -.19))
      ..add(_boxNode(.47, .17, .18, 0x5d6474, 0, .7, .33));
    for (final side in [-1, 1]) {
      worker.add(_boxNode(.21, .35, .32, 0x364357, side * .16, .23, .06));
      worker.add(_boxNode(.18, .22, pushing ? .42 : .24, 0xc89157, side * .36, .66, pushing ? -.14 : .1));
    }
    if (pushing) worker.add(_cargoCrate()..position = vm.Vector3(0, 0, -.7));
    return worker;
  }

  (RunnerRoadAvatar, int, int, String)? _lastCarry;
  final _carryMeshes = <(RunnerRoadAvatar, int, int, String), Node>{};

  /// Shared mesh for a sixty-degree piece: flat radial sides, a curved outer
  /// crust, and real top and bottom faces. Layers use the same geometry.
  MeshGeometry? _foodSector;
  MeshGeometry _makeFoodSector() {
    final positions = <double>[], normals = <double>[], indices = <int>[];
    const segments = 10;
    const radius = .72;
    vm.Vector3 edge(int i, double y) {
      final a = (i / segments - .5) * math.pi / 3 * .94;
      return vm.Vector3(math.sin(a) * radius, y, math.cos(a) * radius);
    }
    void triangle(vm.Vector3 a, vm.Vector3 b, vm.Vector3 c, vm.Vector3 outward) {
      final n = (b - a).cross(c - a)..normalize();
      final flip = n.dot(outward) < 0;
      if (flip) n.negate();
      final index = positions.length ~/ 3;
      for (final pt in [a, b, c]) {
        positions.addAll([pt.x, pt.y, pt.z]);
        normals.addAll([n.x, n.y, n.z]);
      }
      indices.addAll(flip ? [index, index + 2, index + 1] : [index, index + 1, index + 2]);
    }
    void quad(vm.Vector3 a, vm.Vector3 b, vm.Vector3 c, vm.Vector3 d, vm.Vector3 normal) {
      triangle(a, b, c, normal);
      triangle(a, c, d, normal);
    }
    for (var i = 0; i < segments; i++) {
      triangle(vm.Vector3(0, 1, 0), edge(i, 1), edge(i + 1, 1), vm.Vector3(0, 1, 0));
      triangle(vm.Vector3.zero(), edge(i, 0), edge(i + 1, 0), vm.Vector3(0, -1, 0));
      quad(edge(i, 0), edge(i + 1, 0), edge(i + 1, 1), edge(i, 1), edge(i, 0) + edge(i + 1, 0));
    }
    for (final i in [0, segments]) {
      quad(vm.Vector3.zero(), edge(i, 0), edge(i, 1), vm.Vector3(0, 1, 0),
          vm.Vector3(i == 0 ? -1 : 1, 0, -.32));
    }
    return MeshGeometry.fromArrays(positions: Float32List.fromList(positions),
        normals: Float32List.fromList(normals), indices: indices);
  }

  Node _foodSlice(int topping, {required bool pizza}) {
    final slice = Node();
    void layer(double y, double thickness, int rgb, {double radius = 1}) {
      slice.add(Node(mesh: Mesh(_foodSector ??= _makeFoodSector(), _mat(rgb, rough: .56)))
        ..scale = vm.Vector3(radius, thickness, radius)
        ..position = vm.Vector3(0, y, 0));
    }
    void dot(double x, double z, double radius, double y, int rgb) {
      slice.add(Node(mesh: Mesh(
          CylinderGeometry(bottomRadius: radius, topRadius: radius * .93,
              radialSegments: 9, height: pizza ? .029 : .075),
          _mat(rgb, rough: .45)))
        ..position = vm.Vector3(x, y, z));
    }
    if (pizza) {
      layer(.015, .105, 0xbd753a);
      layer(.12, .048, 0xf9d783, radius: .94);
      dot(-.11, .42, .074, .179, topping);
      dot(.12, .49, .063, .179, topping);
      dot(.01, .25, .055, .179, topping);
      dot(.08, .33, .027, .184, 0x527a4c);
    } else {
      layer(.015, .16, 0xdfaa76);
      layer(.175, .058, 0xfff0d5);
      layer(.233, .15, 0xefc48d);
      layer(.383, .068, topping);
      dot(0, .47, .09, .492, topping);
      dot(-.058, .51, .027, .531, 0xffeee0);
    }
    return slice;
  }

  Node _foodTray(List<int> colors, {required bool pizza}) {
    final tray = Node();
    tray.add(Node(mesh: Mesh(
        CylinderGeometry(bottomRadius: .81, topRadius: .88, radialSegments: 30, height: .10),
        _mat(pizza ? 0x8e5434 : 0xf1e8d9, rough: .46)))
      ..position = vm.Vector3(0, .052, 0));
    for (final (i, color) in colors.take(6).indexed) {
      tray.add(_foodSlice(color, pizza: pizza)
        ..position = vm.Vector3(0, .1, 0)
        ..rotation = _rot(0, i * math.pi / 3, 0));
    }
    return tray;
  }

  Node _chessKnight(int tint) {
    final dark = tint == 0x55455e;
    final trim = dark ? 0xc59c63 : 0xb17540;
    Node tier(double bottom, double top, double h, double y, int color) =>
        Node(mesh: Mesh(CylinderGeometry(
          bottomRadius: bottom, topRadius: top, height: h, radialSegments: 24,
        ), _mat(color, rough: .33, metal: .18)))..position = vm.Vector3(0, y, 0);
    final shoulder = SphereGeometry(radius: .5, rings: 8, segments: 16);
    Node curved(double y, double z, double w, double h, double d, int color, {double pitch = 0}) =>
        Node(mesh: Mesh(shoulder, _mat(color, rough: .35, metal: .14)))
          ..position = vm.Vector3(0, y, z)
          ..scale = vm.Vector3(w, h, d)
          ..rotation = _rot(pitch, 0, 0);
    final knight = Node()
      ..add(tier(.67, .67, .12, .06, trim))
      ..add(tier(.63, .47, .26, .25, tint))
      ..add(tier(.50, .47, .12, .42, trim))
      ..add(curved(.80, .10, .79, 1.26, .72, tint, pitch: -.25))
      ..add(curved(1.27, -.12, .64, .72, .95, tint, pitch: -.42))
      ..add(curved(1.15, -.48, .53, .40, .65, tint, pitch: .06))
      ..add(curved(.98, .29, .57, 1.07, .29, trim, pitch: -.26));
    for (final side in [-1, 1]) {
      final ear = tier(.105, .014, .32, 1.66, tint)
        ..position = vm.Vector3(.17 * side, 1.66, -.05)
        ..rotation = _rot(-.22, 0, side * .22);
      knight.add(ear);
      knight.add(_boxNode(.045, .07, .085, dark ? 0xffce79 : 0x492d30, side * .306, 1.34, -.26, metal: 0));
    }
    // A slight three-quarter angle exposes the shape from the chase camera.
    knight.rotation = _rot(0, -.46, 0);
    return knight;
  }

  Node _waterDrop(int tint) {
    final body = SphereGeometry(radius: .48, rings: 10, segments: 16);
    return Node()
      ..add(Node(mesh: Mesh(body, _mat(tint, rough: .23, metal: .09)))
        ..position = vm.Vector3(0, .58, 0)
        ..scale = vm.Vector3(.9, 1.05, .85))
      ..add(Node(mesh: Mesh(body, _mat(tint, rough: .23, metal: .09)))
        ..position = vm.Vector3(0, .94, 0)
        ..scale = vm.Vector3(.53, .72, .53))
      ..add(Node(mesh: Mesh(body, _mat(0xaef0f8, rough: .27, metal: 0)))
        ..position = vm.Vector3(-.15, .76, .31)
        ..scale = vm.Vector3(.12, .21, .09));
  }

  Node _sortingBall(int tint) {
    final ball = SphereGeometry(radius: .55, rings: 14, segments: 24);
    return Node()
      ..add(Node(mesh: Mesh(ball, _mat(tint, rough: .28, metal: .14)))..position = vm.Vector3(0, .56, 0))
      ..add(Node(mesh: Mesh(ball, _mat(0xfff3d5, rough: .4, metal: 0)))
        ..position = vm.Vector3(-.23, .78, .435)
        ..scale = vm.Vector3(.14, .1, .055));
  }

  Node _traitMonster(int kind, int tint) {
    final body = kind ~/ 3, eyes = kind % 3 + 1;
    final bulb = SphereGeometry(radius: .5, rings: 12, segments: 18);
    final rubber = _mat(tint, rough: .43, metal: .06);
    final m = Node();
    if (body == 1) {
      m.add(_boxNode(.90, .90, .63, tint, 0, .59, .0, rough: .38));
    } else {
      m.add(Node(mesh: Mesh(bulb, rubber))
        ..position = vm.Vector3(0, .59, 0)
        ..scale = vm.Vector3(1.0, .96, .71));
    }
    if (body == 2) {
      final cone = CylinderGeometry(bottomRadius: .128, topRadius: .012,
          radialSegments: 6, height: .32);
      for (var i = 0; i < 9; i++) {
        final angle = math.pi * 2 * i / 9;
        m.add(Node(mesh: Mesh(cone, rubber))
          ..position = vm.Vector3(math.sin(angle) * .49, .59 + math.cos(angle) * .47, .01)
          ..rotation = _rot(0, 0, -angle));
      }
    }
    for (var i = 0; i < eyes; i++) {
      final x = (i - (eyes - 1) / 2) * .25;
      m
        ..add(Node(mesh: Mesh(bulb, _mat(0xfffbec, rough: .3, metal: 0)))
          ..position = vm.Vector3(x, .65, .38)
          ..scale = vm.Vector3(.22, .28, .13))
        ..add(Node(mesh: Mesh(bulb, _mat(0x242438, rough: .35, metal: 0)))
          ..position = vm.Vector3(x, .64, .46)
          ..scale = vm.Vector3(.098, .145, .078));
    }
    return m;
  }

  Node _mahjongToken(String face) {
    final tile = Node()
      ..add(_boxNode(.79, 1.05, .25, 0x318367, 0, .63, -.13, metal: .08))
      ..add(_boxNode(.83, 1.11, .15, 0xf5e5c3, 0, .63, .047, rough: .34));
    if (face.isNotEmpty) {
      tile.add(_labels.fixedSign(face, 0x325449)
        ..position = vm.Vector3(0, .63, .13)
        ..scale = vm.Vector3(.30, .88, 1));
    } else {
      tile.add(_boxNode(.29, .29, .04, 0x588f71, 0, .63, .14)
        ..rotation = _rot(0, 0, math.pi / 4));
    }
    return tile;
  }

  Node _scoutLens(int tint) {
    final arc = _halfTorus(.43, .083);
    final metal = _mat(0xd9a46a, rough: .33, metal: .34);
    final glass = SphereGeometry(radius: .445, rings: 12, segments: 24);
    return Node()
      ..add(_boxNode(.23, .64, .27, 0x564272, -.26, .34, 0)
        ..rotation = _rot(0, 0, -.49))
      ..add(_boxNode(.25, .14, .29, 0xd9a46a, -.35, .13, 0)
        ..rotation = _rot(0, 0, -.49))
      ..add(Node(mesh: Mesh(glass, _mat(tint, rough: .18, metal: .09)))
        ..position = vm.Vector3(0, .83, .01)
        ..scale = vm.Vector3(1, 1, .31))
      ..add(Node(mesh: Mesh(arc, metal))..position = vm.Vector3(0, .83, 0))
      ..add(Node(mesh: Mesh(arc, metal))
        ..position = vm.Vector3(0, .83, 0)
        ..rotation = _rot(0, 0, math.pi));
  }

  Node _klondikeCards(int load) {
    final faceId = load < 0 ? -1 : load % 52;
    final actualCount = load < 0 ? 1 : load ~/ 52 + 1;
    final visible = actualCount.clamp(1, 5);
    final stack = Node();
    for (var i = visible - 1; i >= 0; i--) {
      stack.add(_boxNode(.79, 1.05, .07, i == 0 ? 0xf8ead8 : 0xdacbb8,
          i * .080, .62 + i * .056, -i * .09));
      stack.add(_boxNode(.67, .91, .012, i == 0 && faceId >= 0 ? 0xfffcf2 : 0x30285c,
          i * .080, .62 + i * .056, .04 - i * .09));
    }
    if (faceId >= 0) {
      const ranks = ['A', '2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K'];
      const suits = ['♠', '♥', '♣', '♦'];
      final suit = faceId ~/ 13;
      stack
        ..add(_labels.fixedSign('${ranks[faceId % 13]}${suits[suit]}',
            suit.isOdd ? 0x9f254f : 0x252a49)
          ..scale = vm.Vector3(.32, .86, 1)
          ..position = vm.Vector3(0, .82, .064))
        ..add(_labels.fixedSign(suits[suit], suit.isOdd ? 0x9f254f : 0x252a49)
          ..scale = vm.Vector3(.19, .57, 1)
          ..position = vm.Vector3(0, .47, .065));
    } else {
      stack.add(_boxNode(.33, .33, .014, 0xd1a452, 0, .62, .053)
        ..rotation = _rot(0, 0, math.pi / 4));
    }
    return stack;
  }

  Node _shapeToken(int kind, int tint) {
    final square = (kind & 1) != 0;
    final size = (kind & 2) != 0 ? 1.04 : .67;
    final body = square
        ? CuboidGeometry(vm.Vector3(size, size, .28))
        : CylinderGeometry(bottomRadius: size / 2, topRadius: size / 2,
            height: .28, radialSegments: 28);
    final token = Node(mesh: Mesh(body, _mat(tint, rough: .32, metal: .12)))
      ..position = vm.Vector3(0, size / 2 + .10, 0);
    if (!square) token.rotation = _rot(math.pi / 2, 0, 0);
    return Node()
      ..add(_boxNode(size * .7, .08, .7, 0xe1c78f, 0, .04, 0))
      ..add(token);
  }

  Node _queueAnimal(int kind) {
    const cream = 0xffebcf, dark = 0x222132;
    const bodyColors = [0xffae51, 0xde783f, 0x956f63, 0x8c5741, 0x49b6cc,
      0x5ebcd9, 0xc2aab4, 0x8fa355, 0x6ba749, 0xefe5e9];
    if (kind < 0 || kind >= bodyColors.length) return _sortingBall(0xbad0af);
    if (kind == 8) return _sudokuAnimal(8);
    final color = bodyColors[kind];
    final face = SphereGeometry(radius: .5, rings: 10, segments: 16);
    Node oval(int tint, double x, double y, double z, double w, double h, double d) =>
        Node(mesh: Mesh(face, _mat(tint, rough: .51, metal: .02)))
          ..position = vm.Vector3(x, y, z)
          ..scale = vm.Vector3(w, h, d);
    final animal = Node();
    if (kind == 7) {
      animal.add(oval(0x52683e, 0, .43, -.22, 1.02, .74, 1.0));
    }
    if (kind == 0) {
      for (var i = 0; i < 10; i++) {
        final a = i * math.pi / 5;
        animal.add(oval(0xa45b30, math.cos(a) * .43, .69 + math.sin(a) * .38,
            .15, .36, .32, .36));
      }
    }
    animal
      ..add(oval(color, 0, .44, -.10, .76, .67, .76))
      ..add(oval(color, 0, .71, .25, kind == 4 ? .78 : .87, .64, .65));
    for (final side in const [-1.0, 1.0]) {
      if (kind == 1) {
        animal.add(Node(mesh: Mesh(CylinderGeometry(bottomRadius: .17,
          topRadius: .012, height: .37, radialSegments: 5), _mat(color, rough: .55)))
          ..position = vm.Vector3(side * .32, 1.05, .20)
          ..rotation = _rot(.05, 0, side * -.22));
      } else if (kind == 6) {
        animal.add(oval(color, side * .23, 1.11, .20, .23, .58, .24)
          ..rotation = _rot(.03, 0, side * -.18));
      } else if (kind == 3 || kind == 9) {
        animal.add(oval(kind == 9 ? dark : color, side * .34, .99, .23,
            .30, .32, .29));
      } else if (kind == 2 || kind == 4 || kind == 5 || kind == 7) {
        animal.add(oval(kind == 7 ? 0x647b46 : color, side * .43, .39, -.06,
            .39, .21, .54)..rotation = _rot(0, side * .34, 0));
      }
      animal
        ..add(oval(kind == 9 ? dark : cream, side * .20, .76, .515,
            kind == 2 ? .36 : .26, kind == 2 ? .37 : .27, .15))
        ..add(oval(kind == 9 ? cream : dark, side * .20, .77, .60,
            .105, .14, .07))
        ..add(oval(color, side * .23, .13, .32, .26, .19, .34));
    }
    if (kind == 4) {
      animal.add(oval(0x2b88a0, 0, .65, -.48, .20, .52, .20));
    }
    if (kind == 2 || kind == 5) {
      animal.add(oval(0xe99732, 0, .60, .62, .25, .14, .30));
    } else {
      animal
        ..add(oval(cream, 0, .58, .53, .38, .22, .21))
        ..add(oval(dark, 0, .63, .63, .10, .07, .065));
    }
    return animal;
  }

  Node _sudokuAnimal(int kind) {
    // The junior board uses these same four animals. Simple rounded meshes
    // keep their silhouettes readable at the hero's size on a phone.
    const dark = 0x263450, white = 0xfff4dc, black = 0x141c31;
    final shape = SphereGeometry(radius: .5, rings: 10, segments: 16);
    Node oval(int color, double x, double y, double z, double w, double h, double d) =>
        Node(mesh: Mesh(shape, _mat(color, rough: .43, metal: .06)))
          ..position = vm.Vector3(x, y, z)
          ..scale = vm.Vector3(w, h, d);
    final color = switch (kind) {0 => 0xeab16a, 8 => 0x76b853, 9 => 0x335476, 11 => 0xf198b2, _ => 0x8cd6ba};
    final animal = Node()
      ..add(oval(color, 0, .43, 0, .94, .79, .78))
      ..add(oval(kind == 9 ? white : color, 0, .31, .245, .62, .49, .34));
    for (final side in const [-1.0, 1.0]) {
      if (kind == 8) {
        animal.add(oval(color, side * .28, .95, .13, .43, .42, .43));
      } else if (kind == 0) {
        animal.add(Node(mesh: Mesh(CylinderGeometry(bottomRadius: .18, topRadius: .01,
          radialSegments: 5, height: .37), _mat(color, rough: .46, metal: 0)))
          ..position = vm.Vector3(side * .35, 1.04, 0)
          ..rotation = _rot(.08, 0, side * -.16));
        animal.add(oval(0xe68e95, side * .34, .99, .12, .15, .22, .11));
      } else if (kind == 11) {
        animal.add(oval(0xdc7197, side * .37, 1.0, -.02, .32, .37, .26)
          ..rotation = _rot(.14, 0, side * -.33));
      } else if (kind == 9) {
        animal.add(oval(dark, side * .46, .45, -.06, .33, .59, .4)
          ..rotation = _rot(.13, 0, side * .35));
      }
      animal.add(oval(kind == 9 ? 0xf4a43c : color, side * .25, .115, .38, .33, .15, .36));
    }
    animal.add(oval(color, 0, .75, .16, 1.02, .66, .69));
    final eyeY = kind == 8 ? .98 : .80;
    for (final side in const [-1.0, 1.0]) {
      final eyeX = side * (kind == 8 ? .27 : .21);
      animal
        ..add(oval(white, eyeX, eyeY, .435, .26, .28, .14))
        ..add(oval(black, eyeX, eyeY, .5, .13, .16, .11))
        ..add(oval(0xffffff, eyeX - .025, eyeY + .035, .55, .045, .047, .035));
    }
    if (kind == 11) {
      animal.add(oval(0xf780a0, 0, .61, .475, .55, .29, .28));
      for (final side in const [-1.0, 1.0]) {
        animal.add(oval(0xad4c6b, side * .11, .62, .605, .086, .095, .07));
      }
    } else if (kind == 9) {
      animal
        ..add(oval(white, 0, .58, .405, .66, .27, .20))
        ..add(oval(0xf4a43c, 0, .644, .53, .34, .14, .29));
    } else if (kind == 0) {
      animal
        ..add(oval(white, 0, .61, .47, .47, .24, .2))
        ..add(oval(0xad5869, 0, .66, .563, .15, .09, .09));
    } else {
      animal.add(oval(0x457b43, 0, .60, .475, .39, .055, .09));
    }
    return animal;
  }

  /// A real open hex nut: outer and inner walls, top/bottom shoulders and a
  /// bevel, rather than an opaque cylinder with a painted-on hole.
  Node _sortingNut(int tint) {
    final positions = <double>[], normals = <double>[], indices = <int>[];
    List<vm.Vector3> ring(double r, double y) => List.generate(6, (i) {
      final a = (i + .5) * math.pi / 3;
      return vm.Vector3(math.cos(a) * r, y, math.sin(a) * r);
    });
    final bottom = ring(.57, -.21), shoulder = ring(.64, -.14),
      crown = ring(.64, .14), top = ring(.55, .23),
      holeTop = ring(.30, .23), holeBottom = ring(.30, -.21);
    void quad(vm.Vector3 a, vm.Vector3 b, vm.Vector3 c, vm.Vector3 d, vm.Vector3 outward) {
      final normal = (b - a).cross(c - a)..normalize();
      final flip = normal.dot(outward) < 0;
      if (flip) normal.negate();
      final start = positions.length ~/ 3;
      for (final p in [a, b, c, d]) {
        positions.addAll([p.x, p.y, p.z]);
        normals.addAll([normal.x, normal.y, normal.z]);
      }
      indices.addAll(flip
        ? [start, start + 2, start + 1, start, start + 3, start + 2]
        : [start, start + 1, start + 2, start, start + 2, start + 3]);
    }
    for (var i = 0; i < 6; i++) {
      final j = (i + 1) % 6;
      final side = shoulder[i] + shoulder[j]..y = 0;
      quad(bottom[i], bottom[j], shoulder[j], shoulder[i], side);
      quad(shoulder[i], shoulder[j], crown[j], crown[i], side);
      quad(crown[i], crown[j], top[j], top[i], side + vm.Vector3(0, 1, 0));
      quad(top[i], top[j], holeTop[j], holeTop[i], vm.Vector3(0, 1, 0));
      quad(holeTop[i], holeTop[j], holeBottom[j], holeBottom[i], -side);
      quad(bottom[i], bottom[j], holeBottom[j], holeBottom[i], vm.Vector3(0, -1, 0));
    }
    final geometry = MeshGeometry.fromArrays(positions: Float32List.fromList(positions),
      normals: Float32List.fromList(normals), indices: indices);
    return Node()..add(Node(mesh: Mesh(geometry, _mat(tint, rough: .38, metal: .62)))
      ..rotation = _rot(.4, .14, -.12)
      ..position = vm.Vector3(0, .59, 0));
  }

  Node _hanoiDisc(int tint, int size) {
    final radius = .31 + .10 * size.clamp(1, 3);
    final disc = CylinderGeometry(bottomRadius: radius, topRadius: radius * .96,
      radialSegments: 24, height: .23);
    return Node()..add(Node(mesh: Mesh(disc, _mat(tint, rough: .42, metal: .12)))
      ..position = vm.Vector3(0, .5, 0))..rotation = _rot(.16, 0, 0);
  }

  void _frame(double dt) {
    if (isGameHeld()) dt = 0;
    final course = widget.course;
    final s = widget.state;
    if (!identical(course, _course)) _load(course);
    _time += dt;
    final avatar = widget.avatarOverride ?? widget.theme?.avatar ?? RunnerRoadAvatar.numeral;
    final bird = avatar == RunnerRoadAvatar.paperBird;
    final crate = avatar == RunnerRoadAvatar.cargoCrate;
    final figure = avatar != RunnerRoadAvatar.numeral;
    final colorCarry = figure && !bird && !crate;
    final sum = (widget.avatarNumber ?? jsRound(s.sum)).toDouble();
    final numberTint = widget.avatarTint ?? (sum < 0 ? _minusColor : _plusColor);
    final carried = (avatar, widget.avatarTint ?? _lastCarry?.$2 ?? 0x52d7e6,
      switch (avatar) {
        RunnerRoadAvatar.hanoiDisc => widget.avatarNumber ?? _lastCarry?.$3 ?? 1,
        RunnerRoadAvatar.slidingTile => widget.avatarNumber ?? 0,
        RunnerRoadAvatar.sudokuAnimal => widget.avatarNumber ?? -1,
        RunnerRoadAvatar.queueAnimal => widget.avatarNumber ?? -1,
        RunnerRoadAvatar.shapeToken => widget.avatarNumber ?? 0,
        RunnerRoadAvatar.klondikeCards => widget.avatarNumber ?? -1,
        RunnerRoadAvatar.traitMonster => widget.avatarNumber ?? 0,
        _ => 0,
      }, widget.avatarLabel ?? widget.avatarFoodColors.join(','));
    if (figure && (_digit == null || carried != _lastCarry)) {
      if (_digit != null) _hero.remove(_digit!);
      _digit = bird ? _paperBird() : crate ? _cargoCrate() : _carryMeshes.putIfAbsent(carried, () => switch (avatar) {
        RunnerRoadAvatar.sortingBall => _sortingBall(carried.$2),
        RunnerRoadAvatar.sortingNut => _sortingNut(carried.$2),
        RunnerRoadAvatar.hanoiDisc => _hanoiDisc(carried.$2, carried.$3),
        RunnerRoadAvatar.chessKnight => _chessKnight(carried.$2),
        RunnerRoadAvatar.sokobanWorker => _sokobanWorker(false),
        RunnerRoadAvatar.sokobanPush => _sokobanWorker(true),
        RunnerRoadAvatar.slidingTile => _slidingTile(carried.$3),
        RunnerRoadAvatar.sudokuAnimal => _sudokuAnimal(carried.$3),
        RunnerRoadAvatar.cakeSlice => _foodSlice(carried.$2, pizza: false),
        RunnerRoadAvatar.pizzaSlice => _foodSlice(carried.$2, pizza: true),
        RunnerRoadAvatar.cakeTray => _foodTray(widget.avatarFoodColors, pizza: false),
        RunnerRoadAvatar.pizzaTray => _foodTray(widget.avatarFoodColors, pizza: true),
        RunnerRoadAvatar.queueAnimal => _queueAnimal(carried.$3),
        RunnerRoadAvatar.shapeToken => _shapeToken(carried.$3, carried.$2),
        RunnerRoadAvatar.klondikeCards => _klondikeCards(carried.$3),
        RunnerRoadAvatar.scoutLens => _scoutLens(carried.$2),
        RunnerRoadAvatar.mahjongToken => _mahjongToken(carried.$4),
        RunnerRoadAvatar.traitMonster => _traitMonster(carried.$3, carried.$2),
        _ => _waterDrop(carried.$2),
      });
      _lastCarry = carried;
      _hero.add(_digit!);
    } else if (!figure && (_lastNumber != sum || _lastNumberTint != numberTint)) {
      if (_digit != null) _hero.remove(_digit!);
      _digit = _numerals!.make(_num(sum), numberTint);
      _hero.add(_digit!);
      _lastNumber = sum;
      _lastNumberTint = numberTint;
    }
    final won = s.status == RoadStatus.won && course.finale != null;
    final moving = (s.status == RoadStatus.running || won) && !isGameHeld();
    final finaleT = widget.finaleT;
    // Финал: число едет дальше по лестнице стен, пока пробивает.
    final along = won ? math.min(finaleDistance(course, s.sum), finaleT * finaleSpeed) : 0.0;
    final view = widget.guided && _reduced ? 0.0 : s.z + along;
    // В финале число съезжает на середину: четырёхзначное у края полосы уходило за край экрана.
    final hx = s.x * _lane * (won ? math.max(0, 1 - finaleT / .5) : 1);
    final hy = jumpHeight(s);
    final target = figure || widget.avatarNumber != null ? 1.0 : numberScale(s.sum);
    _visualScale = _reduced ? target : _visualScale + (target - _visualScale) * (1 - math.exp(-dt * 8));
    final size = (bird ? 1.38 : 1.12) * _visualScale * _compactScale;
    final dw = bird ? 2.5 : crate ? 1.4 : colorCarry ? 1.3 : RunnerNumerals.widthOf[_digit!]!;
    final fitted = fitRunnerNumeral(_viewport, width: dw, requested: size, laneX: hx, jump: hy);
    _digit!
      ..scale = vm.Vector3(fitted, fitted, figure ? fitted : math.min(fitted, .6))
      ..position = vm.Vector3(0, (bird ? .84 : .08) + (!_reduced && moving ? math.sin(_time * 3) * (bird ? .1 : .025) : 0), 0);
    if (bird) {
      final bank = !_reduced && moving ? (s.target - s.x).clamp(-1.0, 1.0) * -.48 : 0.0;
      final flap = !_reduced && moving ? .13 + math.sin(_time * 8) * .29 : .13;
      _digit!.rotation = _rot(0, bank * .32, bank);
      for (final (i, wing) in _birdWings.indexed) {
        wing.rotation = _rot(0, 0, (i == 0 ? -1 : 1) * flap);
      }
    }

    _syncRows(course, s.nextRow);
    if (widget.extendStagedTrack && course.rows.isNotEmpty) {
      final deck = _previewDeck ??= _buildPreviewDeck();
      deck
        ..position = vm.Vector3(0, 0, view - course.rows.last.z - .01)
        ..visible = course.rows.last.z - view < 90;
    } else {
      _previewDeck?.visible = false;
    }
    _react(course, s);
    for (final art in _rows.values) {
      final row = art.row;
      art.root
        ..position = vm.Vector3(0, 0, view - row.z)
        ..visible = row.z - view < 90;
      art.items.visible = (_market && row.kind == 'answer')
          ? row.id == s.nextRow
          : row.id >= s.nextRow || (row.kind == 'operation' && course.mode == 'journey');
      if (row.kind == 'pickups') {
        art.pickups.forEach((i, node) => node.visible = row.id != s.nextRow || !s.collected.contains(i));
      }
    }
    // Над числом — сколько частей уже взято в воротах «ровно N», пока их ряд впереди.
    final exactRow = s.nextRow < course.rows.length && course.rows[s.nextRow].exact != null ? course.rows[s.nextRow] : null;
    var text = '';
    if (exactRow != null && s.collected.isNotEmpty) {
      final got = s.collected.fold<double>(0, (a, i) => a + (exactRow.items[i].part ? exactRow.items[i].value : 0));
      text = '${_num(got)} / ${_num(exactRow.exact!.target)}';
    }
    if (text != _partText) {
      _partText = text;
      if (text.isNotEmpty) _labels.set(_counter, text, const _LabelSpec(background: 0x78350f, ink: 0xfef3c7, font: 120));
      _counter.visible = text.isNotEmpty && !widget.screenReadouts;
    }
    _counter.position = vm.Vector3(hx, 2.9 + hy, 0);
    // Пока впереди станция, страж прячется: крупная строка станции ложилась на его число.
    final stationAhead = course.rows.skip(s.nextRow).take(3).any((r) => (r.station != null || r.exact != null) && r.z - view <= 70);
    final g = _guard;
    if (g != null) {
      g.visible = !widget.screenReadouts && course.length - view >= 100 && !won && !stationAhead;
      g.position = vm.Vector3(0, 3.2 + (!_reduced ? math.sin(_time * 1.5) * .2 : 0), -52);
    }
    if (course.finale != null && _finale == null && course.length - view < 100) _finale = _buildFinale(course);
    final f = _finale;
    if (f != null) {
      f.root.position = vm.Vector3(0, 0, view - course.length);
      final broken = won ? finaleBroken(course, s.sum) : 0;
      final boss = course.finale?.boss != null;
      for (var i = 0; i < f.slabs.length; i++) {
        final slab = f.slabs[i];
        if (slab.visible && i < broken && along >= finaleGap * (i + 1) - .9) {
          slab.visible = false;
          _burst(0, 1.2, -.6, boss ? _guardColor : _ladder[i % _ladder.length], boss ? 60 : 30, spread: 5, lift: 6, drift: finaleSpeed);
        }
      }
      if (won && broken < f.slabs.length && along >= finaleDistance(course, s.sum) && _bump == 0) _bump = .001;
    }
    var hz = 0.0;
    if (_bump > 0) {
      _bump += dt;
      hz = !_reduced && _bump < .45 ? -math.sin(_bump / .45 * math.pi) * .35 : 0;
    }
    _hero
      ..visible = !widget.guided
      ..position = vm.Vector3(hx, hy, hz);
    _placeGuideAndRival();
    _placeTrackingArena();
    // Кольцо — по ширине числа; след тянется к камере за полосой, по которой число ехало.
    final rs = bird ? 1.04 : math.max(.85, dw * fitted * .62);
    _ring
      ..scale = vm.Vector3(rs, 1, rs * .8)
      ..position = vm.Vector3(0, .03 - hy, 0);
    final follow = moving ? math.min(1.0, dt * course.speed / .32) : 0.0;
    _trailX[0] = hx;
    for (var i = _trailX.length - 1; i > 0; i--) {
      _trailX[i] += (_trailX[i - 1] - _trailX[i]) * (_reduced ? 1 : follow);
    }
    for (var i = 0; i < _trail.length; i++) {
      final w = 1.25 - .45 * i / _trail.length;
      _trail[i]
        ..position = vm.Vector3(_trailX[i], -.025, .6 + i * .32)
        ..scale = vm.Vector3(w, 1, 1)
        ..visible = !widget.guided && (s.status != RoadStatus.ready || view > 0);
    }
    if (moving && dt > 0) {
      _stepSparks(dt);
      _stepPopups(dt);
    }
    for (final band in _env) {
      band.place(view);
    }
    // Море едет вместе с дорогой: сдвиг на остаток от периода ряби, плоскость всегда под кадром.
    _water.position = vm.Vector3(0, -1.6, 12 - _waterDepth / 2 + view % _waterPeriod);
    if (_animatedWater case final water?) {
      _waterFlow.offset.setValues((_time * .009) % 1, (_time * .021) % 1);
      water.normalTextureTransform = _waterFlow;
      if (_amberGlass case final PhysicallyBasedMaterial lamp) {
        lamp.emissiveStrength = 1.15 + .15 * math.sin(_time * 2.2);
      }
    }
    _startPlatform
      ..position = vm.Vector3(0, _market ? -.245 : -.22, view + 9)
      ..visible = view < 24;
  }

  void _placeTrackingArena() {
    final orbs = widget.trackingOrbs;
    if (orbs.isEmpty) {
      _trackerArena?.visible = false;
      return;
    }
    final arena = _trackerArena ??= () {
      final frame = Node()
        ..position = vm.Vector3(0, 2.55, -15.0)
        ..rotation = _rot(-.36, 0, 0);
      frame.add(_boxNode(5.38, 5.38, .23, 0x4f91aa, 0, 0, -.24, metal: .23));
      frame.add(_boxNode(5.15, 5.15, .15, 0x243550, 0, 0, -.12, rough: .7, metal: 0));
      for (final side in const [-1, 1]) {
        frame.add(_boxNode(5.28, .075, .09, 0x90d1df, 0, side * 2.57, -.015));
        frame.add(_boxNode(.075, 5.28, .09, 0x90d1df, side * 2.57, 0, -.015));
      }
      _world.add(frame);
      return frame;
    }();
    arena.visible = true;
    if (_trackingMeshes.isEmpty) {
      final sphere = SphereGeometry(radius: .31, rings: 14, segments: 24);
      final ring = _halfTorus(.36, .035);
      for (var i = 0; i < orbs.length; i++) {
        final root = Node();
        Node ball(int rgb) => Node(mesh: Mesh(sphere, _mat(rgb, rough: .24, metal: .18)));
        final normal = ball(0x6cc2ea);
        final picked = ball(0x73e5bd);
        final marked = Node()
          ..add(ball(0xf4bd62))
          ..add(Node(mesh: Mesh(ring, _mat(0xffdd92, rough: .26, metal: .34))))
          ..add(Node(mesh: Mesh(ring, _mat(0xffdd92, rough: .26, metal: .34)))
            ..rotation = _rot(0, 0, math.pi));
        final sign = _labels.node(String.fromCharCode(65 + i),
          const _LabelSpec(background: 0x213550, font: 144), w: .47, h: .31)
          ..position = vm.Vector3(0, -.40, .33);
        root
          ..add(normal)
          ..add(marked)
          ..add(picked)
          ..add(sign);
        arena.add(root);
        _trackingMeshes.add((root: root, normal: normal, marked: marked, picked: picked, sign: sign));
      }
    }
    for (final (i, orb) in orbs.indexed) {
      final mesh = _trackingMeshes[i];
      mesh.root.position = vm.Vector3((orb.x - .5) * 4.6, (.5 - orb.y) * 4.6, .35);
      mesh.marked.visible = orb.marked;
      mesh.picked.visible = !orb.marked && orb.picked;
      mesh.normal.visible = !orb.marked && !orb.picked;
      mesh.sign.visible = orb.label.isNotEmpty;
    }
  }

  void _placeGuideAndRival() {
    if (widget.guide case final cue? when _viewport.height > 1) {
      final orb = _guideOrb ??= () {
        final node = Node(mesh: Mesh(
          SphereGeometry(radius: 1, rings: 12, segments: 20),
          PhysicallyBasedMaterial()
            ..baseColorFactor = vm.Vector4(.12, .63, .34, 1)
            ..emissiveFactor = vm.Vector4(.13, .48, .27, 1)
            ..emissiveStrength = 1.25
            ..roughnessFactor = .29,
        ))..shadowCastingMode = ShadowCastingMode.off;
        _world.add(node);
        return node;
      }();
      // Project the source exercise's screen-space movement onto a plane in
      // front of the actual scene camera. Keep the orb at constant depth.
      const depth = 15.0;
      final cone = math.tan(runnerFov(_viewport) / 2) * depth;
      final x = cue.x * cone * _viewport.width / _viewport.height;
      final y = cue.y * cone;
      final radius = cone * cue.diameter / _viewport.height;
      orb
        ..visible = true
        ..position = vm.Vector3(x, 8.2 - .364 * depth + .931 * y,
            11 - .931 * depth - .364 * y)
        ..scale = vm.Vector3.all(radius);
    } else {
      _guideOrb?.visible = false;
    }
    if (widget.rivalLead case final lead?) {
      final rival = _rival ??= () {
        final node = _sortingBall(0xec7669);
        _world.add(node);
        return node;
      }();
      rival
        ..visible = lead >= -7
        ..position = vm.Vector3(_lane * .72, .13, -lead * 1.5 - 1.8);
    } else {
      _rival?.visible = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_broken) return widget.fallback;
    _reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth, h = c.maxHeight;
        _viewport = Size(w, h);
        _compactScale = h < 360 ? 1.35 : 1;
        if (!_ready) return ColoredBox(key: const Key('nr-road-3d-loading'), color: numberRunWater, child: const SizedBox.expand());
        // Высокий портретный экран — шире угол, чтобы три полосы выбора читались целиком (как в вебе).
        // Сверх веба: на очень высоком экране (iPhone, Android 9:20) трёхзначное число на крайней полосе
      // уходило за край (кадр стенда 06.11) — угол расширяется, пока в кадр не входят ±4,8 единицы
      // на глубине числа (12,9 по оси взгляда): вся дорога 7,2 и край числа на полосе ±1 с запасом.
      final fov = runnerFov(_viewport);
        return SceneView(
          scene,
          key: const Key('nr-road-3d'),
          camera: PerspectiveCamera(fovRadiansY: fov, position: vm.Vector3(0, 8.2, 11), target: vm.Vector3(0, 0, -10)),
          warmUp: widget.onReady != null,
          onTick: (_, dt) {
            _frame(math.max(0, math.min(.1, dt)));
            if (!_notifiedReady && widget.onReady != null) {
              _notifiedReady = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) widget.onReady?.call();
              });
            }
          },
        );
      },
    );
  }
}

/// Полоса окружения: [count] мест с шагом [period] по каждой стороне, едут к камере и уходят в начало.
class _EnvBand {
  _EnvBand(this.period, this.count, Node Function(int i, double side) make) {
    for (final side in const [-1.0, 1.0]) {
      for (var i = 0; i < count; i++) {
        nodes.add(make(i, side));
        _base.add(i * period + (side > 0 ? period / 2 : 0));
      }
    }
  }

  final double period;
  final int count;
  final List<Node> nodes = [];
  final List<double> _base = [];

  void place(double view) {
    final loop = period * count;
    for (var i = 0; i < nodes.length; i++) {
      nodes[i].position = vm.Vector3(0, 0, (_base[i] + view) % loop - (loop - 14));
    }
  }
}

class _Finale {
  _Finale(this.root, this.slabs);
  final Node root;
  final List<Node> slabs;
}
