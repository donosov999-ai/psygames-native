import 'dart:math';

import 'model.dart';

enum SeaDuelOpponent {
  bot,
  friend;

  String get route => '/games/submarines?duel=$name';
  String get gameId => 'submarines_duel_$name';
  int get levelCount => this == bot ? SeaDuelDifficulty.values.length : 1;

  static SeaDuelOpponent? parse(String value) => switch (value) {
    'bot' => bot,
    'friend' => friend,
    _ => null,
  };
}

enum SeaDuelDifficulty { easy, medium, hard }

const duelRules = SubLevel(size: 10, fleet: standardFleet, factor: 1);

class SeaDuel {
  SeaDuel(this.opponent, this.random)
    : fleets = List.generate(
        2,
        (_) => Sea.random(duelRules.size, duelRules.fleet, random),
      );

  final SeaDuelOpponent opponent;
  final Random random;
  final List<Sea> fleets;
  int turn = 0;
  bool deploying = true;
  bool handoff = false;
  int? winner;

  Sea get own => fleets[turn];
  Sea get target => fleets[1 - turn];
  bool get botTurn =>
      !deploying &&
      winner == null &&
      opponent == SeaDuelOpponent.bot &&
      turn == 1;

  Map<String, Object?> toJson() => {
    'opponent': opponent.name,
    'turn': turn,
    'deploying': deploying,
    'handoff': handoff,
    'fleets': [
      for (final fleet in fleets)
        {
          'ships': {
            for (final entry in fleet.ships.entries)
              entry.key: [for (final (r, c) in entry.value) [r, c]],
          },
          'shots': [for (final (r, c) in fleet.shots.keys) [r, c]],
        },
    ],
  };

  static SeaDuel? restore(SeaDuelOpponent opponent, Random rng, Object? raw) {
    if (raw is! Map || raw['opponent'] != opponent.name ||
        raw['turn'] is! int || ![0, 1].contains(raw['turn']) ||
        raw['deploying'] is! bool || raw['handoff'] is! bool ||
        raw['fleets'] is! List || (raw['fleets'] as List).length != 2) {
      return null;
    }
    Cell? cell(Object? entry) {
      if (entry is! List || entry.length != 2 ||
          entry[0] is! int || entry[1] is! int) {
        return null;
      }
      final pos = (entry[0] as int, entry[1] as int);
      return _inside(pos) ? pos : null;
    }
    final match = SeaDuel(opponent, rng);
    for (final (index, data) in (raw['fleets'] as List).indexed) {
      if (data is! Map || data['ships'] is! Map || data['shots'] is! List) return null;
      final ships = <String, List<Cell>>{};
      final taken = <Cell>{};
      for (final spec in duelRules.fleet) {
        final coords = data['ships'][spec.name];
        if (coords is! List || coords.length != spec.length) return null;
        final cells = <Cell>[];
        for (final coord in coords) {
          final pos = cell(coord);
          if (pos == null || !taken.add(pos)) return null;
          cells.add(pos);
        }
        final (row, col) = cells.first;
        final horizontal = cells.last.$1 == row;
        for (var i = 0; i < cells.length; i++) {
          if (cells[i] != (row + (horizontal ? 0 : i), col + (horizontal ? i : 0))) return null;
        }
        ships[spec.name] = cells;
      }
      final sea = Sea(size: duelRules.size, fleet: duelRules.fleet, ships: ships);
      for (final shot in data['shots'] as List) {
        final pos = cell(shot);
        if (pos == null || sea.shots.containsKey(pos) || sea.done) return null;
        sea.fire(pos.$1, pos.$2);
      }
      match.fleets[index] = sea;
      if (sea.done) {
        if (match.winner != null) return null;
        match.winner = 1 - index;
      }
    }
    match.turn = raw['turn'] as int;
    match.deploying = raw['deploying'] as bool;
    match.handoff = opponent == SeaDuelOpponent.friend &&
        ((raw['handoff'] as bool) || !match.deploying);
    return match;
  }

  void randomize() {
    if (!deploying || handoff) return;
    fleets[turn] = Sea.random(duelRules.size, duelRules.fleet, random);
  }

  String? shipAt(Cell cell) {
    for (final ship in own.ships.entries) {
      if (ship.value.contains(cell)) return ship.key;
    }
    return null;
  }

  bool position(String ship, Cell start, {required bool horizontal}) {
    if (!deploying || handoff) return false;
    final previous = own.ships[ship];
    if (previous == null) return false;
    final (row, col) = start;
    final cells = [
      for (var i = 0; i < previous.length; i++)
        (row + (horizontal ? 0 : i), col + (horizontal ? i : 0)),
    ];
    final taken = {
      for (final other in own.ships.entries)
        if (other.key != ship) ...other.value,
    };
    if (cells.any((cell) => !_inside(cell) || taken.contains(cell))) {
      return false;
    }
    own.ships[ship] = cells;
    return true;
  }

  static bool _inside(Cell cell) =>
      cell.$1 >= 0 &&
      cell.$1 < duelRules.size &&
      cell.$2 >= 0 &&
      cell.$2 < duelRules.size;

  void ready() {
    if (!deploying || handoff) return;
    if (opponent == SeaDuelOpponent.friend && turn == 0) {
      turn = 1;
      handoff = true;
      return;
    }
    deploying = false;
    turn = 0;
    handoff = opponent == SeaDuelOpponent.friend;
  }

  void resume() => handoff = false;

  ShotResult? fire(Cell cell) {
    if (deploying ||
        handoff ||
        winner != null ||
        !_inside(cell) ||
        target.shots.containsKey(cell)) {
      return null;
    }
    final (result, _) = target.fire(cell.$1, cell.$2);
    if (target.done) {
      winner = turn;
    } else if (result == ShotResult.miss) {
      turn = 1 - turn;
      handoff = opponent == SeaDuelOpponent.friend;
    }
    return result;
  }

  Cell botChoice(SeaDuelDifficulty difficulty) {
    final sea = target;
    final available = [
      for (var r = 0; r < sea.size; r++)
        for (var c = 0; c < sea.size; c++)
          if (!sea.shots.containsKey((r, c))) (r, c),
    ];
    if (difficulty == SeaDuelDifficulty.easy) {
      return available[random.nextInt(available.length)];
    }
    // Use only results visible to either player. An already revealed wreck
    // occupies its cells and should never be used as an unresolved hit.
    final wrecks = {for (final id in sea.sunk) ...sea.ships[id]!};
    final known = {
      for (final shot in sea.shots.entries)
        shot.key: shot.value && !wrecks.contains(shot.key),
    };
    if (difficulty == SeaDuelDifficulty.hard) {
      return aiShot(sea.size, sea.fleet, known, sea.sunk, random);
    }
    final targets = <Cell>{};
    for (final shot in known.entries) {
      if (!shot.value) continue;
      final (r, c) = shot.key;
      for (final cell in [(r - 1, c), (r + 1, c), (r, c - 1), (r, c + 1)]) {
        if (_inside(cell) && !known.containsKey(cell)) targets.add(cell);
      }
    }
    if (targets.isNotEmpty) {
      return targets.elementAt(random.nextInt(targets.length));
    }
    final checkerboard = available
        .where((cell) => (cell.$1 + cell.$2).isEven)
        .toList();
    final choices = checkerboard.isEmpty ? available : checkerboard;
    return choices[random.nextInt(choices.length)];
  }
}
