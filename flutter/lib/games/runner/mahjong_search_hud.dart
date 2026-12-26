import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../shell/l10n.dart';
import '../mahjong/model.dart'
    show StuckInput, mahjongStuckKey, shufflesLeft, undosPerLevel;
import '../mahjong/screen.dart' show MahjongBoard;
import 'mahjong_search_road.dart';

class MahjongSearchHud extends StatelessWidget {
  const MahjongSearchHud({
    super.key,
    required this.run,
    required this.ink,
    required this.updated,
  });

  final MahjongSearchRoad run;
  final Color ink;
  final ValueChanged<VoidCallback> updated;

  static String? cargoFace(MahjongSearchRoad run) => run.source == null
      ? null
      : MahjongBoard.face(run.tiles[run.source!].symbol);

  static Widget _face(String label, double size) => SvgPicture.asset(
    'assets/mahjong_faces/emoji_u${label.runes.first.toRadixString(16)}.svg',
    width: size,
    height: size,
    excludeFromSemantics: true,
  );

  Widget _text(String value, {String? id, double size = 13}) => Text(
    value,
    key: id == null ? null : ValueKey(id),
    textAlign: TextAlign.center,
    style: TextStyle(color: ink, fontSize: size, fontWeight: FontWeight.w700),
  );

  Widget _action(String id, String label, VoidCallback? onPressed) =>
      TextButton(
        key: ValueKey(id),
        style: TextButton.styleFrom(
          foregroundColor: ink,
          visualDensity: VisualDensity.compact,
        ),
        onPressed: onPressed == null ? null : () => updated(onPressed),
        child: Text(label),
      );

  @override
  Widget build(BuildContext context) {
    final face = cargoFace(run);
    if (run.aimedGate case final lane? when face != null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          _face(face, 28),
          const SizedBox(width: 6),
          _text(
            '${run.source! + 1} → ${run.gates[lane]}',
            id: 'runner-mahjong-transit',
          ),
        ],
      );
    }
    final stuck = mahjongStuckKey(
      StuckInput(
        openPairs: run.openPairs,
        shufflesLeft: shufflesLeft(run.cfg.shuffles, run.shuffles),
        shuffleDeals: run.canShuffleRemaining,
        canUndo: run.canUndo,
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (face != null) ...[_face(face, 21), const SizedBox(width: 6)],
            Flexible(
              child: _text(
                L.t(face == null ? 'runnerMahjongPick' : 'runnerMahjongCarry'),
                id: 'runner-mahjong-step',
              ),
            ),
          ],
        ),
        MahjongBoard(
          key: const ValueKey('runner-mahjong-board'),
          tiles: run.tiles,
          alive: run.alive,
          selected: run.source,
          blockers: run.blockers,
          hidden: false,
          won: false,
          height: 166,
          numbered: true,
          onTap: (tile) => updated(() => run.stageTile(tile)),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (var p = 0; p < run.pages; p++)
              _action(
                'runner-mahjong-page-$p',
                '${p * MahjongSearchRoad.lanesPerPage + 1}–${(p + 1) * MahjongSearchRoad.lanesPerPage}',
                run.page != p && run.canEdit && run.source != null
                    ? () => run.setPage(p)
                    : null,
              ),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            _action(
              'runner-mahjong-undo',
              '${L.t('btn_undo')} · ${undosPerLevel - run.undos}',
              run.canUndo ? run.undoPair : null,
            ),
            _action(
              'runner-mahjong-shuffle',
              L.t('mjShufflesLeft'),
              run.canShuffleRemaining ? run.shuffleRemaining : null,
            ),
          ],
        ),
        if (stuck != null) _text(L.t(stuck), size: 12),
        if (stuck == 'mahjongStuckRestart')
          _action('runner-mahjong-restart', L.t('restart'), () {
            run.restart();
            run.resume();
          }),
      ],
    );
  }
}
