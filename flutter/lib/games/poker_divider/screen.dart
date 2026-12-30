import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';
import 'board.dart';
import 'deals.dart';
import 'model.dart';

const pokerDividerRoute = '/games/poker-divider';
const pokerDividerGameId = 'poker_divider';

String _handName(PokerRegionHand hand) => switch (hand) {
  PokerRegionHand.highCard => L.t('worldPokerHighCard'),
  PokerRegionHand.pair => L.t('layoutHandPair'),
  PokerRegionHand.twoPair => L.t('worldPokerTwoPair'),
  PokerRegionHand.three => L.t('layoutHandThree'),
  PokerRegionHand.straight => L.t('layoutHandStraight'),
  PokerRegionHand.flush => L.t('layoutHandFlush'),
  PokerRegionHand.fullHouse => L.t('layoutHandFullHouse'),
  PokerRegionHand.four => L.t('worldPokerFour'),
  PokerRegionHand.straightFlush => L.t('layoutHandStraightFlush'),
  PokerRegionHand.royalFlush => L.t('layoutHandRoyalFlush'),
};

class PokerDividerScreen extends StatefulWidget {
  const PokerDividerScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<PokerDividerScreen> createState() => _PokerDividerScreenState();
}

class _PokerDividerScreenState extends State<PokerDividerScreen> {
  late final _personal = SpatialCourse.personal;
  late final _draft = ResumeStore(
    widget.state,
    pokerDividerGameId,
    1,
    profile: widget.state.activeProfile,
  );
  late final _ladder = LevelLadder(
    gameId: pokerDividerGameId,
    store: SharedLevelStore(widget.state),
    maxLevel: pokerDividerCourse.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  final _undo = <(List<int>, Set<int>)>[];
  late List<int> _regions = _empty(_deal);
  Set<int> _selection = const {};
  var _level = 1;
  var _ready = false;
  var _won = false;
  String? _notice;
  Future<void> _writes = Future.value();

  String get _title => L.t('worldPokerDivider');
  String get _rule => L.t('worldPokerDividerRule');
  PokerDividerDeal get _deal => pokerDividerCourse[_level - 1];

  List<int> _empty(PokerDividerDeal deal) => List.filled(deal.cards.length, -1);
  Set<int> _cellsIn(List<int> ids, int region) => {
    for (final (i, id) in ids.indexed)
      if (id == region) i,
  };

  List<PokerRegionHand>? _remaining(List<int> ids) {
    if (ids.length != _deal.cards.length ||
        ids.any((id) => id < -1 || id >= _deal.targets.length)) {
      return null;
    }
    final remaining = [..._deal.targets];
    for (final id in ids.toSet()) {
      if (id < 0) continue;
      if (!remaining.remove(_deal.classify(_cellsIn(ids, id)))) return null;
    }
    return remaining;
  }

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    await _ladder.load();
    if (!mounted) return;
    final saved = _personal ? _draft.peek() : null;
    setState(() {
      _level = _completion.playingLevel;
      _regions = _empty(_deal);
      final ids = saved?['regions'];
      final selected = saved?['selection'];
      if (!GamePreset.params.containsKey('menuReplayLevel') &&
          saved?['level'] == _level &&
          ids is List &&
          ids.every((v) => v is int)) {
        final regions = ids.cast<int>();
        final remaining = _remaining(regions);
        if (remaining != null && remaining.isNotEmpty) {
          _regions = regions.toList();
          if (selected is List &&
              selected.length <= 5 &&
              selected.every(
                (i) =>
                    i is int &&
                    i >= 0 &&
                    i < regions.length &&
                    regions[i] == -1,
              )) {
            _selection = selected.cast<int>().toSet();
          }
        }
      }
      _ready = true;
    });
  }

  void _save() {
    if (!_personal) return;
    final level = _level;
    final regions = _regions;
    final selection = _selection.toList();
    final clear = _won || (selection.isEmpty && regions.every((r) => r < 0));
    _writes = _writes
        .then((_) async {
          if (clear) {
            await _draft.clear();
          } else {
            await _draft.save({
              'level': level,
              'regions': regions,
              'selection': selection,
            });
          }
        })
        .catchError((Object _) {});
  }

  void _restart(int level) {
    _completion.reset();
    setState(() {
      _level = level;
      _regions = _empty(_deal);
      _selection = const {};
      _undo.clear();
      _notice = null;
      _won = false;
    });
    _save();
  }

  void _press(int cell) {
    if (!_ready || _won) return;
    final region = _regions[cell];
    final selection = {..._selection};
    final ids = [..._regions];
    if (region >= 0) {
      if (selection.isNotEmpty) {
        _reject(L.t('worldPokerClearSelection'));
        return;
      }
      selection.addAll(_cellsIn(ids, region));
      for (final index in selection) {
        ids[index] = -1;
      }
      _edit(ids, selection);
      return;
    }

    if (selection.remove(cell)) {
      _edit(ids, selection);
      return;
    }
    if (selection.length == 5) {
      _reject(L.t('worldPokerClearSelection'));
      return;
    }
    if (selection.isNotEmpty &&
        !_deal.neighbors(cell).any(selection.contains)) {
      _reject(L.t('worldPokerAdjacent'));
      return;
    }
    selection.add(cell);
    if (selection.length == 5) {
      final hand = _deal.classify(selection);
      final remaining = _remaining(ids)!;
      if (remaining.contains(hand)) {
        final slot = Iterable<int>.generate(_deal.targets.length)
            .firstWhere((id) => !ids.contains(id));
        for (final index in selection) {
          ids[index] = slot;
        }
        selection.clear();
      } else {
        _edit(
          ids,
          selection,
          notice: hand == null
              ? L.t('worldPokerAdjacent')
              : L.f('worldPokerHandUnavailable', {'hand': _handName(hand)}),
        );
        return;
      }
    }
    _edit(ids, selection);
  }

  void _reject(String notice) {
    setState(() => _notice = notice);
    unawaited(_completion.rejectBoard());
  }

  void _edit(List<int> ids, Set<int> selection, {String? notice}) {
    setState(() {
      _undo.add((_regions, _selection));
      _regions = ids;
      _selection = selection;
      _notice = notice;
      _won = _deal.solved(ids);
    });
    _save();
    if (_won) {
      unawaited(_finish());
    } else if (notice != null) {
      unawaited(_completion.rejectBoard());
    } else {
      _completion.editAccepted();
    }
  }

  void _rewind() {
    final (regions, selection) = _undo.removeLast();
    setState(() {
      _regions = regions;
      _selection = selection;
      _notice = null;
    });
    _completion.editAccepted();
    _save();
  }

  Future<void> _finish() async {
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() {});
  }

  Widget _preview(int level) {
    final deal = pokerDividerCourse[level - 1];
    return SizedBox(
      height: 150,
      child: PokerDividerBoard(deal: deal, regions: _empty(deal)),
    );
  }

  NativeSpatialLesson _lesson() {
    final deal = PokerDividerDeal(
      width: 5,
      height: 1,
      cards: const [
        (rank: 14, suit: 1),
        (rank: 2, suit: 2),
        (rank: 3, suit: 3),
        (rank: 4, suit: 4),
        (rank: 5, suit: 1),
      ],
      targets: const [PokerRegionHand.straight],
    );
    return NativeSpatialLesson([
      (
        explanation: L.t('worldPokerDividerLesson'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: PokerDividerBoard(
            deal: deal,
            regions: _empty(deal),
            selection: const {0, 1, 2, 3},
          ),
        ),
      ),
      (
        explanation: L.t('worldPokerDividerLessonResult'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: PokerDividerBoard(deal: deal, regions: const [0, 0, 0, 0, 0]),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final remaining = _remaining(_regions) ?? _deal.targets;
    return SpatialCourse(
      ladder: _ladder,
      ready: _ready,
      rule: _rule,
      route: pokerDividerRoute,
      prepare: _restart,
      nativeLesson: _lesson,
      levelPreview: _preview,
      game: GameShell(
        title: _title,
        onRules: () => showGameRules(context, title: _title, ruleText: _rule),
        hud: [spatialLevelHud(_level - 1, pokerDividerCourse.length)],
        levelMap: _ready && _personal,
        playLevel: _personal
            ? (level) => SpatialCourse.play(context, _ladder, level, _restart)
            : null,
        pauseActions: [
          PauseAction(
            label: L.t('restart'),
            icon: Icons.refresh_rounded,
            onPressed: () {
              _ladder.restoreAttemptLevel(_level);
              _restart(_level);
            },
          ),
        ],
        field: (_, _) => !_ready
            ? const Center(child: CircularProgressIndicator())
            : Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 2,
                      children: [
                        for (final hand in _deal.targets.toSet())
                          Text(
                            '${_handName(hand)} ×${remaining.where((target) => target == hand).length}',
                            key: ValueKey(
                              'poker-divider-remaining-${hand.name}',
                            ),
                          ),
                      ],
                    ),
                    Expanded(
                      child: PokerDividerBoard(
                        deal: _deal,
                        regions: _regions,
                        selection: _selection,
                        invalid: _notice != null,
                        onCell: _won ? null : _press,
                      ),
                    ),
                    if (!_won)
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _notice ?? L.t('worldPokerDividerPrompt'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                  ],
                ),
              ),
        auxRow: !_ready || _won
            ? null
            : AuxBar(
                children: [
                  AuxAction(
                    label: L.t('a11yErase'),
                    icon: Icons.backspace_outlined,
                    onPressed: _selection.isEmpty
                        ? null
                        : () => _edit(_regions, const {}),
                  ),
                  AuxAction(
                    label: L.t('btn_undo'),
                    icon: Icons.undo_rounded,
                    onPressed: _undo.isEmpty ? null : _rewind,
                  ),
                ],
              ),
        toolbar: _won
            ? _completion.inlineResult(
                context,
                playNext: () {
                  if (_level == pokerDividerCourse.length) {
                    _ladder.restoreAttemptLevel(_level);
                    _restart(_level);
                  } else {
                    unawaited(
                      SpatialCourse.play(
                        context,
                        _ladder,
                        _level + 1,
                        _restart,
                      ),
                    );
                  }
                },
              )
            : null,
      ),
    );
  }

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }
}
