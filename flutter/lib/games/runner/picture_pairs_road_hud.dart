import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../picture_pairs/model.dart' show PairCard, TapResult;
import '../picture_pairs/screen.dart' show PairCardView;
import 'picture_pairs_road.dart';

class PicturePairsRoadHud extends StatelessWidget {
  const PicturePairsRoadHud({super.key, required this.run, required this.ink});
  final PicturePairsRoad run;
  final Color ink;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, constraints) {
      final size = min(68.0, (constraints.maxWidth - 20) / run.cardCount);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            switch (run.feedback) {
              TapResult.groupMatched => L.t('runnerPairsMatched'),
              TapResult.groupMissed => L.t('runnerPairsMissed'),
              _ =>
                run.previewing
                    ? L.t('runnerPairsWatch')
                    : L.t('runnerPairsChoose'),
            },
            key: const Key('runner-pairs-state'),
            textAlign: TextAlign.center,
            style: TextStyle(color: ink, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Row(
            textDirection: TextDirection.ltr,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < run.cardCount; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Builder(
                        builder: (_) {
                          final symbol = run.visibleSymbol(i);
                          return PairCardView(
                            key: ValueKey('runner-pairs-slot-$i'),
                            index: i,
                            // An unrevealed card has no face in the view or its semantics.
                            card: PairCard(symbol ?? 0)
                              ..matched = run.matched(i)
                              ..flipped = symbol != null,
                            size: size,
                            theme: run.theme,
                            faceUp: symbol != null,
                            lit: false,
                            onTap: null,
                            keyPrefix: 'runner-pairs-',
                          );
                        },
                      ),
                      Text('${i + 1}', style: TextStyle(color: ink)),
                    ],
                  ),
                ),
            ],
          ),
        ],
      );
    },
  );
}
