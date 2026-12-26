import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import 'goods_runner.dart';

class GoodsRunnerHud extends StatelessWidget {
  const GoodsRunnerHud({super.key, required this.run});
  final GoodsRunner run;

  Widget _stock(int type, double size) => Image.asset(
    'assets/goods/good$type.webp',
    width: size,
    height: size,
    fit: BoxFit.contain,
  );

  @override
  Widget build(BuildContext context) {
    final cargo = run.cargo;
    if (cargo == null) return const SizedBox.shrink();
    const labelStyle = TextStyle(
      color: Colors.white,
      fontWeight: FontWeight.w700,
    );
    return Column(
      key: const Key('runner-goods-board'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(L.t('runnerGoodsCargo'), style: labelStyle),
            const SizedBox(width: 8),
            KeyedSubtree(
              key: ValueKey('runner-goods-cargo-${cargo.type}'),
              child: _stock(cargo.type, 33),
            ),
            const SizedBox(width: 8),
            const Text('×3', style: labelStyle),
          ],
        ),
        Row(
          children: [
            for (final shelf in run.shelves)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: 4,
                  ),
                  child: Container(
                    key: ValueKey(
                      'runner-goods-shelf-${GoodsRunner.shelfName(shelf)}',
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xff352a24),
                      border: Border.all(color: const Color(0xffb38254)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${GoodsRunner.shelfName(shelf)} · ${run.board.cells[shelf].length}/${run.board.capOf(shelf)}',
                          style: labelStyle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(
                          height: 28,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < run.board.capOf(shelf); i++)
                                Flexible(
                                  child: i < run.board.cells[shelf].length
                                      ? _stock(run.board.cells[shelf][i], 25)
                                      : const Icon(
                                          Icons.circle_outlined,
                                          color: Color(0xffcda685),
                                          size: 12,
                                        ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
