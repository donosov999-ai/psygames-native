import 'dart:math' as math;

const fruitWidth = 300.0;
const fruitHeight = 376.0;
const fruitLimit = 52.0;
const fruitSweepTiers = 3;

// Blackberry, plum, apricot, apple, pear, orange, pomegranate, kiwi, watermelon.
const fruitRadii = [12.0, 17.0, 22.0, 28.0, 34.0, 41.0, 49.0, 59.0, 70.0];

typedef Fruit = ({int id, int kind, double x, double y, double angle});
typedef FruitTurn = ({FruitBoard board, List<List<Fruit>> frames});

class FruitBoard {
  const FruitBoard(
    this.seed, {
    this.fruits = const [],
    this.score = 0,
    this.moves = 0,
    this.over = false,
  });

  final int seed, score, moves;
  final bool over;
  final List<Fruit> fruits;

  static int _next(int seed) => (1664525 * seed + 1013904223) & 0xffffffff;
  static int _draw(int seed) => (seed >> 20) % 4;

  int get ready => _draw(_next(seed));
  List<int> get upcoming {
    final second = _next(_next(seed));
    return [_draw(second), _draw(_next(second))];
  }

  double aim(double x) {
    final radius = fruitRadii[ready];
    return x.clamp(radius + 1, fruitWidth - radius - 1);
  }

  bool get hasSmallFruit => fruits.any((fruit) => fruit.kind < fruitSweepTiers);

  /// Remove berries, plums and apricots without advancing the queue or score.
  /// Surviving fruit settle under gravity without scoring incidental contact.
  FruitTurn? sweep() {
    if (!hasSmallFruit) return null;
    return _settle([
      for (final fruit in fruits)
        if (fruit.kind >= fruitSweepTiers) _Body(fruit),
    ], allowMerges: false);
  }

  FruitTurn? drop(double position) {
    if (over || !position.isFinite) return null;
    final bodies = fruits.map(_Body.new).toList();
    bodies.add(
      _Body((
        id: (moves + 1) * 256,
        kind: ready,
        x: aim(position),
        y: 26,
        angle: 0,
      )),
    );
    return _settle(bodies, allowMerges: true);
  }

  FruitTurn _settle(List<_Body> bodies, {required bool allowMerges}) {
    // Move numbers leave room for IDs created during cascades.
    var id = (moves + 1) * 256 + 1;
    var points = score;
    var quiet = 0;
    List<Fruit> frame() => [for (final body in bodies) body.snapshot];
    final frames = [frame()];
    for (var tick = 1; tick <= 300; tick++) {
      for (final body in bodies) {
        body.advance();
        body.bound();
      }
      var merged = false;
      for (var pass = 0; pass < 4; pass++) {
        for (var i = 0; i < bodies.length; i++) {
          final a = bodies[i];
          for (var j = i + 1; j < bodies.length; j++) {
            final b = bodies[j];
            final dx = b.x - a.x, dy = b.y - a.y;
            final distance = math.sqrt(dx * dx + dy * dy);
            final contact = a.radius + b.radius;
            if (distance > contact + .06) continue;
            if (allowMerges &&
                a.kind == b.kind &&
                a.kind < fruitRadii.length - 1) {
              final kind = a.kind + 1;
              final joined =
                  _Body((
                      id: id++,
                      kind: kind,
                      x: (a.x + b.x) / 2,
                      y: (a.y + b.y) / 2,
                      angle: 0,
                    ))
                    ..vx = (a.vx + b.vx) * .31
                    ..vy = (a.vy + b.vy) * .31;
              joined.bound();
              bodies[i] = joined;
              bodies.removeAt(j);
              points += (kind + 1) * (kind + 2) ~/ 2;
              merged = true;
              break;
            }
            if (distance >= contact) continue;
            a.separate(
              b,
              distance > .001 ? dx / distance : 1,
              distance > .001 ? dy / distance : 0,
              contact - distance,
            );
          }
        }
        for (final body in bodies) {
          body.bound();
        }
      }
      if (tick.isEven || merged) frames.add(frame());
      quiet = !merged && bodies.every((b) => b.vx.abs() < 5 && b.vy.abs() < 8)
          ? quiet + 1
          : 0;
      if (quiet >= 18) break;
    }
    final resting = frame();
    frames.add(resting);
    return (
      board: FruitBoard(
        allowMerges ? _next(seed) : seed,
        fruits: resting,
        score: points,
        moves: moves + (allowMerges ? 1 : 0),
        over: bodies.any((b) => b.y - b.radius < fruitLimit - 1),
      ),
      frames: frames,
    );
  }

  Map<String, Object?> toJson() => {
    'seed': seed,
    'score': score,
    'moves': moves,
    'over': over,
    'fruit': [
      for (final f in fruits) [f.id, f.kind, f.x, f.y, f.angle],
    ],
  };

  static FruitBoard? restore(Map<String, Object?>? json) {
    final seed = json?['seed'], score = json?['score'], moves = json?['moves'];
    final over = json?['over'], pieces = json?['fruit'];
    if (seed is! int ||
        seed < 0 ||
        seed > 0xffffffff ||
        score is! int ||
        score < 0 ||
        moves is! int ||
        moves < 0 ||
        over is! bool ||
        pieces is! List ||
        pieces.length > 110) {
      return null;
    }
    final fruits = <Fruit>[];
    final ids = <int>{};
    for (final piece in pieces) {
      if (piece is! List ||
          piece.length != 5 ||
          piece[0] is! int ||
          piece[1] is! int ||
          piece.skip(2).any((v) => v is! num || !v.isFinite)) {
        return null;
      }
      final id = piece[0] as int, kind = piece[1] as int;
      if (!ids.add(id) || kind < 0 || kind >= fruitRadii.length) return null;
      final x = (piece[2] as num).toDouble(), y = (piece[3] as num).toDouble();
      final radius = fruitRadii[kind];
      if (x < radius - .01 ||
          x > fruitWidth - radius + .01 ||
          y < -radius ||
          y > fruitHeight - radius + .01) {
        return null;
      }
      fruits.add((
        id: id,
        kind: kind,
        x: x,
        y: y,
        angle: (piece[4] as num).toDouble(),
      ));
    }
    return FruitBoard(
      seed,
      fruits: fruits,
      score: score,
      moves: moves,
      over: over,
    );
  }
}

/// Per-attempt helpers travel with the existing board draft. Old drafts don't
/// contain a checkpoint; they gain Undo only after the next actual action.
class FruitAttempt {
  const FruitAttempt(
    this.board, {
    this.sweepUsed = false,
    this.undoUsed = false,
    this.previous,
  });

  final FruitBoard board;
  final bool sweepUsed, undoUsed;
  final FruitBoard? previous;

  bool get canSweep => !sweepUsed && board.hasSmallFruit;
  bool get canUndo => !undoUsed && previous != null;

  FruitAttempt afterDrop(FruitBoard next) => _after(next);

  FruitAttempt? afterSweep(FruitBoard next) =>
      canSweep ? _after(next, swept: true) : null;

  FruitAttempt _after(FruitBoard next, {bool swept = false}) => FruitAttempt(
    next,
    sweepUsed: sweepUsed || swept,
    undoUsed: undoUsed,
    previous: undoUsed ? null : board,
  );

  FruitAttempt? undo() => !canUndo
      ? null
      : FruitAttempt(previous!, sweepUsed: sweepUsed, undoUsed: true);

  Map<String, Object?> toJson() => {
    ...board.toJson(),
    if (sweepUsed) 'sweepUsed': true,
    if (undoUsed) 'undoUsed': true,
    if (previous case final before?) 'undoBoard': before.toJson(),
  };

  static FruitAttempt? restore(Map<String, Object?>? json) {
    final board = FruitBoard.restore(json);
    if (board == null || json == null) return null;
    final undoUsed = json['undoUsed'] == true;
    final checkpoint = json['undoBoard'];
    return FruitAttempt(
      board,
      sweepUsed: json['sweepUsed'] == true,
      undoUsed: undoUsed,
      previous: !undoUsed && checkpoint is Map<String, Object?>
          ? FruitBoard.restore(checkpoint)
          : null,
    );
  }
}

class _Body {
  _Body(Fruit fruit)
    : id = fruit.id,
      kind = fruit.kind,
      x = fruit.x,
      y = fruit.y,
      angle = fruit.angle;

  final int id, kind;
  double x, y, angle;
  double vx = 0, vy = 0;

  double get radius => fruitRadii[kind];
  double get inverseMass => 1 / (radius * radius);
  Fruit get snapshot => (id: id, kind: kind, x: x, y: y, angle: angle);

  void advance() {
    const dt = 1 / 120;
    vy = (vy + 1080 * dt) * .996;
    vx *= .994;
    x += vx * dt;
    y += vy * dt;
    angle += vx * dt / radius;
  }

  void bound() {
    final clampedX = x.clamp(radius, fruitWidth - radius);
    if (x != clampedX) {
      x = clampedX;
      if ((x == radius && vx < 0) || (x > radius && vx > 0)) vx *= -.18;
    }
    if (y >= fruitHeight - radius) {
      y = fruitHeight - radius;
      if (vy > 0) vy = vy > 45 ? -.13 * vy : 0;
      vx *= .85;
    }
  }

  void separate(_Body b, double nx, double ny, double overlap) {
    final total = inverseMass + b.inverseMass;
    final share = inverseMass / total;
    x -= nx * overlap * share;
    y -= ny * overlap * share;
    b.x += nx * overlap * (1 - share);
    b.y += ny * overlap * (1 - share);
    final closing = (vx - b.vx) * nx + (vy - b.vy) * ny;
    if (closing <= 0) return;
    final impulse = closing * (closing > 35 ? 1.12 : 1);
    vx -= impulse * nx * share;
    vy -= impulse * ny * share;
    b.vx += impulse * nx * (1 - share);
    b.vy += impulse * ny * (1 - share);
    if (nx.abs() < .09 && closing > 25) {
      final upper = ny > 0 ? this : b;
      upper.vx += upper.id.isEven ? 16 : -16;
    }
  }
}

FruitBoard fruitSample() {
  const seed = 45;
  final next = const FruitBoard(seed).ready;
  return FruitBoard(
    seed,
    fruits: [
      (id: 1, kind: 4, x: 50, y: fruitHeight - fruitRadii[4], angle: -.35),
      (id: 2, kind: next, x: 150, y: fruitHeight - fruitRadii[next], angle: 0),
      (id: 3, kind: 6, x: 237, y: fruitHeight - fruitRadii[6], angle: .4),
    ],
  );
}

FruitBoard fruitCourse(int level) =>
    level == 1 ? fruitSample() : FruitBoard(45 + (level - 1) * 7919);
