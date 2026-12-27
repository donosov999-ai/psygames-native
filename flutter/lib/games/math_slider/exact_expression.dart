import 'exact_arithmetic.dart';

class ExactExpression {
  ExactExpression._(this._source);

  final String _source;
  int _cursor = 0;

  static ExactNumber? evaluate(String source) {
    final reader = ExactExpression._(source);
    final value = reader._sum();
    return reader._cursor == source.length ? value : null;
  }

  String? get _next => _cursor < _source.length ? _source[_cursor] : null;

  ExactNumber? _sum() {
    var value = _product();
    while (value != null) {
      final sign = switch (_next) {
        '+' => ArithmeticSign.add,
        '-' => ArithmeticSign.subtract,
        _ => null,
      };
      if (sign == null) break;
      _cursor++;
      final right = _product();
      if (right == null) return null;
      value = sign.apply(value, right);
    }
    return value;
  }

  ExactNumber? _product() {
    var value = _atom();
    while (value != null) {
      final sign = switch (_next) {
        '*' => ArithmeticSign.multiply,
        '/' => ArithmeticSign.divide,
        _ => null,
      };
      if (sign == null) break;
      _cursor++;
      final right = _atom();
      if (right == null) return null;
      value = sign.apply(value, right);
    }
    return value;
  }

  ExactNumber? _atom() {
    if (_next == '-') {
      _cursor++;
      final value = _atom();
      return value == null
          ? null
          : ExactNumber(-value.numerator, value.denominator);
    }
    if (_next == '(') {
      _cursor++;
      final value = _sum();
      if (_next != ')') return null;
      _cursor++;
      return value;
    }
    final start = _cursor;
    while (_cursor < _source.length) {
      final char = _source.codeUnitAt(_cursor);
      if (char < 48 || char > 57) break;
      _cursor++;
    }
    if (start == _cursor || (_cursor - start > 1 && _source[start] == '0')) {
      return null;
    }
    return ExactNumber(
      BigInt.parse(_source.substring(start, _cursor)),
      BigInt.one,
    );
  }
}
