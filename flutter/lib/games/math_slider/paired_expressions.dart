import 'exact_arithmetic.dart';
import 'exact_expression.dart';

enum PairedResult { invalid, different, overBudget, solved }

class PairedExpressions {
  const PairedExpressions(this.target, this.budget);

  static const pi = '14159265358979323846264338327950288419716939937510';
  static const e = '71828182845904523536028747135266249775724709369995';
  static const nextDigit = '?';
  static const stages = [
    PairedExpressions(5, 8),
    PairedExpressions(97, 10),
    PairedExpressions(2003, 21),
  ];

  final int target;
  final int budget;

  static String spell(String pattern, String digits) {
    var index = 0;
    return [
      for (final symbol in pattern.split(''))
        if (symbol == nextDigit)
          index < digits.length ? digits[index++] : '·'
        else
          symbol,
    ].join();
  }

  static final _template = RegExp(r'^[?+*/()\-]+$');

  ({ExactNumber? pi, ExactNumber? e}) evaluate(String pattern) {
    if (!_template.hasMatch(pattern)) return (pi: null, e: null);
    return (
      pi: ExactExpression.evaluate(spell(pattern, pi)),
      e: ExactExpression.evaluate(spell(pattern, e)),
    );
  }

  PairedResult result(String pattern) {
    final values = evaluate(pattern);
    if (values.pi == null || values.e == null) return PairedResult.invalid;
    final expected = ExactNumber.integer(target);
    if (values.pi != expected || values.e != expected) {
      return PairedResult.different;
    }
    return pattern.length <= budget
        ? PairedResult.solved
        : PairedResult.overBudget;
  }
}
