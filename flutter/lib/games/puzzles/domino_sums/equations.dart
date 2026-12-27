import '../domino_layout.dart';

typedef _Fraction = ({int numerator, int denominator});

class DominoEquations extends DominoLayout {
  DominoEquations()
    : super(
        width: 8,
        height: 8,
        stock: {
          for (var a = 0; a <= 6; a++)
            for (var b = a; b <= 6; b++)
              if (a != 0 || b != 0) (first: a, second: b): 1,
          for (final tile in specialTiles) tile: 1,
        },
      );

  static const specialTiles = {
    (first: 2, second: 8),
    (first: 3, second: 7),
    (first: 4, second: 7),
    (first: 5, second: 7),
    (first: 6, second: 8),
  };

  static const _orientations = ['VHVV', 'HHHH', 'HVHV', 'HHVH'];
  static const _marked = {0, 24, 28, 35, 44};
  static const _standard = '..+..=..+..';
  static const _rows = [
    _standard,
    '.=..+..-.-..',
    _standard,
    _standard,
    _standard,
    _standard,
    _standard,
    _standard,
  ];
  static const _columns = [
    _standard,
    _standard,
    '..+./.=..-..',
    _standard,
    _standard,
    _standard,
    _standard,
    _standard,
  ];

  late final Map<int, int> _slots = _buildSlots();

  Map<int, int> _buildSlots() {
    final result = <int, int>{};
    for (final (row, orientations) in _orientations.indexed) {
      for (var col = 0; col < 4; col++) {
        final vertical = orientations[col] == 'V';
        final topLeft = 2 * row * width + 2 * col;
        final step = vertical ? width : 1;
        for (final a in [topLeft, topLeft + (vertical ? 1 : width)]) {
          result[a] = a + step;
          result[a + step] = a;
        }
      }
    }
    return result;
  }

  int slotPartner(int cell) => _slots[cell]!;
  bool specialSlot(int cell) =>
      _marked.contains(cell) || _marked.contains(slotPartner(cell));

  @override
  bool place(int a, int b, DominoPips tile, {bool reverse = false}) =>
      _slots[a] == b &&
      specialSlot(a) == specialTiles.contains(tile) &&
      super.place(a, b, tile, reverse: reverse);

  List<int?> _pips(int index, bool vertical) => [
    for (var offset = 0; offset < (vertical ? height : width); offset++)
      pipAt(vertical ? offset * width + index : index * width + offset),
  ];

  String _template(int index, bool vertical) =>
      (vertical ? _columns : _rows)[index];

  String _format(List<int?> digits, String template) {
    var index = 0;
    return [
      for (final token in template.split(''))
        if (token == '.') digits[index++]?.toString() ?? '·' else token,
    ].join();
  }

  String expression(int index, {required bool vertical}) =>
      _format(_pips(index, vertical), _template(index, vertical))
          .replaceAll('+', ' + ')
          .replaceAll('-', ' − ')
          .replaceAll('*', ' × ')
          .replaceAll('/', ' ÷ ')
          .replaceAll('=', ' = ');

  bool? lineCorrect(int index, {required bool vertical}) {
    final digits = _pips(index, vertical);
    if (digits.contains(null)) return null;
    final sides = _format(digits, _template(index, vertical)).split('=');
    final left = _evaluate(sides.first);
    final right = _evaluate(sides.last);
    return left != null &&
        right != null &&
        left.numerator * right.denominator ==
            right.numerator * left.denominator;
  }

  static _Fraction? _evaluate(String expression) {
    final tokens = RegExp(r'\d+|[+*/-]')
        .allMatches(expression)
        .map((match) => match[0]!)
        .toList();
    var numerator = 0;
    var denominator = 1;
    var termNumerator = 0;
    var termDenominator = 1;
    var op = '+';
    for (var index = 0; index < tokens.length; index += 2) {
      final token = tokens[index];
      if (token.length > 1 && token.startsWith('0')) return null;
      final digitGroup = int.parse(token);
      switch (op) {
        case '+':
        case '-':
          numerator = numerator * termDenominator + termNumerator * denominator;
          denominator *= termDenominator;
          termNumerator = op == '+' ? digitGroup : -digitGroup;
          termDenominator = 1;
        case '*':
          termNumerator *= digitGroup;
        case '/':
          if (digitGroup == 0) return null;
          termDenominator *= digitGroup;
      }
      if (index + 1 < tokens.length) op = tokens[index + 1];
    }
    return (
      numerator: numerator * termDenominator + termNumerator * denominator,
      denominator: denominator * termDenominator,
    );
  }

  @override
  bool get solved =>
      stockPlaced &&
      Iterable<int>.generate(width)
          .every((index) => lineCorrect(index, vertical: true) == true) &&
      Iterable<int>.generate(height)
          .every((index) => lineCorrect(index, vertical: false) == true);
}
