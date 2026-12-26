import 'dart:math' as math;

import '../mental_rotation/rotation.dart' show RotationTask;
import 'road.dart';
import 'runner_cues.dart';

enum RunnerPhase { ready, running, paused, passed, missed }

/// The screen owns timing and input; a run owns rules and never renders.
abstract interface class PilotRun {
  RunnerPhase get phase;
  int get score;
  int get goal;
  int get possible;
  double get progress;
  void resume();
  void pause();
  void restart();
  void advance(double seconds);
  List<RunnerCue> takeCues();
}

class RunnerQuestion {
  const RunnerQuestion(
    this.prompt,
    this.choices,
    this.correctLane, {
    this.answerMask,
  });
  final String prompt;
  final List<String> choices;
  final int correctLane;
  final int? answerMask;
}

abstract interface class LanePilotRun implements PilotRun {
  RoadCourse get course;
  RoadState get road;
  RunnerQuestion? get question;
  RoadEvent? get lastAnswer;
  void choose(int lane);
  void steer(int delta);
}

/// Some puzzles first need to show or play a stimulus. The road and the
/// controls stay locked until that presentation finishes.
abstract interface class RunnerInputGate {
  bool get inputUnlocked;
}

class RunnerStreakRules {
  const RunnerStreakRules({required this.award, required this.penalty});
  final int Function(int consecutive) award;
  final int penalty;
}

class GateLesson {
  GateLesson({
    required int id,
    required Iterable<RunnerQuestion> questions,
    required this.goal,
    double firstGate = 28,
    double gap = 35,
    double speed = 7,
    this.streak,
  }) : questions = List.unmodifiable(
         questions.map(
           (q) => RunnerQuestion(
             q.prompt,
             List.unmodifiable(q.choices),
             q.correctLane,
             answerMask: q.answerMask,
           ),
         ),
       ) {
    if (!firstGate.isFinite ||
        firstGate <= 0 ||
        !gap.isFinite ||
        gap <= 0 ||
        !speed.isFinite ||
        speed <= 0 ||
        goal < 1 ||
        goal > this.questions.length ||
        this.questions.any(
          (q) =>
              q.prompt.trim().isEmpty ||
              q.choices.length != 3 ||
              q.choices.any((s) => s.trim().isEmpty) ||
              q.choices.toSet().length != 3 ||
              q.correctLane < 0 ||
              q.correctLane > 2 ||
              (q.answerMask != null &&
                  (q.answerMask! < 1 ||
                      q.answerMask! > 7 ||
                      (q.answerMask! & (1 << q.correctLane)) == 0)),
        )) {
      throw ArgumentError(
        'A gate lesson needs valid, distinct lane choices and a reachable goal',
      );
    }
    course = RoadCourse(
      levelId: id,
      seed: id,
      mode: 'pilot',
      speed: speed,
      rows: List.unmodifiable([
        for (final (index, q) in this.questions.indexed)
          RoadRow.of(
            kind: 'answer',
            id: index,
            z: firstGate + gap * index,
            prompt: q.prompt,
            options: q.choices,
            correct: q.correctLane,
            answerMask: q.answerMask,
            reward: 1,
          ),
      ]),
    );
  }

  final List<RunnerQuestion> questions;
  final int goal;
  final RunnerStreakRules? streak;
  late final RoadCourse course;
}

/// Три слова на языке игрока; на воротах — английские переводы. Английскому (и бета-языкам,
/// где данные игр английские) слово даётся по-испански: иначе вопрос совпал бы с ответом.
GateLesson vocabularyLesson(List<Map<String, String>> vocab, String locale, String seed) {
  final from = locale == 'en' ? 'es' : locale;
  final rng = math.Random(seed.hashCode);
  final pool = [
    for (final w in vocab)
      if ((w['en'] ?? '').isNotEmpty && (w[from] ?? '').isNotEmpty && w[from]!.toLowerCase() != w['en']!.toLowerCase()) w,
  ]..shuffle(rng);
  final questions = <RunnerQuestion>[];
  final asked = <String>{};
  for (final w in pool) {
    if (questions.length == 3) break;
    if (!asked.add(w[from]!)) continue;
    // Другой перевод того же слова — не неверный ответ.
    final wrong = <String>{
      for (final o in pool)
        if (o['cat'] == w['cat'] && o[from] != w[from] && o['en'] != w['en']) o['en']!,
    }.toList();
    if (wrong.length < 2) continue;
    final lane = rng.nextInt(3);
    questions.add(RunnerQuestion(w[from]!, [wrong[0], wrong[1]]..insert(lane, w['en']!), lane));
  }
  return GateLesson(id: 1, goal: 2, questions: questions);
}

class GateRun with RunnerCueSource implements LanePilotRun {
  GateRun(this.lesson) : road = roadInitial(lesson.course);

  final GateLesson lesson;
  @override
  RoadCourse get course => lesson.course;
  @override
  RoadState road;
  int points = 0, streak = 0;

  @override
  RunnerQuestion? get question => road.nextRow < lesson.questions.length
      ? lesson.questions[road.nextRow]
      : null;
  @override
  RoadEvent? get lastAnswer {
    for (final event in road.events.reversed) {
      if (event.type == 'answer') return event;
    }
    return null;
  }

  @override
  RunnerPhase get phase => switch (road.status) {
    RoadStatus.ready => RunnerPhase.ready,
    RoadStatus.running => RunnerPhase.running,
    RoadStatus.paused => RunnerPhase.paused,
    RoadStatus.won => RunnerPhase.passed,
    RoadStatus.failed => RunnerPhase.missed,
  };

  @override
  int get score => road.sum.toInt();
  @override
  int get goal => lesson.goal;
  @override
  int get possible => lesson.questions.length;
  @override
  double get progress => (road.z / lesson.course.length).clamp(0, 1);
  @override
  void resume() => road = roadResume(road);
  @override
  void pause() => road = roadPause(road);
  @override
  void restart() {
    clearCues();
    road = roadInitial(lesson.course);
    points = streak = 0;
  }

  @override
  void choose(int lane) => road = roadSetTarget(road, (lane - 1).toDouble());
  @override
  void steer(int delta) => road = roadChangeLane(road, delta);

  @override
  void advance(double seconds) {
    final before = road.events.length;
    road = roadAdvanceFrame(road, seconds, lesson.course);
    for (var i = before; i < road.events.length; i++) {
      final event = road.events[i];
      if (event.type == 'answer') {
        if (lesson.streak case final rules?) {
          if (event.ok == true) {
            points += rules.award(++streak);
          } else {
            streak = 0;
            points = math.max(0, points - rules.penalty);
          }
        }
        emitCue(
          event.ok == true
              ? RunnerCueKind.gateCorrect
              : RunnerCueKind.gateWrong,
        );
      }
    }
    if (road.status == RoadStatus.running && question == null) {
      road.status = score >= goal ? RoadStatus.won : RoadStatus.failed;
      emitCue(score >= goal ? RunnerCueKind.won : RunnerCueKind.lost);
    }
  }
}

/// The outside lanes are the two deliberate answers. Staying in the middle
/// misses; never inherit credit from the answer to the preceding stimulus.
abstract class BinaryGateRun extends GateRun implements RunnerInputGate {
  BinaryGateRun(super.lesson);

  @override
  void choose(int lane) {
    if (inputUnlocked && (lane == 0 || lane == 2)) super.choose(lane);
  }

  @override
  void steer(int delta) {
    if (delta != 0) choose(delta < 0 ? 0 : 2);
  }

  @override
  void advance(double seconds) {
    if (!inputUnlocked) return;
    final before = road.nextRow;
    super.advance(seconds);
    if (before != road.nextRow && phase == RunnerPhase.running) {
      road = roadSetTarget(road, 0);
    }
  }
}

class SpaceTarget {
  const SpaceTarget(
    this.x,
    this.y,
    this.depth, {
    this.radius = .68,
    this.hazard = false,
  });
  final double x, y, depth, radius;
  final bool hazard;
}

enum FlightGlyph { ring, diamond, triangle }

class FlightGate {
  const FlightGate(this.x, this.y, this.glyph);
  final double x, y;
  final FlightGlyph glyph;
}

class FlightStation {
  const FlightStation(this.depth, this.prompt, this.gates, {this.rotation});
  final double depth;
  final FlightGlyph prompt;
  final List<FlightGate> gates;
  final RotationTask? rotation;

  bool accepts(FlightGate? gate) {
    if (gate == null) return false;
    final task = rotation;
    return task == null
        ? gate.glyph == prompt
        : gates.indexOf(gate) == task.correctIdx;
  }
}

enum FlightBonusKind { points, shield }

class FlightBonus {
  const FlightBonus(this.x, this.y, this.depth, this.kind);
  final double x, y, depth;
  final FlightBonusKind kind;
}

class SpaceFlightLevel {
  SpaceFlightLevel({
    required this.length,
    required this.goal,
    required Iterable<SpaceTarget> targets,
    this.autoFire = false,
    this.gateGoal = 0,
    Iterable<FlightStation> stations = const [],
    Iterable<FlightBonus> bonuses = const [],
  }) : targets = List.unmodifiable(targets),
       stations = List.unmodifiable(
         stations.map(
           (s) => FlightStation(
             s.depth,
             s.prompt,
             List.unmodifiable(s.gates),
             rotation: s.rotation,
           ),
         ),
       ),
       bonuses = List.unmodifiable(bonuses) {
    if (!length.isFinite ||
        length <= 0 ||
        goal < 1 ||
        goal > this.targets.where((t) => !t.hazard).length ||
        this.targets.any(
          (t) =>
              !t.x.isFinite ||
              !t.y.isFinite ||
              !t.depth.isFinite ||
              t.depth < 10 ||
              t.depth >= length ||
              !t.radius.isFinite ||
              t.radius <= 0 ||
              t.x.abs() > SpaceRun.maxX ||
              t.y.abs() > SpaceRun.maxY,
        )) {
      throw ArgumentError('Invalid flight level');
    }
    if (gateGoal < 0 ||
        gateGoal > this.stations.length ||
        this.stations.isNotEmpty && gateGoal == 0) {
      throw ArgumentError('Invalid station goal');
    }
    for (final (i, station) in this.stations.indexed) {
      if (!station.depth.isFinite ||
          station.depth <= 0 ||
          station.depth >= length ||
          i > 0 && this.stations[i - 1].depth >= station.depth ||
          station.gates.length != 3 ||
          (station.rotation == null
              ? station.gates.map((g) => g.glyph).toSet().length != 3
              : station.rotation!.options.length != station.gates.length ||
                    station.rotation!.correctIdx < 0 ||
                    station.rotation!.correctIdx >= station.gates.length) ||
          station.gates.any(
            (g) =>
                !g.x.isFinite ||
                !g.y.isFinite ||
                g.x.abs() > SpaceRun.maxX ||
                g.y.abs() > SpaceRun.maxY,
          )) {
        throw ArgumentError('Invalid flight station');
      }
    }
    if (this.bonuses.any(
      (b) =>
          !b.depth.isFinite ||
          b.depth <= 0 ||
          b.depth >= length ||
          !b.x.isFinite ||
          !b.y.isFinite ||
          b.x.abs() > SpaceRun.maxX ||
          b.y.abs() > SpaceRun.maxY,
    )) {
      throw ArgumentError('Invalid flight pickup');
    }
  }

  final double length;
  final int goal;
  final List<SpaceTarget> targets;
  final bool autoFire;
  final int gateGoal;
  final List<FlightStation> stations;
  final List<FlightBonus> bonuses;
}

final spacePilot = SpaceFlightLevel(
  length: 210,
  goal: 4,
  autoFire: true,
  gateGoal: 2,
  stations: const [
    FlightStation(42, FlightGlyph.diamond, [
      FlightGate(-2.65, .8, FlightGlyph.diamond),
      FlightGate(0, -.55, FlightGlyph.ring),
      FlightGate(2.65, .8, FlightGlyph.triangle),
    ]),
    FlightStation(100, FlightGlyph.ring, [
      FlightGate(-2.65, -.65, FlightGlyph.triangle),
      FlightGate(0, 1.02, FlightGlyph.ring),
      FlightGate(2.65, -.65, FlightGlyph.diamond),
    ]),
    FlightStation(160, FlightGlyph.triangle, [
      FlightGate(-2.65, .78, FlightGlyph.ring),
      FlightGate(0, -.68, FlightGlyph.diamond),
      FlightGate(2.65, .78, FlightGlyph.triangle),
    ]),
  ],
  bonuses: const [
    FlightBonus(-2.6, .8, 50, FlightBonusKind.points),
    FlightBonus(2.35, -1.55, 93, FlightBonusKind.shield),
    FlightBonus(0, 1, 112, FlightBonusKind.points),
    FlightBonus(2.65, .8, 169, FlightBonusKind.points),
  ],
  targets: const [
    SpaceTarget(-2.7, -1.45, 23, radius: .59),
    SpaceTarget(2.85, 1.55, 26, radius: .57),
    SpaceTarget(0, 0, 34),
    SpaceTarget(-2.5, 1.65, 59),
    SpaceTarget(2.8, -1.58, 61, radius: .56),
    SpaceTarget(1.1, -.5, 70, radius: .9, hazard: true),
    SpaceTarget(2.5, -1.65, 86),
    SpaceTarget(-2.75, .23, 88, radius: .57),
    SpaceTarget(-.97, -.42, 108, radius: .9, hazard: true),
    SpaceTarget(-2.4, -1.55, 120),
    SpaceTarget(2.9, 1.92, 124, radius: .60),
    SpaceTarget(2.3, 1.95, 151),
    SpaceTarget(.1, -1.8, 170, radius: .92, hazard: true),
    SpaceTarget(-2.4, -.65, 176, radius: .60),
    SpaceTarget(-.2, 1.9, 188),
  ],
);

class SpaceBolt {
  SpaceBolt(this.x, this.y, this.depth);
  final double x, y;
  double depth;
}

/// A fixed-depth camera chase, with two independent steering axes and swept
/// projectile/body tests along depth. All world values are in scene units.
class SpaceRun with RunnerCueSource implements PilotRun {
  SpaceRun(this.level);

  static const maxX = 3.55;
  static const maxY = 2.4;
  static const speed = 9.0;
  static const boltSpeed = 42.0;
  static const boltRange = 52.0;
  static const shipRadius = .34;
  final SpaceFlightLevel level;
  final List<SpaceBolt> bolts = [];
  final Set<int> resolved = {};
  final Set<int> destroyed = {};
  final Set<int> collected = {};
  final List<bool> gateResults = [];
  double x = 0, y = 0, targetX = 0, targetY = 0, depth = 0;
  int shields = 3, _score = 0;
  double _cooldown = 0;
  bool firing = false;
  int bonusPoints = 0, passedGates = 0;
  int get points => _score + passedGates * 2 + bonusPoints;
  FlightStation? get station => gateResults.length < level.stations.length
      ? level.stations[gateResults.length]
      : null;
  @override
  RunnerPhase phase = RunnerPhase.ready;
  @override
  int get score => _score;
  @override
  int get goal => level.goal;
  @override
  int get possible => level.targets.where((target) => !target.hazard).length;
  @override
  double get progress => depth / level.length;

  void aim(double horizontal, double vertical) {
    if (phase != RunnerPhase.running ||
        !horizontal.isFinite ||
        !vertical.isFinite) {
      return;
    }
    targetX = horizontal.clamp(-1, 1) * maxX;
    targetY = vertical.clamp(-1, 1) * maxY;
  }

  @override
  void resume() {
    if (phase == RunnerPhase.ready || phase == RunnerPhase.paused) {
      phase = RunnerPhase.running;
    }
  }

  @override
  void pause() {
    if (phase != RunnerPhase.running) return;
    phase = RunnerPhase.paused;
    firing = false;
  }

  @override
  void restart() {
    clearCues();
    phase = RunnerPhase.ready;
    depth = x = y = targetX = targetY = _cooldown = 0;
    _score = 0;
    shields = 3;
    firing = false;
    bolts.clear();
    resolved.clear();
    destroyed.clear();
    collected.clear();
    gateResults.clear();
    bonusPoints = passedGates = 0;
  }

  void fire() {
    if (phase != RunnerPhase.running || _cooldown > 0) return;
    bolts.add(SpaceBolt(x, y, depth + .7));
    _cooldown = .19;
  }

  @override
  void advance(double seconds) {
    if (phase != RunnerPhase.running || !seconds.isFinite || seconds <= 0) {
      return;
    }
    if (seconds > .8) {
      pause();
      return;
    }
    var remaining = math.min(.25, seconds);
    while (remaining > 1e-9 && phase == RunnerPhase.running) {
      final dt = math.min(roadFixedDt, remaining);
      remaining -= dt;
      _step(dt);
    }
  }

  void _step(double dt) {
    x += (targetX - x) * (1 - math.exp(-11 * dt));
    y += (targetY - y) * (1 - math.exp(-11 * dt));
    _cooldown -= dt;
    if (firing || level.autoFire) fire();
    final before = depth;
    depth = math.min(level.length, depth + speed * dt);
    for (var b = bolts.length - 1; b >= 0; b--) {
      final bolt = bolts[b];
      final start = bolt.depth;
      bolt.depth += boltSpeed * dt;
      int? firstHit;
      for (final (i, target) in level.targets.indexed) {
        if (target.hazard ||
            resolved.contains(i) ||
            (firstHit != null &&
                target.depth >= level.targets[firstHit].depth)) {
          continue;
        }
        if (target.depth >= start &&
            target.depth <= bolt.depth &&
            _near(bolt.x, bolt.y, target, 0)) {
          firstHit = i;
        }
      }
      if (firstHit != null) {
        resolved.add(firstHit);
        destroyed.add(firstHit);
        _score++;
        final hit = level.targets[firstHit];
        emitCue(
          RunnerCueKind.targetHit,
          location: (x: hit.x, y: hit.y, depth: hit.depth),
        );
      }
      if (firstHit != null || bolt.depth - depth > boltRange) bolts.removeAt(b);
    }
    for (final (i, target) in level.targets.indexed) {
      if (resolved.contains(i) ||
          target.depth < before ||
          target.depth > depth) {
        continue;
      }
      resolved.add(i);
      if (_near(x, y, target, shipRadius)) {
        shields = math.max(0, shields - 1);
        emitCue(RunnerCueKind.damaged, location: (x: x, y: y, depth: depth));
      }
    }
    final checkpoint = station;
    if (checkpoint != null &&
        checkpoint.depth >= before &&
        checkpoint.depth <= depth) {
      FlightGate? lane;
      for (final gate in checkpoint.gates) {
        final lateral = (gate.x - x) / .96, vertical = (gate.y - y) / .93;
        if (lateral * lateral + vertical * vertical <= 1) {
          lane = gate;
          break;
        }
      }
      final match = checkpoint.accepts(lane);
      gateResults.add(match);
      if (match) passedGates++;
      emitCue(
        match ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong,
        location: (x: lane?.x ?? x, y: lane?.y ?? y, depth: checkpoint.depth),
      );
    }
    for (final (i, bonus) in level.bonuses.indexed) {
      if (collected.contains(i) ||
          bonus.depth < before ||
          bonus.depth > depth) {
        continue;
      }
      final dx = x - bonus.x, dy = y - bonus.y;
      if (dx * dx + dy * dy > .78 * .78) continue;
      collected.add(i);
      if (bonus.kind == FlightBonusKind.shield) {
        shields = math.min(3, shields + 1);
        emitCue(
          RunnerCueKind.shieldPickup,
          location: (x: bonus.x, y: bonus.y, depth: bonus.depth),
        );
      } else {
        bonusPoints++;
        emitCue(
          RunnerCueKind.pointsPickup,
          location: (x: bonus.x, y: bonus.y, depth: bonus.depth),
          value: 1,
        );
      }
    }
    if (shields == 0 || depth >= level.length) {
      final qualified = level.stations.isEmpty
          ? score >= goal
          : passedGates >= level.gateGoal;
      phase = shields > 0 && qualified
          ? RunnerPhase.passed
          : RunnerPhase.missed;
      firing = false;
      emitCue(
        phase == RunnerPhase.passed ? RunnerCueKind.won : RunnerCueKind.lost,
      );
    }
  }

  static bool _near(double x, double y, SpaceTarget target, double padding) {
    final dx = x - target.x,
        dy = y - target.y,
        radius = target.radius + padding;
    return dx * dx + dy * dy <= radius * radius;
  }
}
