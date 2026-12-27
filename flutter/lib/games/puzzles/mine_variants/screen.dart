import 'package:flutter/material.dart';

import '../../../shell/puzzle_cover_art.dart';

import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import 'hex_mine_loop_screen.dart';
import 'model.dart';

class MineVariantScreen extends StatefulWidget {
  const MineVariantScreen({super.key, required this.magic});

  final bool magic;

  static String title(bool magic) => L.locale == 'ru'
      ? (magic ? 'Магический сапёр' : 'Соседи')
      : (magic ? 'Magic mines' : 'Number neighbors');

  static void choose(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final magic in [true, false])
              ListTile(
                leading: PuzzleCover(magic ? '053' : '066', size: 40),
                title: Text(title(magic)),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => MineVariantScreen(magic: magic),
                    ),
                  );
                },
              ),
            ListTile(
              leading: const PuzzleCover('122', size: 40),
              title: Text(HexMineLoopScreen.title),
              onTap: () {
                Navigator.of(sheetContext).pop();
                Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => const HexMineLoopScreen()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  State<MineVariantScreen> createState() => _MineVariantScreenState();
}

class _MineVariantScreenState extends State<MineVariantScreen> {
  final _magic = MagicMines();
  final _neighbors = NumberNeighbors();
  var _selected = 0;

  @override
  Widget build(BuildContext context) {
    final ru = L.locale == 'ru';
    final magic = widget.magic;
    final side = magic ? MagicMines.side : NumberNeighbors.side;
    final cells = magic ? _magic.cells : _neighbors.cells;
    final won = magic ? _magic.solved : _neighbors.solved;
    final labels = magic ? MagicMines.symbols : List.generate(9, (i) => '$i');
    final colors = Theme.of(context).colorScheme;
    final rules = magic
        ? (ru
              ? 'Помести по одной фигуре каждого вида в каждую строку и столбец. Числа показывают количество соседних фигур, включая диагонали.'
              : 'Place one of each symbol in every row and column. Each clue counts adjacent symbols, including diagonals.')
        : (ru
              ? 'Заполни как можно больше клеток. Каждое число равно числу занятых соседей, включая диагонали. В строках и столбцах числа не повторяются.'
              : 'Fill as many cells as possible. Each number counts its occupied neighbors, including diagonals. No number repeats in a row or column.');
    return GameShell(
      title: MineVariantScreen.title(magic),
      allowPause: false,
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(rules),
          if (!magic) Text('${_neighbors.count}/${NumberNeighbors.goal}'),
          const SizedBox(height: 12),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: side,
                  mainAxisSpacing: 3,
                  crossAxisSpacing: 3,
                ),
                itemCount: cells.length,
                itemBuilder: (context, cell) {
                  final clue = magic ? _magic.clue(cell) : null;
                  final value = cells[cell];
                  return Material(
                    color: clue == null
                        ? colors.surfaceContainerHighest
                        : colors.tertiaryContainer,
                    child: InkWell(
                      onTap: won || clue != null
                          ? null
                          : () => setState(() {
                              if (magic) {
                                _magic.place(cell, _selected);
                              } else {
                                cells[cell] = _selected;
                              }
                            }),
                      child: Center(
                        child: Text(
                          clue != null
                              ? '$clue'
                              : value < 0
                              ? '·'
                              : labels[value],
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          Wrap(
            spacing: 6,
            children: [
              for (var i = 0; i < labels.length; i++)
                ChoiceChip(
                  label: Text(labels[i]),
                  selected: _selected == i,
                  onSelected: (_) => setState(() => _selected = i),
                ),
              ChoiceChip(
                label: Text(ru ? 'Стереть' : 'Erase'),
                selected: _selected == -1,
                onSelected: (_) => setState(() => _selected = -1),
              ),
            ],
          ),
          if (won) Text(ru ? 'Задача решена' : 'Puzzle solved'),
          OutlinedButton(
            onPressed: () =>
                setState(() => cells.fillRange(0, cells.length, -1)),
            child: Text(L.t('restart')),
          ),
        ],
      ),
    );
  }
}
