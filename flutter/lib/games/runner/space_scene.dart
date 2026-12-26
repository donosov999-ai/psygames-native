import 'dart:math' as math;

import 'package:flutter/material.dart' hide Material;
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../mental_rotation/geometry.dart' show Shape;
import 'pilot_run.dart';
import 'orbit_geometry.dart';
import 'runner_cues.dart';

/// Only presentation: moving the artwork does not change hits or flight state.
class RunnerSpaceScene extends StatefulWidget {
  const RunnerSpaceScene({
    super.key,
    required this.run,
    this.cues = const [],
    required this.onReady,
    required this.onError,
  });

  final SpaceRun run;
  final List<RunnerCue> cues;
  final VoidCallback onReady;
  final VoidCallback onError;

  @override
  State<RunnerSpaceScene> createState() => _RunnerSpaceSceneState();
}

class _RunnerSpaceSceneState extends State<RunnerSpaceScene> {
  late final Scene _scene;
  bool _sceneInitialized = false;
  final _world = Node()..scale = vm.Vector3(-1, 1, 1);
  final _ship = Node();
  final _targets = <Node>[];
  final _bolts = <Node>[];
  final _stars = <(Node, double, double, double)>[];
  final _structures = <(Node, double)>[];
  final _gates = <(Node, double, int)>[];
  final _bonuses = <Node>[];
  final _exhaust = <Node>[];
  final _wingRig = <(Node, double, double, double)>[];
  final _hitBloom = <Node>[];
  final _hitDepth = <int, double>{};
  final _cueBursts = <RunnerCueKind, _OrbitCueBurst>{};
  int _lastCue = 0;
  double _lastRunDepth = 0;
  bool _reduced = false;
  bool _ready = false;
  bool _notifiedReady = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(RunnerSpaceScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.run.depth < _lastRunDepth ||
        !identical(widget.run, oldWidget.run)) {
      for (final burst in _cueBursts.values) {
        burst.location = null;
        burst.root.visible = false;
      }
      if (!identical(widget.run, oldWidget.run)) _lastCue = 0;
    }
    for (final cue in widget.cues) {
      if (cue.id <= _lastCue) continue;
      _lastCue = cue.id;
      final burst = _cueBursts[cue.kind];
      if (burst == null || cue.location == null) continue;
      burst
        ..location = cue.location
        ..startedAt = widget.run.depth;
    }
  }

  @override
  void dispose() {
    if (_sceneInitialized) _scene.dispose();
    super.dispose();
  }

  vm.Vector4 _color(double r, double g, double b) => vm.Vector4(r, g, b, 1);
  Material _paint(double r, double g, double b) => PhysicallyBasedMaterial()
    ..baseColorFactor = _color(r, g, b)
    ..roughnessFactor = .45
    ..metallicFactor = .22;
  Material _glow(double r, double g, double b) => PhysicallyBasedMaterial()
    ..baseColorFactor = _color(r, g, b)
    ..emissiveFactor = _color(r, g, b)
    ..emissiveStrength = 2.2;

  Node _mesh(
    Geometry geometry,
    Material material,
    double x,
    double y,
    double z,
  ) => Node(mesh: Mesh(geometry, material))..position = vm.Vector3(x, y, z);

  Future<void> _load() async {
    try {
      await Scene.initializeStaticResources();
      if (!mounted) return;
      _scene = Scene()
        ..skybox = Skybox(
          GradientSkySource()
            ..zenithColor = vm.Vector3(.004, .012, .027)
            ..horizonColor = vm.Vector3(.008, .042, .075)
            ..groundColor = vm.Vector3(.005, .015, .031),
        )
        ..directionalLight = DirectionalLight(
          direction: vm.Vector3(-5, -11, -8)..normalize(),
          intensity: 2.25,
          castsShadow: false,
        );
      _sceneInitialized = true;
      _scene.postProcess.bloom
        ..enabled = true
        ..threshold = 1
        ..intensity = .25;
      _scene.add(_world);
      _world.add(_ship);
      final planet = Node()
        ..position = vm.Vector3(23, 21, -118)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -.26)
        ..add(
          _mesh(
            SphereGeometry(radius: 19, segments: 38, rings: 24),
            PhysicallyBasedMaterial(baseColorTexture: orbitPlanetSurface())
              ..roughnessFactor = .83
              ..emissiveFactor = vm.Vector4(.012, .048, .075, 1)
              ..emissiveStrength = .65,
            0,
            0,
            0,
          ),
        )
        ..add(
          _mesh(
            RingGeometry(innerRadius: 23, outerRadius: 25, segments: 64),
            UnlitMaterial()..baseColorFactor = _color(.25, .35, .49),
            0,
            0,
            0,
          )..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), .49),
        );
      _world.add(planet);

      final hull = _paint(.64, .72, .74)..doubleSided = true;
      final metal = _paint(.09, .15, .21)..doubleSided = true;
      final accent = _paint(.76, .29, .055)..doubleSided = true;
      final canopy = PhysicallyBasedMaterial()
        ..baseColorFactor = _color(.024, .16, .32)
        ..roughnessFactor = .14
        ..metallicFactor = .36
        ..emissiveFactor = _color(.013, .052, .089)
        ..emissiveStrength = .42;
      final ice = _glow(.09, .64, 1);
      final gold = _glow(1, .48, .07);
      final pod = orbitLoft([
        (-.39, .10, .12, 0),
        (-.15, .24, .20, 0),
        (.58, .22, .195, 0),
        (.74, .19, .18, 0),
      ]);
      final hullMesh = orbitLoft([
        (-1.73, .04, .06, -.07),
        (-1.27, .23, .15, -.025),
        (-.65, .42, .29, .02),
        (.05, .54, .35, .0),
        (.73, .46, .29, .0),
        (.99, .31, .21, -.02),
      ]);
      final flame = orbitLoft([
        (-.12, .14, .14, 0),
        (.37, .12, .12, 0),
        (1.23, .072, .072, 0),
        (2.44, .01, .01, 0),
      ], sides: 10);
      final jet = _glow(.03, .52, .87)..doubleSided = true;
      final nav = CuboidGeometry(vm.Vector3(.17, .028, .32));
      _ship
        ..add(_mesh(hullMesh, hull, 0, 0, 0))
        ..add(
          _mesh(
            orbitLoft([
              (-1.67, .02, .02, 0),
              (-1.06, .28, .11, 0),
              (.4, .38, .08, 0),
            ]),
            metal,
            0,
            -.15,
            .03,
          ),
        )
        ..add(
          _mesh(
            CuboidGeometry(vm.Vector3(.15, .052, .48)),
            accent,
            0,
            .321,
            .39,
          ),
        )
        ..add(
          _mesh(
            SphereGeometry(radius: .37, segments: 16, rings: 10),
            canopy,
            0,
            .24,
            -.38,
          )..scale = vm.Vector3(.82, .64, 1.71),
        );
      for (final side in [-1.0, 1.0]) {
        final wingMesh = orbitWing(side);
        for (final tier in [-1.0, 1.0]) {
          final spread = tier > 0 ? .48 : -.62;
          final wing = Node()
            ..position = vm.Vector3(0, tier * .16, tier > 0 ? -.08 : .28)
            ..rotation = vm.Quaternion.axisAngle(
              vm.Vector3(0, 0, 1),
              side * spread,
            )
            ..scale = vm.Vector3(tier > 0 ? 1 : .87, 1, tier > 0 ? 1 : .83)
            ..add(_mesh(wingMesh, tier > 0 ? hull : metal, 0, 0, 0))
            ..add(_mesh(nav, accent, side * 1.37, .042, .64))
            ..add(_mesh(nav, tier > 0 ? ice : gold, side * 1.71, -.01, .72))
            ..add(_mesh(pod, metal, side * .87, .015, .44))
            ..add(
              _mesh(
                orbitLoft([(-.06, .16, .16, 0), (.06, .135, .135, 0)]),
                ice,
                side * .87,
                .015,
                1.18,
              ),
            );
          final thrust = _mesh(flame, jet, side * .87, .015, 1.20);
          _exhaust.add(thrust);
          wing.add(thrust);
          _wingRig.add((wing, side, spread, tier));
          _ship.add(wing);
        }
      }
      _buildRefinery(metal, accent, ice, gold);
      final targetMesh = SphereGeometry(radius: 1, segments: 6, rings: 4);
      final targetLight = _glow(.07, .85, .62);
      final targetShell = _paint(.06, .43, .36);
      final rock = _paint(.66, .17, .19);
      final rim = orbitLoft([
        (-.36, .26, .16, 0),
        (.15, .37, .22, 0),
        (.43, .21, .14, 0),
      ]);
      for (final target in widget.run.level.targets) {
        final node = Node()
          ..add(
            _mesh(targetMesh, target.hazard ? rock : targetShell, 0, 0, 0)
              ..scale = vm.Vector3(.82, .90, .73),
          );
        if (!target.hazard) {
          node
            ..add(_mesh(rim, targetLight, 0, 0, .38))
            ..add(
              _mesh(
                  RingGeometry(
                    innerRadius: .51,
                    outerRadius: .64,
                    segments: 24,
                  ),
                  targetLight,
                  0,
                  0,
                  .55,
                )
                ..rotation = vm.Quaternion.axisAngle(
                  vm.Vector3(1, 0, 0),
                  math.pi / 2,
                ),
            );
          for (final side in [-1.0, 1.0]) {
            node
              ..add(
                _mesh(rim, metal, side * .66, 0, .12)
                  ..rotation = vm.Quaternion.axisAngle(
                    vm.Vector3(0, 1, 0),
                    side * .55,
                  ),
              )
              ..add(_mesh(nav, targetLight, side * .85, .04, .37));
          }
        } else {
          node.add(
            _mesh(targetMesh, gold, 0, 0, .64)..scale = vm.Vector3.all(.26),
          );
        }
        node.scale = vm.Vector3.all(target.radius);
        _targets.add(node);
        _world.add(node);
        final bloom =
            _mesh(
                RingGeometry(innerRadius: .7, outerRadius: .8, segments: 28),
                gold,
                0,
                0,
                0,
              )
              ..rotation = vm.Quaternion.axisAngle(
                vm.Vector3(1, 0, 0),
                math.pi / 2,
              )
              ..visible = false;
        _hitBloom.add(bloom);
        _world.add(bloom);
      }
      _buildCheckpoints(hull, metal, ice, gold, targetLight);
      _buildCueBursts();
      final shotGeometry = CuboidGeometry(vm.Vector3(.075, .075, 1.35));
      // Fixed pool: shots leave the visible world, then their nodes are reused
      // instead of rebuilding geometry or adding more Scene objects.
      for (var i = 0; i < 16; i++) {
        final node = _mesh(shotGeometry, gold, 0, 0, 0)..visible = false;
        _bolts.add(node);
        _world.add(node);
      }

      final rng = math.Random(821);
      final star = CuboidGeometry(vm.Vector3(.07, .07, .32));
      final stardust = UnlitMaterial()..baseColorFactor = _color(.59, .70, 1);
      final distant = UnlitMaterial()..baseColorFactor = _color(.41, .27, .84);
      for (var i = 0; i < 92; i++) {
        final x = (rng.nextDouble() - .5) * 100;
        final y = (rng.nextDouble() - .5) * 68;
        final z = rng.nextDouble() * 130;
        if (x.abs() < 5 && y.abs() < 3) continue;
        final node = _mesh(star, i % 5 == 0 ? distant : stardust, x, y, -z)
          ..scale = vm.Vector3.all(.6 + rng.nextDouble() * 2.8);
        _stars.add((node, x, y, z));
        _world.add(node);
      }
      _frame();
      setState(() => _ready = true);
    } catch (e, stack) {
      debugPrint('Native runner flight scene: $e\n$stack');
      if (mounted) widget.onError();
    }
  }

  void _buildCueBursts() {
    final rim = RingGeometry(innerRadius: .86, outerRadius: 1, segments: 36);
    final spark = SphereGeometry(radius: .09, segments: 5, rings: 3);
    for (final (kind, r, g, b) in const [
      (RunnerCueKind.gateCorrect, .18, .94, .53),
      (RunnerCueKind.gateWrong, 1.0, .22, .23),
      (RunnerCueKind.pointsPickup, 1.0, .61, .15),
      (RunnerCueKind.shieldPickup, .23, .68, 1.0),
    ]) {
      final mat = UnlitMaterial()
        ..alphaMode = AlphaMode.blend
        ..baseColorFactor = vm.Vector4(r, g, b, 1);
      final ring = _mesh(rim, mat, 0, 0, 0)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2);
      final root = Node()..visible = false;
      final sparks = [for (var i = 0; i < 8; i++) _mesh(spark, mat, 0, 0, .02)];
      root.add(ring);
      for (final node in sparks) {
        root.add(node);
      }
      _world.add(root);
      _cueBursts[kind] = _OrbitCueBurst(root, ring, mat, sparks);
    }
  }

  void _frameCues(SpaceRun run) {
    for (final entry in _cueBursts.entries) {
      final burst = entry.value;
      final pickup =
          entry.key == RunnerCueKind.pointsPickup ||
          entry.key == RunnerCueKind.shieldPickup;
      final t =
          (run.depth - burst.startedAt) /
          (SpaceRun.speed * (pickup ? .48 : .59));
      final location = burst.location;
      if (_reduced || location == null || t < 0 || t >= 1) {
        burst.root.visible = false;
        if (t >= 1) burst.location = null;
        continue;
      }
      final ease = 1 - (1 - t) * (1 - t);
      burst.root
        ..visible = true
        ..position = vm.Vector3(
          pickup ? location.x + (run.x - location.x) * ease : location.x,
          pickup ? location.y + (run.y - location.y) * ease : location.y,
          pickup
              ? (run.depth - location.depth) * (1 - ease) + .3
              : run.depth - location.depth + .24,
        );
      final radius = pickup ? (.33 + t * .48) : (1 + t * .9);
      burst.ring.scale = vm.Vector3.all(radius);
      burst.material.baseColorFactor.w = (1 - t) * (1 - t);
      for (final (i, spark) in burst.sparks.indexed) {
        final a = i * math.pi * 2 / burst.sparks.length + t * .28;
        final spread = radius + .5 * ease;
        spark
          ..position = vm.Vector3(
            math.cos(a) * spread,
            math.sin(a) * spread,
            .07 + t * .48,
          )
          ..scale = vm.Vector3.all(1 - t * .63);
      }
    }
    _lastRunDepth = run.depth;
  }

  void _buildRefinery(
    Material metal,
    Material accent,
    Material ice,
    Material gold,
  ) {
    final armor = _paint(.115, .19, .24)..doubleSided = true;
    final hardpoints = _paint(.29, .36, .41)..doubleSided = true;
    final panels = CuboidGeometry(vm.Vector3(1.7, 2.4, 5.8));
    final flank = CuboidGeometry(vm.Vector3(.23, .66, 3.2));
    final panelLight = CuboidGeometry(vm.Vector3(.095, .16, .9));
    final stringer = CuboidGeometry(vm.Vector3(.24, .24, 5.9));
    final joint = CuboidGeometry(vm.Vector3(.26, .42, 1.65));
    final support = CuboidGeometry(vm.Vector3(.27, 1.7, .22));
    final gearbox = orbitLoft([
      (-3, .65, .65, 0),
      (-2.1, .95, .94, 0),
      (2.2, .95, .94, 0),
      (3.2, .72, .7, 0),
    ]);
    const spans = [(0.13, 1.42), (2.05, 1.10), (3.34, 1.18), (5.22, .92)];
    final ribs = [for (final (start, span) in spans) orbitSector(start, span)];
    final strips = [
      for (final (start, span) in spans)
        orbitSector(
          start + .12,
          span - .24,
          radius: 7.51,
          width: .08,
          depth: .45,
        ),
    ];
    for (final (i, depth) in const [18.0, 60.0, 126.0, 184.0, 215.0].indexed) {
      final ring = Node()
        ..rotation = vm.Quaternion.axisAngle(
          vm.Vector3(0, 0, 1),
          i.isEven ? .13 : -.32,
        );
      for (final (j, mesh) in ribs.indexed) {
        ring
          ..add(_mesh(mesh, i.isEven ? metal : armor, 0, 0, 0))
          ..add(_mesh(strips[j], i.isEven ? ice : gold, 0, 0, .15));
        final (start, span) = spans[j];
        for (var seam = 1; seam <= 4; seam++) {
          final a = start + span * seam / 5;
          ring.add(
            _mesh(
                joint,
                hardpoints,
                8.08 * math.cos(a),
                8.08 * math.sin(a),
                .09,
              )
              ..rotation = vm.Quaternion.axisAngle(
                vm.Vector3(0, 0, 1),
                a - math.pi / 2,
              ),
          );
        }
      }
      _structures.add((ring, depth));
      _world.add(ring);
    }
    for (final (i, depth) in const [
      8.0,
      22.0,
      37.0,
      65.0,
      81.0,
      115.0,
      135.0,
      151.0,
      176.0,
      200.0,
    ].indexed) {
      for (final side in [-1.0, 1.0]) {
        final x = side * (7.2 + i % 3 * .9);
        final y = (i % 3 - 1) * 2.4 + side * .43;
        final body = Node()
          ..add(_mesh(gearbox, metal, x + side * 1.1, y + 1.09, 0))
          ..add(_mesh(panels, i.isEven ? armor : metal, x, y, 0))
          ..add(_mesh(flank, accent, x - side * .83, y + .55, 0))
          ..add(_mesh(stringer, metal, x - side * .8, y - .95, 0));
        for (final z in [-1.8, 0.0, 1.8]) {
          body
            ..add(_mesh(panelLight, gold, x - side * .96, y + .54, z))
            ..add(_mesh(panelLight, ice, x - side * .96, y - .68, z))
            ..add(
              _mesh(support, hardpoints, x - side * .87, y - .08, z - .64)
                ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), .38),
            );
        }
        _world.add(body);
        _structures.add((body, depth + (side > 0 ? 6 : 0)));
      }
    }
  }

  Node _glyph(FlightGlyph form, Material material) {
    final g = Node();
    final (vertices, offset) = switch (form) {
      FlightGlyph.ring => (18, 0.0),
      FlightGlyph.diamond => (4, 0.0),
      FlightGlyph.triangle => (3, math.pi / 2),
    };
    final width = 2 * .37 * math.sin(math.pi / vertices);
    final mesh = CuboidGeometry(vm.Vector3(width + .035, .063, .053));
    for (var i = 0; i < vertices; i++) {
      final a = offset + (i + .5) * math.pi * 2 / vertices;
      final r = .37 * math.cos(math.pi / vertices);
      g.add(
        _mesh(mesh, material, math.cos(a) * r, math.sin(a) * r, 0)
          ..rotation = vm.Quaternion.axisAngle(
            vm.Vector3(0, 0, 1),
            a + math.pi / 2,
          ),
      );
    }
    return g;
  }

  Node _rotationFigure(
    Shape shape,
    Material material,
    MeshGeometry cube,
    MeshGeometry tile,
    Material rim,
  ) {
    double middle(int axis) =>
        (shape.map((c) => c[axis]).reduce(math.min) +
            shape.map((c) => c[axis]).reduce(math.max)) /
        2;
    final figure = Node();
    final mx = middle(0), my = middle(1), mz = middle(2);
    for (final c in shape) {
      // The surrounding orbital world flips X for steering. Undo that local
      // reflection before tilting the sculpture, so a foil stays a foil.
      final x = (mx - c[0]) * .43, y = (c[2] - mz) * .43, z = (my - c[1]) * .43;
      figure
        ..add(_mesh(cube, material, x, y, z))
        ..add(_mesh(tile, rim, x, y + .185, z));
    }
    figure.rotation =
        vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), -.36) *
        vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), .30);
    return figure;
  }

  void _buildCheckpoints(
    Material hull,
    Material metal,
    Material ice,
    Material gold,
    Material emerald,
  ) {
    const sides = 8;
    const radius = 1.20;
    final beam = CuboidGeometry(
      vm.Vector3(2 * radius * math.sin(math.pi / sides) + .05, .19, .19),
    );
    final trim = CuboidGeometry(
      vm.Vector3(2 * radius * math.sin(math.pi / sides) - .05, .038, .025),
    );
    final tablet = CuboidGeometry(vm.Vector3(.91, .84, .15));
    final rotationCube = CuboidGeometry(vm.Vector3(.375, .375, .375));
    final rotationTile = CuboidGeometry(vm.Vector3(.22, .02, .22));
    for (final (i, station) in widget.run.level.stations.indexed) {
      final set = Node();
      for (final (option, gate) in station.gates.indexed) {
        final node = Node()..position = vm.Vector3(gate.x, gate.y, 0);
        for (var side = 0; side < sides; side++) {
          final a = (side + .5) * math.pi * 2 / sides;
          final r = radius * math.cos(math.pi / sides);
          final x = math.cos(a) * r, y = math.sin(a) * r;
          final rot = vm.Quaternion.axisAngle(
            vm.Vector3(0, 0, 1),
            a + math.pi / 2,
          );
          node
            ..add(
              _mesh(beam, side.isOdd ? hull : metal, x, y, 0)..rotation = rot,
            )
            ..add(_mesh(trim, ice, x, y, .107)..rotation = rot);
        }
        if (station.rotation case final rotation?) {
          node.add(
            _rotationFigure(
              rotation.options[option].shape,
              gold,
              rotationCube,
              rotationTile,
              ice,
            )..position = vm.Vector3(0, 1.75, .25),
          );
        } else {
          node
            ..add(_mesh(tablet, metal, 0, 1.42, .16))
            ..add(
              _glyph(gate.glyph, gold)..position = vm.Vector3(0, 1.42, .252),
            );
        }
        set.add(node);
      }
      _gates.add((set, station.depth, i));
      _world.add(set);
    }
    final core = SphereGeometry(radius: .31, segments: 10, rings: 5);
    final halo = RingGeometry(innerRadius: .52, outerRadius: .62, segments: 16);
    for (final bonus in widget.run.level.bonuses) {
      final material = bonus.kind == FlightBonusKind.shield ? emerald : gold;
      final body = Node()
        ..add(_mesh(core, material, 0, 0, 0)..scale = vm.Vector3(.9, 1.18, .9))
        ..add(
          _mesh(halo, material, 0, 0, 0)
            ..rotation = vm.Quaternion.axisAngle(
              vm.Vector3(1, 0, 0),
              math.pi / 2,
            ),
        );
      _bonuses.add(body);
      _world.add(body);
    }
  }

  void _frame() {
    final run = widget.run;
    _frameCues(run);
    _ship
      ..position = vm.Vector3(run.x, run.y, 0)
      ..rotation = vm.Quaternion.axisAngle(
        vm.Vector3(0, 0, 1),
        _reduced ? 0 : (run.x - run.targetX).clamp(-1, 1) * .34,
      );
    for (final (i, jet) in _exhaust.indexed) {
      final pulse = _reduced
          ? 1.0
          : 1 + .17 * math.sin(run.depth * 1.82 + i * .82);
      jet.scale = vm.Vector3(1, 1, pulse);
    }
    var gateClearance = 0.0;
    if (!_reduced) {
      for (final checkpoint in run.level.stations) {
        final gap = (checkpoint.depth - run.depth).abs();
        gateClearance = math.max(
          gateClearance,
          (1 - gap / 5.6).clamp(0.0, 1.0),
        );
      }
    }
    for (final (wing, side, spread, tier) in _wingRig) {
      wing
        ..rotation = vm.Quaternion.axisAngle(
          vm.Vector3(0, 0, 1),
          side * (spread + tier * gateClearance * .18),
        )
        ..scale = vm.Vector3(
          (tier > 0 ? 1 : .87) * (1 - gateClearance * .28),
          1,
          tier > 0 ? 1 : .83,
        );
    }
    for (final (node, depth) in _structures) {
      final z = run.depth - depth;
      node
        ..position = vm.Vector3(0, 0, z)
        ..visible = z > -105 && z < 18;
    }
    for (final (node, depth, index) in _gates) {
      final z = run.depth - depth;
      node
        ..position = vm.Vector3(0, 0, z)
        ..visible = run.gateResults.length == index && z > -71 && z < 1;
    }
    for (final (i, bonus) in run.level.bonuses.indexed) {
      final z = run.depth - bonus.depth;
      _bonuses[i]
        ..visible = !run.collected.contains(i) && z > -50 && z < 1
        ..position = vm.Vector3(bonus.x, bonus.y, z)
        ..rotation = vm.Quaternion.axisAngle(
          vm.Vector3(0, 1, 0),
          _reduced ? 0 : run.depth * .21,
        );
    }
    for (final (index, target) in run.level.targets.indexed) {
      final z = run.depth - target.depth;
      _targets[index]
        ..visible = !run.resolved.contains(index) && z > -75
        ..position = vm.Vector3(target.x, target.y, z)
        ..rotation = vm.Quaternion.axisAngle(
          vm.Vector3(0, 0, 1),
          (_reduced ? 0.0 : run.depth * (target.hazard ? .11 : .019)) + index,
        );
      if (run.destroyed.contains(index)) {
        final start = _hitDepth.putIfAbsent(index, () => run.depth);
        final elapsed = run.depth - start;
        _hitBloom[index]
          ..visible = elapsed < 3 && !_reduced
          ..position = vm.Vector3(target.x, target.y, z)
          ..scale = vm.Vector3.all(.65 + elapsed * .58);
      } else {
        _hitDepth.remove(index);
        _hitBloom[index].visible = false;
      }
    }
    for (final (index, node) in _bolts.indexed) {
      node.visible = index < run.bolts.length;
      if (!node.visible) continue;
      final bolt = run.bolts[index];
      node.position = vm.Vector3(bolt.x, bolt.y, run.depth - bolt.depth);
    }
    for (final (node, x, y, z) in _stars) {
      node.position = vm.Vector3(x, y, (run.depth - z) % 130 - 125);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const ColoredBox(color: Color(0xff090c24));
    _reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return LayoutBuilder(
      builder: (context, bounds) {
        final aspect = bounds.maxWidth / math.max(bounds.maxHeight, 1);
        // Keep both extremes of X/Y (including the wings) inside the chase view.
        final fov = math.max(
          .85,
          2 * math.atan(5.7 / (13.5 * math.max(.25, aspect))),
        );
        return SceneView(
          _scene,
          key: const Key('runner-flight-3d'),
          warmUp: true,
          camera: PerspectiveCamera(
            fovRadiansY: fov,
            position: vm.Vector3(0, 4.15, 13.5),
            target: vm.Vector3(0, 1, -25),
          ),
          onTick: (_, _) {
            _frame();
            if (_notifiedReady) return;
            _notifiedReady = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) widget.onReady();
            });
          },
        );
      },
    );
  }
}

class _OrbitCueBurst {
  _OrbitCueBurst(this.root, this.ring, this.material, this.sparks);
  final Node root, ring;
  final UnlitMaterial material;
  final List<Node> sparks;
  RunnerCueLocation? location;
  double startedAt = 0;
}
