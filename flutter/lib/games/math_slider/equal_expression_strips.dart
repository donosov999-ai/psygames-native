import 'exact_arithmetic.dart';
import 'exact_expression.dart';

class EqualExpressionStrips {
  const EqualExpressionStrips(this.size, this.digits);

  final int size;
  final String digits;

  static const operators = ['+', '-', '*', '/'];
  static final _expression = RegExp(r'^[0-9]+(?:[+*/-][0-9]+)+$');
  static final _term = RegExp(r'([+-]?)([0-9]+(?:[*/][0-9]+)*)');
  static final _factor = RegExp(r'([*/]?)([0-9]+)');

  int get maximum => digits.length ~/ 3;

  List<int>? band(int first, int last) {
    if (first < 0 ||
        last < 0 ||
        first >= digits.length ||
        last >= digits.length) {
      return null;
    }
    if (first > last) return band(last, first);
    final stride = first ~/ size == last ~/ size
        ? 1
        : first % size == last % size
        ? size
        : 0;
    if (stride == 0 || last - first < stride * 2) return null;
    return [for (var cell = first; cell <= last; cell += stride) cell];
  }

  String expression(List<int> band, Map<int, String> replacements) =>
      band.map((cell) => replacements[cell] ?? digits[cell]).join();

  static String signature(String expression) {
    final terms = [
      for (final term in _term.allMatches(expression))
        _termSignature(term.group(1) == '-', term.group(2)!),
    ]..sort();
    return terms.join('|');
  }

  static String _termSignature(bool negative, String term) {
    final numerator = <String>[];
    final denominator = <String>[];
    for (final factor in _factor.allMatches(term)) {
      final factors = factor.group(1) == '/' ? denominator : numerator;
      factors.add(factor.group(2)!);
    }
    numerator.sort();
    denominator.sort();
    return '${negative ? '-' : '+'}${numerator.join('*')}/${denominator.join('*')}';
  }

  ExactNumber? commonResult(
    List<List<int>> bands,
    Map<int, String> replacements,
  ) {
    if (replacements.entries.any(
      (entry) =>
          entry.key < 0 ||
          entry.key >= digits.length ||
          !operators.contains(entry.value),
    )) {
      return null;
    }
    final used = <int>{};
    final signatures = <String>{};
    ExactNumber? shared;
    for (final strip in bands) {
      if (strip.isEmpty) return null;
      final ordered = band(strip.first, strip.last);
      if (ordered == null || ordered.length != strip.length) return null;
      for (final (index, cell) in strip.indexed) {
        if (ordered[index] != cell || !used.add(cell)) return null;
      }
      final source = expression(strip, replacements);
      if (!_expression.hasMatch(source)) return null;
      final value = ExactExpression.evaluate(source);
      if (value == null || (shared != null && shared != value)) return null;
      if (!signatures.add(signature(source))) return null;
      shared = value;
    }
    return shared;
  }

  bool solves(List<List<int>> bands, Map<int, String> replacements) =>
      bands.length == maximum && commonResult(bands, replacements) != null;

  static const boards = [
    EqualExpressionStrips(3, '145872203'),
    EqualExpressionStrips(5, '1459284268735336007613691'),
    EqualExpressionStrips(3, '223411530'),
    EqualExpressionStrips(3, '135313016'),
    EqualExpressionStrips(3, '097433146'),
    EqualExpressionStrips(3, '830127602'),
    EqualExpressionStrips(3, '643465198'),
    EqualExpressionStrips(3, '535208199'),
    EqualExpressionStrips(5, '7334832150158046505441915'),
    EqualExpressionStrips(5, '7528640117317314156025501'),
    EqualExpressionStrips(5, '6108233368969231266031521'),
    EqualExpressionStrips(5, '7118762164732104510704982'),
    EqualExpressionStrips(5, '8485049276029749911486114'),
    EqualExpressionStrips(5, '9624731514137931989194003'),
  ];
}
