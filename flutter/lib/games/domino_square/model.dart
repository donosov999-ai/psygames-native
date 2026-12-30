import '../puzzles/domino_layout.dart';

typedef SquarePlacement = ({
  int first,
  int second,
  int firstPip,
  int secondPip,
});

class DominoSquareDeal {
  const DominoSquareDeal({
    required this.side,
    required this.singletons,
    required this.givens,
  });

  final int side;
  final Map<int, int> singletons;
  final List<SquarePlacement> givens;

  DominoSquare start() => DominoSquare(this);
}

class DominoSquare extends DominoLayout {
  DominoSquare(this.deal)
    : super(
        width: deal.side,
        height: deal.side,
        stock: {
          for (var first = 1; first <= deal.side; first++)
            for (var second = first + 1; second <= deal.side; second++)
              (first: first, second: second): 1,
        },
      ) {
    if (width < 2 ||
        deal.singletons.length != width ||
        deal.singletons.keys.any((cell) => cell < 0 || cell >= cellCount) ||
        deal.singletons.values.toSet().length != width ||
        deal.singletons.values.any((pip) => pip < 1 || pip > width)) {
      throw ArgumentError('Invalid Domino Square circles');
    }
    _fixed.addAll(deal.singletons.keys);
    for (final piece in deal.givens) {
      if (!placeOriented(piece)) throw ArgumentError('Invalid fixed domino');
      _fixed.addAll([piece.first, piece.second]);
    }
  }

  final DominoSquareDeal deal;
  final _fixed = <int>{};

  @override
  bool locked(int cell) => _fixed.contains(cell);

  @override
  int? pipAt(int cell) => deal.singletons[cell] ?? super.pipAt(cell);

  bool placeOriented(SquarePlacement piece) {
    final reverse = piece.firstPip > piece.secondPip;
    return place(
      piece.first,
      piece.second,
      reverse
          ? (first: piece.secondPip, second: piece.firstPip)
          : (first: piece.firstPip, second: piece.secondPip),
      reverse: reverse,
    );
  }

  bool lineHasRepeat(int lane, {required bool vertical}) {
    final seen = <int>{};
    for (var index = 0; index < width; index++) {
      final cell = vertical ? index * width + lane : lane * width + index;
      final value = pipAt(cell);
      if (value != null && !seen.add(value)) return true;
    }
    return false;
  }

  @override
  bool get solved =>
      stockPlaced &&
      Iterable<int>.generate(width).every(
        (index) =>
            !lineHasRepeat(index, vertical: false) &&
            !lineHasRepeat(index, vertical: true),
      );
}
