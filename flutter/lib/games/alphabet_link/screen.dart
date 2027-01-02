import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../shell/game_sound_family.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/hub_screen.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/resume_store.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../dots_connect/board.dart';
import '../dots_connect/model.dart';
import '../spatial_hub/native_lesson.dart';
import '../word_puzzles/locale.dart';
import 'bank.dart';

const alphabetLinkRoute = '/games/alphabet-link';

String _boardId(String language) =>
    wordPuzzleProgressId('alphabet_link', language);

HubCard? alphabetLinkCard(String language) =>
    !alphabetLinkBanks.containsKey(language)
    ? null
    : HubCard(
        route: alphabetLinkRoute,
        icon: 'text',
        nameKey: 'alphabetLinkTitle',
        descKey: 'alphabetLinkRules',
        type: null,
        levelKey: _boardId(language),
      );

class AlphabetLinkScreen extends StatefulWidget {
  const AlphabetLinkScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<AlphabetLinkScreen> createState() => _AlphabetLinkState();
}

class _AlphabetLinkState extends State<AlphabetLinkScreen> {
  late final _bank = alphabetLinkBanks[widget.state.wordLanguage];
  late final _id = _boardId(widget.state.wordLanguage);
  late final _ladder = LevelLadder(
    gameId: _id,
    store: SharedLevelStore(widget.state),
    maxLevel: _bank!.length,
  );
  late final _resume = ResumeStore(widget.state, _id, 1);
  late final _personal = !GamePreset.isTransit && !GamePreset.isWarmup;
  DotsGame? _game;
  final _lastPaths = <String, List<Cell>>{};
  int _level = 1;
  int _count = 0;
  bool _playing = false;
  bool _busy = false;
  bool? _won;

  @override
  void initState() {
    super.initState();
    if (_bank != null) unawaited(_load());
  }

  Future<void> _load() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _playing = GamePreset.autostart || !_personal;
      _restore();
    });
  }

  void _restore() {
    _level = _ladder.level.clamp(1, _bank!.length);
    final level = _bank[_level - 1];
    final checkpoint = _personal ? _resume.peek() : null;
    final restored = DotsGame.fromCheckpoint(
      level,
      checkpoint,
      requireFullCoverage: false,
    );
    _game = restored ?? DotsGame(level, requireFullCoverage: false);
    _count = _game!.paths.length;
    _lastPaths
      ..clear()
      ..addAll(_game!.paths);
  }

  Future<void> _changed() async {
    final game = _game!;
    if (_busy || _won != null) return;
    // The view can report a cancelled or otherwise unchanged gesture.
    if (game.paths.length == _lastPaths.length &&
        game.paths.entries.every(
          (path) => listEquals(path.value, _lastPaths[path.key]),
        )) {
      return;
    }
    final joined = game.paths.length > _count;
    setState(() {
      _busy = true;
      _count = game.paths.length;
      _lastPaths
        ..clear()
        ..addAll(game.paths);
    });
    final feedback = GameCues(widget.state);
    try {
      if (game.isWon) {
        unawaited(feedback.win());
        final counted = await _ladder.win(stars: 3);
        if (_personal) await _resume.clear();
        if (mounted) setState(() => _won = counted);
      } else {
        if (joined) unawaited(feedback.hit());
        if (_personal) {
          if (game.paths.isEmpty) {
            await _resume.clear();
          } else {
            await _resume.save(game.checkpoint());
          }
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _next() {
    if (_level == _bank!.length) {
      GameShell.leaveFrom(context);
    } else {
      setState(() {
        _won = null;
        _restore();
      });
    }
  }

  void _lesson() {
    final level = _bank!.first;
    final shown = DotsGame(level, requireFullCoverage: false);
    final first = level.pairs.first;
    shown.drawPath(first.id, level.solution[first.id]!);
    NativeSpatialLesson([
      (
        explanation: L.f('alphabetLinkLessonConnect', {'letter': first.symbol}),
        field: (_, height) => DotsBoard(
          showLetterLabels: true,
          level: level,
          game: shown,
          fieldHeight: height,
        ),
      ),
      (
        explanation: L.t('alphabetLinkLessonSpare'),
        field: (_, height) {
          final finished = DotsGame(level, requireFullCoverage: false);
          for (final entry in level.solution.entries) {
            finished.drawPath(entry.key, entry.value);
          }
          return DotsBoard(
            showLetterLabels: true,
            level: level,
            game: finished,
            fieldHeight: height,
          );
        },
      ),
    ]).open(
      context,
      title: L.t('alphabetLinkTitle'),
      rule: L.t('alphabetLinkRules'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final game = _game;
    if (_bank == null) {
      return Scaffold(body: Center(child: Text(L.t('diogenLoadError'))));
    }
    if (game == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final level = game.level;
    final guest = LevelResult.authoredBoardWin(context, _ladder);
    return GameShell(
      title: L.t('alphabetLinkTitle'),
      onLesson: _lesson,
      allowPause: _playing,
      setupLadder: _playing ? null : _ladder,
      onSetupLevelChanged: _playing ? null : () => setState(_restore),
      startAction: _playing
          ? null
          : GameStartAction(onTap: () => setState(() => _playing = true)),
      hud: [
        HudItem(
          label: L.t('level'),
          value: '$_level',
          icon: Icons.flag_outlined,
        ),
        HudItem(
          label: L.t('alphabetLinkJoined'),
          value: '$_count/${level.pairs.length}',
          icon: Icons.link,
        ),
      ],
      field: (_, height) => _playing
          ? Center(
              child: IgnorePointer(
                ignoring: _busy || _won != null,
                child: DotsBoard(
                  showLetterLabels: true,
                  key: ValueKey(level.level),
                  level: level,
                  game: game,
                  fieldHeight: height,
                  onChanged: _changed,
                ),
              ),
            )
          : SetupScroll(
              height: height,
              shellOwnsStart: true,
              onStart: null,
              children: [
                GameSetupLead.ranked(
                  slug: _id,
                  icon: Icons.link,
                  preview: CompactGameExample(
                    child: DotsBoard(
                      showLetterLabels: true,
                      level: level,
                      game: DotsGame(level, requireFullCoverage: false),
                      fieldHeight: 136,
                    ),
                  ),
                  ladder: _ladder,
                  onPick: (next) => setState(() {
                    _ladder.selectForSetup(next);
                    _restore();
                  }),
                ),
                Text(L.t('alphabetLinkRules'), textAlign: TextAlign.center),
              ],
            ),
      toolbar: _won == null
          ? null
          : GamePreset.isTransit
          ? guest == null
                ? null
                : LevelResult.pendingBoard(authoredWin: guest)
          : LevelResult.rankedRound(
              layout: GameOutcomeLayout.inline,
              passed: true,
              countedWin: _won!,
              playedLevel: _level,
              ladder: _ladder,
              next: _next,
              nextLabel: _level == _bank.length ? L.t('done') : null,
            ),
    );
  }
}
