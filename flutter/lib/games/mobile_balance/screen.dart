import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import 'model.dart';

class MobileBalanceScreen extends StatefulWidget {
  const MobileBalanceScreen({super.key});

  @override
  State<MobileBalanceScreen> createState() => _MobileBalanceScreenState();
}

class _MobileBalanceScreenState extends State<MobileBalanceScreen> {
  var _stage = 0;
  late var _mobile = MobileBalance.levels().first;
  int? _selected;

  void _restart({bool next = false}) {
    final levels = MobileBalance.levels();
    if (next) _stage = (_stage + 1) % levels.length;
    _mobile = levels[_stage];
    _selected = null;
  }

  @override
  Widget build(BuildContext context) {
    final ru = L.locale == 'ru';
    return GameShell(
      title: L.t('mobileBalance'),
      allowPause: false,
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            ru
                ? 'Выбери груз и поставь его в пустой круг. Вес в верхнем круге равен сумме двух нижних.'
                : 'Choose a weight and place it in an empty circle. The upper weight equals the sum of the two below it.',
          ),
          const SizedBox(height: 8),
          Text(
            ru
                ? 'На каждом рычаге умножь вес на длину плеча. Произведения слева и справа должны совпасть. Нажатие на свой груз возвращает его.'
                : 'Multiply each weight by its arm length. The two products must match. Tap a placed weight to return it.',
          ),
          const SizedBox(height: 16),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: _diagram(context, ru),
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final value in _mobile.weights)
                ChoiceChip(
                  selected: value == _selected,
                  label: Text('$value'),
                  onSelected: !_mobile.solved && _mobile.isUnused(value)
                      ? (selected) =>
                            setState(() => _selected = selected ? value : null)
                      : null,
                ),
            ],
          ),
          if (_mobile.solved) ...[
            Text(ru ? 'Все рычаги в равновесии' : 'Every lever balances'),
            FilledButton(
              onPressed: () => setState(() => _restart(next: true)),
              child: Text(ru ? 'Следующая схема' : 'Next puzzle'),
            ),
          ] else
            OutlinedButton(
              onPressed: () => setState(_restart),
              child: Text(L.t('restart')),
            ),
        ],
      ),
    );
  }

  Widget _diagram(BuildContext context, bool ru) => LayoutBuilder(
    builder: (context, bounds) {
      final width = bounds.maxWidth;
      const step = 74.0;
      final positions = <int, Offset>{};
      // Allocate horizontal space by subtree size so deep branches don't
      // squeeze their terminal taps against the board edge.
      int leaves(int node) {
        final lever = _mobile.levers[node];
        return lever == null ? 1 : leaves(lever.left) + leaves(lever.right);
      }

      void allocate(int node, double lo, double hi, int row) {
        final lever = _mobile.levers[node];
        if (lever == null) {
          positions[node] = Offset((lo + hi) / 2, 22 + row * step);
          return;
        }
        final leftLeaves = leaves(lever.left);
        final split =
            lo + (hi - lo) * leftLeaves / (leftLeaves + leaves(lever.right));
        allocate(lever.left, lo, split, row + 1);
        allocate(lever.right, split, hi, row + 1);
        positions[node] = Offset(
          (positions[lever.left]!.dx + positions[lever.right]!.dx) / 2,
          22 + row * step,
        );
      }

      allocate(0, 0, width, 0);
      final colors = Theme.of(context).colorScheme;
      final height =
          positions.values.map((p) => p.dy).reduce((a, b) => a > b ? a : b) +
          28;
      return SizedBox(
        width: width,
        height: height,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _LeverLines(positions, _mobile, colors),
              ),
            ),
            for (final entry in _mobile.levers.entries)
              for (final (child, arm) in [
                (entry.value.left, entry.value.leftArm),
                (entry.value.right, entry.value.rightArm),
              ])
                Positioned(
                  left:
                      (positions[entry.key]!.dx + positions[child]!.dx) / 2 -
                      10,
                  top: positions[entry.key]!.dy + 35,
                  width: 20,
                  child: Text('$arm', textAlign: TextAlign.center),
                ),
            for (final entry in positions.entries)
              Positioned(
                left: entry.value.dx - 22,
                top: entry.value.dy - 22,
                child: _weight(entry.key, colors, ru),
              ),
          ],
        ),
      );
    },
  );

  Widget _weight(int node, ColorScheme colors, bool ru) {
    final fixed = _mobile.given.containsKey(node);
    final value = _mobile.weightAt(node);
    return Semantics(
      button: !fixed,
      label: ru ? 'Груз ${node + 1}' : 'Weight ${node + 1}',
      child: Material(
        color: fixed
            ? colors.tertiaryContainer
            : value != null
            ? colors.primaryContainer
            : colors.surfaceContainerHighest,
        shape: CircleBorder(side: BorderSide(color: colors.outline)),
        child: InkWell(
          key: ValueKey('mobile-weight-$node'),
          customBorder: const CircleBorder(),
          onTap: fixed || _mobile.solved
              ? null
              : () => setState(() {
                  if (_mobile.setWeight(node, _selected)) _selected = null;
                }),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(child: Text(value?.toString() ?? '·')),
          ),
        ),
      ),
    );
  }
}

class _LeverLines extends CustomPainter {
  _LeverLines(this.positions, this.mobile, this.colors)
    : states = {
        for (final node in mobile.levers.keys) node: mobile.leverCorrect(node),
      };

  final Map<int, Offset> positions;
  final MobileBalance mobile;
  final ColorScheme colors;
  final Map<int, bool?> states;

  @override
  void paint(Canvas canvas, Size size) {
    for (final entry in mobile.levers.entries) {
      final pivot = positions[entry.key]!;
      final left = positions[entry.value.left]!;
      final right = positions[entry.value.right]!;
      final beam = pivot.dy + 34;
      final paint = Paint()
        ..strokeWidth = 2
        ..color = switch (states[entry.key]) {
          true => colors.primary,
          false => colors.error,
          null => colors.outline,
        };
      canvas.drawLine(pivot, Offset(pivot.dx, beam), paint);
      canvas.drawLine(Offset(left.dx, beam), Offset(right.dx, beam), paint);
      canvas.drawLine(Offset(left.dx, beam), left, paint);
      canvas.drawLine(Offset(right.dx, beam), right, paint);
    }
  }

  @override
  bool shouldRepaint(_LeverLines oldDelegate) => true;
}
