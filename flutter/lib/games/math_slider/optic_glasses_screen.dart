import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import 'optic_glasses.dart';

String _label(String ru, String en) => L.locale == 'ru' ? ru : en;

class OpticGlassesScreen extends StatefulWidget {
  const OpticGlassesScreen({super.key});

  static String get title => _label('Оптические очки', 'Optical glasses');

  static void open(BuildContext context) {
    Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const OpticGlassesScreen()));
  }

  @override
  State<OpticGlassesScreen> createState() => _OpticGlassesScreenState();
}

class _OpticGlassesScreenState extends State<OpticGlassesScreen> {
  var _stage = 0;
  var _links = false;
  int? _selected;
  int? _activeRay;

  OpticGlasses get _board => OpticGlasses.boards[_stage];
  late var _labels = _initialLabels;
  late var _pairs = {..._board.fixedPairs};

  List<String?> get _initialLabels => [
    for (var cell = 0; cell < _board.cells.length; cell++)
      _board.fixedLabels[cell],
  ];

  void _select(int cell) {
    setState(() {
      if (!_links) {
        _selected = _board.fixedLabels.containsKey(cell) ? null : cell;
        return;
      }
      if (_selected == null) {
        _selected = cell;
        return;
      }
      final previous = _selected!;
      _selected = null;
      if (!_board.adjacent(previous, cell)) return;
      final pair = OpticGlasses.pair(previous, cell);
      if (_board.fixedPairs.contains(pair)) return;
      if (_pairs.remove(pair)) return;
      if (_pairs.any(
        (edge) =>
            edge.$1 == cell ||
            edge.$2 == cell ||
            edge.$1 == previous ||
            edge.$2 == previous,
      )) {
        return;
      }
      _pairs.add(pair);
    });
  }

  @override
  Widget build(BuildContext context) {
    final board = _board;
    final ray = _activeRay == null ? null : board.rays[_activeRay!];
    final rayValue = ray == null ? null : board.rayValue(ray, _labels);
    final solved = board.solves(_labels, _pairs);
    final theme = Theme.of(context);
    return GameShell(
      title: OpticGlassesScreen.title,
      onBack: () => Navigator.of(context).pop(),
      allowPause: false,
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final (stage, level) in OpticGlasses.boards.indexed)
                ChoiceChip(
                  key: ValueKey('optics-stage-$stage'),
                  label: Text('±${level.power}'),
                  selected: stage == _stage,
                  onSelected: (selected) {
                    if (!selected) return;
                    setState(() {
                      _stage = stage;
                      _labels = _initialLabels;
                      _pairs = {..._board.fixedPairs};
                      _selected = null;
                      _activeRay = null;
                    });
                  },
                ),
            ],
          ),
          Text(
            _label(
              'Соедини соседние линзы: знак и цифру либо две тёмные линзы. Каждые очки от −${board.power} до +${board.power}, кроме нуля, встречаются один раз. Прочитай подсказанные линии в направлении стрелки, пропуская тёмные линзы.',
              'Join adjacent lenses: a sign with a digit or two dark lenses. Use each prescription from −${board.power} to +${board.power} except zero once. Read the marked expressions in arrow direction, skipping dark lenses.',
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(_label('Наклейки', 'Stickers')),
                selected: !_links,
                onSelected: (_) => setState(() {
                  _links = false;
                  _selected = null;
                }),
              ),
              ChoiceChip(
                key: const Key('optics-connect'),
                label: Text(_label('Соединить', 'Connect')),
                selected: _links,
                onSelected: (_) => setState(() {
                  _links = true;
                  _selected = null;
                }),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final radius = board.radius;
              final step = math.min(
                58.0,
                constraints.maxWidth / (radius * 2 + 1),
              );
              final height = step * (radius * math.sqrt(3) + 1);
              final positions = [
                for (final (q, r) in board.cells)
                  Offset(
                    (q + r / 2 + radius + .5) * step,
                    (r * math.sqrt(3) / 2 + radius * math.sqrt(3) / 2 + .5) *
                        step,
                  ),
              ];
              return Align(
                child: SizedBox(
                  width: step * (radius * 2 + 1),
                  height: height,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _OpticLinks(
                            positions: positions,
                            pairs: _pairs.toSet(),
                            fixed: board.fixedPairs,
                            ray: ray,
                            colors: theme.colorScheme,
                          ),
                        ),
                      ),
                      for (final (index, point) in positions.indexed)
                        Positioned(
                          left: point.dx - step * .46,
                          top: point.dy - step * .46,
                          width: step * .92,
                          height: step * .92,
                          child: _lens(theme, index, ray),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          if (!_links)
            Wrap(
              spacing: 5,
              runSpacing: 4,
              children: [
                for (final token in [
                  '+',
                  '-',
                  for (var n = 1; n <= board.power; n++) '$n',
                  OpticGlasses.dark,
                ])
                  OutlinedButton(
                    key: ValueKey('optics-label-$token'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.all(6),
                    ),
                    onPressed: _selected == null
                        ? null
                        : () => setState(() => _labels[_selected!] = token),
                    child: Text(
                      token == OpticGlasses.dark
                          ? _label('Тёмная', 'Dark')
                          : token.replaceAll('-', '−'),
                    ),
                  ),
                IconButton(
                  tooltip: _label('Стереть наклейку', 'Clear sticker'),
                  onPressed: _selected == null || _labels[_selected!] == null
                      ? null
                      : () => setState(() => _labels[_selected!] = null),
                  icon: const Icon(Icons.backspace_outlined),
                ),
              ],
            ),
          Text(
            _label(
              'Выбери подсказку, чтобы увидеть её направление.',
              'Select a clue to see its direction.',
            ),
          ),
          Wrap(
            spacing: 5,
            children: [
              for (final (index, clue) in board.rays.indexed)
                ChoiceChip(
                  key: ValueKey('optics-ray-$index'),
                  label: Text('${_arrow(board, clue)} ${clue.total}'),
                  selected: _activeRay == index,
                  onSelected: (selected) =>
                      setState(() => _activeRay = selected ? index : null),
                ),
            ],
          ),
          if (ray != null)
            Text(
              '${_label('Выражение', 'Expression')} ${ray.cells.map((cell) => _labels[cell] ?? '·').where((v) => v != OpticGlasses.dark).join()}'
              '${rayValue == null ? '' : ' = $rayValue'}',
            ),
          if (solved)
            Semantics(
              liveRegion: true,
              child: Text(
                _label('Все очки собраны', 'All glasses matched'),
                key: const Key('optics-solved'),
                style: theme.textTheme.titleMedium,
              ),
            ),
        ],
      ),
    );
  }

  String _arrow(OpticGlasses board, OpticRay ray) {
    final (q, r) = board.cells[ray.cells.first];
    final (endQ, endR) = board.cells[ray.cells.last];
    final right = 2 * (endQ - q) + endR - r > 0;
    if (endR == r) return right ? '→' : '←';
    return endR > r ? (right ? '↘' : '↙') : (right ? '↗' : '↖');
  }

  Widget _lens(ThemeData theme, int index, OpticRay? ray) {
    final colors = theme.colorScheme;
    final token = _labels[index];
    final dark = token == OpticGlasses.dark;
    final selected = _selected == index;
    final highlighted = ray?.cells.contains(index) ?? false;
    final fixed = _board.fixedLabels.containsKey(index);
    final start = ray?.cells.first == index;
    return Semantics(
      button: true,
      selected: selected,
      label: dark ? _label('Тёмная линза', 'Dark lens') : null,
      child: Material(
        shape: CircleBorder(
          side: BorderSide(
            color: selected || highlighted
                ? colors.primary
                : colors.outlineVariant,
            width: start || selected ? 3 : 1,
          ),
        ),
        color: dark
            ? colors.inverseSurface
            : highlighted
            ? colors.primaryContainer
            : colors.surfaceContainerHigh,
        child: InkWell(
          key: ValueKey('optics-cell-$index'),
          customBorder: const CircleBorder(),
          onTap: () => _select(index),
          child: Center(
            child: Text(
              dark ? '' : token?.replaceAll('-', '−') ?? '·',
              style: theme.textTheme.titleMedium?.copyWith(
                color: dark ? colors.onInverseSurface : colors.onSurface,
                fontWeight: fixed ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OpticLinks extends CustomPainter {
  const _OpticLinks({
    required this.positions,
    required this.pairs,
    required this.fixed,
    required this.ray,
    required this.colors,
  });

  final List<Offset> positions;
  final Set<LensPair> pairs;
  final Set<LensPair> fixed;
  final OpticRay? ray;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (ray case final active?) {
      final first = positions[active.cells.first];
      final last = positions[active.cells.last];
      canvas.drawLine(
        first,
        last,
        Paint()
          ..color = colors.primary
          ..strokeWidth = 2,
      );
    }
    for (final (a, b) in pairs) {
      canvas.drawLine(
        positions[a],
        positions[b],
        Paint()
          ..color = fixed.contains((a, b)) ? colors.onSurface : colors.tertiary
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OpticLinks oldDelegate) =>
      oldDelegate.ray != ray ||
      oldDelegate.pairs != pairs ||
      oldDelegate.positions != positions ||
      oldDelegate.colors != colors;
}
