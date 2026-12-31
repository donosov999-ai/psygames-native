import 'package:flutter/material.dart';

import '../../shell/hub_screen.dart';
import 'levels.dart';
import 'modes.dart';
import 'reject_why.dart' show variantRuleKey;
import 'screen.dart' show SudokuBoardView;
import 'variant_boards.dart';

/// Названия режимов в словаре: списком, чтобы их собрал `tools/embed-l10n.mjs`.
const sudokuVariantNameKeys = <String>[
  'sudokuVariant_diagonal',
  'sudokuVariant_hyper',
  'sudokuVariant_jigsaw',
  'sudokuVariant_argyle',
  'sudokuVariant_antiking',
  'sudokuVariant_antiknight',
  'sudokuVariant_nonconsec',
  'sudokuVariant_evenodd',
  'sudokuVariant_kropki',
  'sudokuVariant_xv',
  'sudokuVariant_thermo',
  'sudokuVariant_arrow',
  'sudokuVariant_palindrome',
  'sudokuVariant_renban',
  'sudokuVariant_whisper',
  'sudokuVariant_between',
  'sudokuVariant_lockout',
  'sudokuVariant_regionsum',
  'sudokuVariant_sandwich',
  'sudokuVariant_xsums',
  'sudokuVariant_littlekiller',
  'sudokuVariant_cipher',
  'sudokuVariant_fog',
  'sudokuVariant_chaos',
  'sudokuVariant_thermoknight',
  'sudokuVariant_thermocage',
  'sudokuVariant_killerdiag',
  'sudokuVariant_sandparity',
  'sudokuVariant_doublers',
  'sudokuVariant_negators',
  'sudokuVariant_schrodinger',
];

String sudokuVariantNameKey(SideMode mode) => 'sudokuVariant_${mode.name}';

String sudokuVariantRoute(SideMode mode) => '/games/sudoku?mode=${mode.name}';

String _icon(SideMode mode) => switch (mode) {
  SideMode.thermo => 'trending-up',
  SideMode.thermoknight => 'flash',
  SideMode.thermocage => 'flask',
  SideMode.arrow => 'arrow-forward',
  SideMode.diagonal => 'swap-horizontal',
  SideMode.killerdiag => 'calculator',
  SideMode.argyle => 'diamond',
  SideMode.antiknight => 'shield',
  SideMode.antiking => 'warning',
  SideMode.nonconsec => 'remove-circle',
  SideMode.hyper => 'albums',
  SideMode.jigsaw => 'extension-puzzle',
  SideMode.chaos => 'shuffle',
  SideMode.evenodd => 'contrast',
  SideMode.kropki => 'ellipse',
  SideMode.xv => 'add-circle',
  SideMode.sandwich => 'layers',
  SideMode.sandparity => 'reorder-four',
  SideMode.whisper => 'ear',
  SideMode.renban => 'polygon',
  SideMode.regionsum => 'git-network',
  SideMode.palindrome => 'git-compare',
  SideMode.between => 'swap-vertical',
  SideMode.lockout => 'link',
  SideMode.littlekiller => 'navigate',
  SideMode.xsums => 'analytics',
  SideMode.cipher => 'text',
  SideMode.fog => 'cloud',
  SideMode.schrodinger => 'cube',
  SideMode.doublers => 'copy',
  SideMode.negators => 'swap-horizontal',
  _ => 'grid',
};

/// Карточки режимов для окна семьи.
final sudokuVariantCards = <HubCard>[
  for (final mode in sudokuVariantModes)
    HubCard(
      route: sudokuVariantRoute(mode),
      icon: _icon(mode),
      nameKey: sudokuVariantNameKey(mode),
      descKey: variantRuleKey(mode.name)!,
      type: null,
      levelKey: 'sudoku_${mode.name}',
    ),
];

final sudokuVariantExamples = <String, Widget>{
  for (final mode in sudokuVariantModes)
    sudokuVariantRoute(mode): SudokuVariantPreview(
      mode,
      key: ValueKey('hub-mode-field-${sudokuVariantRoute(mode)}'),
    ),
};

/// Живое поле первого уровня режима в окне семьи. Партию не начинает.
class SudokuVariantPreview extends StatelessWidget {
  const SudokuVariantPreview(this.mode, {super.key});

  final SideMode mode;

  static final _boards = <SideMode, Future<SudokuBoard?>>{};

  Future<SudokuBoard?> _load() async {
    final boards = await loadVariantBoards(mode);
    final side = boards.boardAt(mode, 1, 0);
    return side == null ? null : variantAsLadder(mode, side);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<SudokuBoard?>(
    future: _boards[mode] ??= _load(),
    builder: (context, snapshot) {
      final board = snapshot.data;
      if (board == null) return const SizedBox.square(dimension: 256);
      return SizedBox.square(
        dimension: 256,
        child: SudokuBoardView(
          board: board,
          grid: board.puzzle,
          given: [
            for (final row in board.puzzle) [for (final v in row) v != 0],
          ],
          marks: const [],
          colors: const [],
          selected: null,
          height: 256,
        ),
      );
    },
  );
}
