import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import 'number_star.dart';

class NumberStarScreen extends StatefulWidget {
  const NumberStarScreen({super.key});

  static String get title =>
      L.locale == 'ru' ? 'Числовая звезда' : 'Number star';

  static void open(BuildContext context) {
    Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const NumberStarScreen()));
  }

  @override
  State<NumberStarScreen> createState() => _NumberStarScreenState();
}

class _NumberStarScreenState extends State<NumberStarScreen> {
  var _index = 0;
  late var _board = NumberStar.board(_index);
  int? _selected;
  int? _inspectedLine;

  String _label(String ru, String en) => L.locale == 'ru' ? ru : en;

  void _reset() {
    _board = NumberStar.board(_index);
    _selected = null;
    _inspectedLine = null;
  }

  static const _position = [
    (2, 0, false),
    (0, 1, true),
    (1, 1, false),
    (2, 1, true),
    (3, 1, false),
    (4, 1, true),
    (0, 2, false),
    (1, 2, true),
    (2, 2, false),
    (3, 2, true),
    (4, 2, false),
    (2, 3, true),
  ];

  Widget _renderStar(BuildContext context, double width) {
    const left = 50.0;
    final step = (width - left - 6) / 6;
    final height = step * 1.7320508076;
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final inspected = _inspectedLine;
    final solved = _board.solved;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        width: width,
        height: 4 * height + 52,
        child: Stack(
          children: [
            for (final (index, (x, y, down)) in _position.indexed)
              Positioned(
                left: left + x * step,
                top: y * height,
                width: 2 * step,
                height: height,
                child: Builder(
                  builder: (context) {
                    final value = _board.valueAt(index);
                    final fixed = _board.given.containsKey(index);
                    final highlighted =
                        inspected != null &&
                        NumberStar.lines[inspected].contains(index);
                    final selected = _selected == index;
                    return ClipPath(
                      clipper: _Triangle(down),
                      child: Semantics(
                        label: _label(
                          'Клетка ${index + 1}',
                          'Cell ${index + 1}',
                        ),
                        selected: selected,
                        readOnly: fixed,
                        child: Material(
                          color: selected
                              ? colors.primaryContainer
                              : highlighted
                              ? colors.tertiaryContainer
                              : fixed
                              ? colors.surfaceContainerHighest
                              : colors.surface,
                          child: InkWell(
                            key: ValueKey('number-star-cell-$index'),
                            onTap: solved || fixed
                                ? null
                                : () => setState(() => _selected = index),
                            child: CustomPaint(
                              foregroundPainter: _TriangleBorder(
                                _Triangle(down),
                                selected ? colors.primary : colors.outline,
                                selected ? 3 : 1,
                              ),
                              child: Align(
                                alignment: Alignment(0, down ? -0.33 : 0.33),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    value?.toString() ?? '·',
                                    style: textTheme.titleMedium?.copyWith(
                                      fontWeight: fixed
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            for (final (index, (x, top, arrow)) in [
              (0.0, height * 1.5 - 22, '→'),
              (0.0, height * 2.5 - 22, '→'),
              (left, 3 * height + 4, '↗'),
              (left + 1.55 * step, 4 * height + 4, '↗'),
              (left + 4.45 * step - 48, 4 * height + 4, '↖'),
              (width - 48, 3 * height + 4, '↖'),
            ].indexed)
              Positioned(
                left: x,
                top: top,
                width: 48,
                height: 44,
                child: Semantics(
                  selected: inspected == index,
                  label: _label(
                    'Линия ${index + 1}, сумма ${_board.targets[index]}',
                    'Line ${index + 1}, total ${_board.targets[index]}',
                  ),
                  child: Tooltip(
                    message: _label('Показать линию', 'Highlight line'),
                    child: TextButton(
                      key: ValueKey('number-star-line-$index'),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        foregroundColor: colors.onSurface,
                        backgroundColor: inspected == index
                            ? colors.tertiaryContainer
                            : _board.lineCorrect(index)
                            ? colors.primaryContainer
                            : null,
                      ),
                      onPressed: () => setState(() {
                        _inspectedLine = inspected == index ? null : index;
                      }),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('$arrow ${_board.targets[index]}'),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final inspected = _inspectedLine;
    final solved = _board.solved;
    final inspectedValues = inspected == null
        ? null
        : [
            for (final cell in NumberStar.lines[inspected])
              _board.valueAt(cell)?.toString() ?? '·',
          ].join(' + ');
    final textTheme = Theme.of(context).textTheme;
    return GameShell(
      title: NumberStarScreen.title,
      allowPause: false,
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(
            '${_label('Задача', 'Puzzle')} ${_index + 1}/${NumberStar.boardCount}',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            _label(
              'Заполни звезду числами от 1 до 12, каждое используй один раз. Нажми на сумму у стрелки, чтобы увидеть её клетки.',
              'Fill the star with numbers 1 to 12, using each once. Tap a total beside an arrow to see its cells.',
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 370),
              child: LayoutBuilder(
                builder: (context, constraints) =>
                    _renderStar(context, constraints.maxWidth),
              ),
            ),
          ),
          if (inspected != null)
            Text(
              '$inspectedValues = ${_board.targets[inspected]}',
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
            ),
          if (!solved)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 4,
              runSpacing: 4,
              children: [
                for (var value = 1; value <= NumberStar.cellCount; value++)
                  OutlinedButton(
                    key: ValueKey('number-star-digit-$value'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.all(4),
                    ),
                    onPressed: selected == null || _board.isUsed(value)
                        ? null
                        : () => setState(() {
                            _board.put(selected, value);
                            _selected = null;
                          }),
                    child: Text('$value'),
                  ),
                IconButton(
                  tooltip: _label('Убрать число', 'Erase number'),
                  onPressed:
                      selected != null && _board.valueAt(selected) != null
                      ? () => setState(() => _board.put(selected, null))
                      : null,
                  icon: const Icon(Icons.backspace_outlined),
                ),
              ],
            ),
          if (solved)
            Semantics(
              liveRegion: true,
              child: Text(
                _label('Все суммы верны', 'All totals are correct'),
                key: const Key('number-star-solved'),
                style: textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: () => setState(_reset),
                child: Text(L.t('restart')),
              ),
              if (solved)
                FilledButton(
                  onPressed: () => setState(() {
                    _index = (_index + 1) % NumberStar.boardCount;
                    _reset();
                  }),
                  child: Text(_label('Следующая задача', 'Next puzzle')),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Triangle extends CustomClipper<Path> {
  const _Triangle(this.down);

  final bool down;

  @override
  Path getClip(Size size) {
    final base = down ? 0.0 : size.height;
    final apex = down ? size.height : 0.0;
    return Path()
      ..moveTo(0, base)
      ..lineTo(size.width / 2, apex)
      ..lineTo(size.width, base)
      ..close();
  }

  @override
  bool shouldReclip(_Triangle oldClipper) => down != oldClipper.down;
}

class _TriangleBorder extends CustomPainter {
  const _TriangleBorder(this.clip, this.color, this.width);

  final _Triangle clip;
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      clip.getClip(size),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }

  @override
  bool shouldRepaint(_TriangleBorder oldDelegate) =>
      clip.down != oldDelegate.clip.down ||
      color != oldDelegate.color ||
      width != oldDelegate.width;
}
