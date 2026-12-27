import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import 'shooting_gallery.dart';

String _label(String ru, String en) => L.locale == 'ru' ? ru : en;

class ShootingGalleryScreen extends StatefulWidget {
  const ShootingGalleryScreen({super.key});

  static String get title => _label('Стрельбище', 'Shooting gallery');

  static void open(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const ShootingGalleryScreen()),
    );
  }

  @override
  State<ShootingGalleryScreen> createState() => _ShootingGalleryScreenState();
}

class _ShootingGalleryScreenState extends State<ShootingGalleryScreen> {
  var _stage = 0;
  final _shots = <int>{};

  @override
  Widget build(BuildContext context) {
    final board = ShootingGallery.stages[_stage];
    final theme = Theme.of(context);
    final total = board.total(_shots);
    final complete = _shots.length == board.size;
    final solved = complete && board.solves(_shots);
    return GameShell(
      title: ShootingGalleryScreen.title,
      allowPause: false,
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final (index, item) in ShootingGallery.stages.indexed)
                ChoiceChip(
                  key: ValueKey('gallery-stage-${item.size}'),
                  label: Text('${item.size}×${item.size}'),
                  selected: index == _stage,
                  onSelected: (selected) {
                    if (!selected) return;
                    setState(() {
                      _stage = index;
                      _shots.clear();
                    });
                  },
                ),
            ],
          ),
          Text(
            _label(
              'Выбери ровно по одной клетке в каждой строке и колонке, чтобы сумма была как можно ближе к цели.',
              'Select exactly one cell per row and column. Get as close to the target as possible.',
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${_label('Цель', 'Target')} ${board.target}   ·   ${_label('Сумма', 'Total')} $total',
            style: theme.textTheme.titleMedium,
            key: const Key('gallery-total'),
          ),
          Text(
            '${_label('Выбрано', 'Selected')} ${_shots.length}/${board.size}',
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = math.min(490.0, constraints.maxWidth);
              final cellWidth = (width - (board.size - 1) * 3) / board.size;
              return Align(
                child: SizedBox(
                  width: width,
                  child: GridView.count(
                    crossAxisCount: board.size,
                    mainAxisSpacing: 3,
                    crossAxisSpacing: 3,
                    childAspectRatio: cellWidth / math.max(44, cellWidth),
                    physics: const NeverScrollableScrollPhysics(),
                    shrinkWrap: true,
                    children: [
                      for (final (index, number) in board.values.indexed)
                        _cell(board, index, number, theme),
                    ],
                  ),
                ),
              );
            },
          ),
          if (complete)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  solved
                      ? _label(
                          'Лучшее приближение найдено',
                          'Best possible total found',
                        )
                      : _label(
                          'Попробуй уменьшить разницу',
                          'Try to get closer',
                        ),
                  key: ValueKey(solved ? 'gallery-solved' : 'gallery-improve'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ),
          if (_shots.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => setState(_shots.clear),
                child: Text(L.t('clear')),
              ),
            ),
        ],
      ),
    );
  }

  Widget _cell(ShootingGallery board, int index, int number, ThemeData theme) {
    final selected = _shots.contains(index);
    final enabled = selected || board.canSelect(_shots, index);
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        key: ValueKey('gallery-cell-$index'),
        style: OutlinedButton.styleFrom(
          backgroundColor: selected ? theme.colorScheme.primaryContainer : null,
          foregroundColor: selected
              ? theme.colorScheme.onPrimaryContainer
              : null,
          padding: const EdgeInsets.all(3),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          side: BorderSide(
            color: selected
                ? theme.colorScheme.primary
                : theme.colorScheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        onPressed: enabled
            ? () => setState(() {
                if (!_shots.remove(index)) _shots.add(index);
              })
            : null,
        child: FittedBox(fit: BoxFit.scaleDown, child: Text('$number')),
      ),
    );
  }
}
