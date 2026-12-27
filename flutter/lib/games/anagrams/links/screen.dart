import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../shell/app_haptics.dart';
import '../../../shell/game_shell.dart';
import '../../../shell/game_preset.dart';
import '../../../shell/l10n.dart';
import '../../../shell/level_ladder.dart';
import '../../../shell/level_result.dart';
import '../../../shell/shared_level_store.dart';
import '../../../shell/shared_state.dart';
import '../../word_puzzles/locale.dart';
import 'model.dart';

class WordLinksScreen extends StatefulWidget {
  const WordLinksScreen({super.key, required this.state});
  final SharedState state;
  @override
  State<WordLinksScreen> createState() => _WordLinksScreenState();
}

class _WordLinksScreenState extends State<WordLinksScreen> {
  late final _haptics = AppHaptics(widget.state);
  late final bool _personal;
  late final _language = wordPuzzleLocale(widget.state.language);
  late final LevelLadder ladder = LevelLadder(
    gameId: wordPuzzleProgressId('anagrams_links', _language),
    store: SharedLevelStore(widget.state),
    maxLevel: puzzles.length,
  );
  bool ready = false, started = false, busy = false, counted = false;
  int? completed;
  int currentLevel = 1;
  late List<String?> placed;
  List<WordLinkPuzzle> get puzzles =>
      _language == 'ru' ? russianWordLinkPuzzles : wordLinkPuzzles;
  WordLinkPuzzle get puzzle =>
      puzzles[(currentLevel - 1).clamp(0, puzzles.length - 1)];
  String get draftKey =>
      'psygames_anagrams_links_draft_${widget.state.activeProfile}_${puzzle.id}';

  @override
  void initState() {
    super.initState();
    _personal = !GamePreset.isTransit && !GamePreset.isWarmup;
    _load();
  }

  Future<void> _load() async {
    await ladder.load();
    currentLevel = ladder.level;
    started = GamePreset.autostart || GamePreset.isTransit;
    _restore();
    if (mounted) setState(() => ready = true);
  }

  void _restore() {
    placed = [
      for (var i = 0; i < puzzle.words.length; i++)
        i < puzzle.clueCount ? puzzle.words[i] : null,
    ];
    try {
      final raw = _personal ? widget.state.get(draftKey) : null;
      if (raw == null) return;
      final data = (jsonDecode(raw) as List).cast<String?>();
      final nonempty = data.whereType<String>().toList();
      if (data.length == puzzle.words.length &&
          Iterable<int>.generate(puzzle.clueCount)
              .every((i) => data[i] == puzzle.words[i]) &&
          nonempty.toSet().length == nonempty.length &&
          nonempty.every(puzzle.words.contains)) {
        placed = data;
      }
    } catch (_) {
      /* Invalid old draft: start with the fixed clue. */
    }
  }

  Future<void> _choose(String word) async {
    if (busy || completed != null) return;
    final at = placed.indexOf(word);
    final empty = placed.indexOf(null);
    if (at >= 0 ? at < puzzle.clueCount : empty < 0) return;
    setState(() {
      if (at >= puzzle.clueCount) {
        placed[at] = null;
      } else {
        placed[empty] = word;
      }
    });
    unawaited(_haptics.hit());
    if (!_personal) return;
    await widget.state.set(draftKey, jsonEncode(placed));
  }

  Future<void> _submit() async {
    if (busy || !puzzle.accepts(placed)) return;
    setState(() => busy = true);
    final played = currentLevel;
    final savedDraftKey = draftKey;
    final won = await ladder.win(stars: 3, mode: 'links');
    unawaited(_haptics.win());
    if (_personal) await widget.state.set(savedDraftKey, '');
    if (mounted) {
      setState(() {
        counted = won;
        completed = played;
        busy = false;
      });
    }
  }

  void _next() {
    if (GamePreset.isTransit || GamePreset.isWarmup) return;
    if (completed == puzzles.length) {
      GameShell.leaveFrom(context);
      return;
    }
    setState(() {
      completed = null;
      currentLevel = ladder.level;
      _restore();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final guestWin = LevelResult.authoredBoardWin(context, ladder);
    return GameShell(
      title: L.t('anagramLinksTitle'),
      allowPause: started,
      startAction: started
          ? null
          : GameStartAction(onTap: () => setState(() => started = true)),
      hud: [
        HudItem(
          label: L.t('level'),
          value: '$currentLevel',
          icon: Icons.flag_outlined,
        ),
      ],
      field: (context, height) => Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(L.t('anagramLinksRules'), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              for (var i = 0; i < puzzle.words.length; i++) ...[
                if (i > 0)
                  Text(
                    i.isEven
                        ? L.t('anagramLinksReplace')
                        : L.t('anagramLinksSame'),
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                OutlinedButton(
                  key: ValueKey('links-slot-$i'),
                  onPressed:
                      started && i >= puzzle.clueCount && placed[i] != null
                      ? () => _choose(placed[i]!)
                      : null,
                  child: Text(placed[i] ?? '────'),
                ),
              ],
              if (started)
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    for (final word
                        in puzzle.words
                            .skip(puzzle.clueCount)
                            .toList()
                            .reversed)
                      ActionChip(
                        key: ValueKey('links-word-$word'),
                        label: Text(word),
                        onPressed: placed.contains(word)
                            ? null
                            : () => _choose(word),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
      toolbar: completed != null
          ? GamePreset.isTransit
                ? guestWin == null
                      ? null
                      : LevelResult.pendingBoard(authoredWin: guestWin)
                : LevelResult.rankedRound(
                    layout: GameOutcomeLayout.inline,
                    passed: true,
                    countedWin: counted,
                    playedLevel: completed!,
                    ladder: ladder,
                    score: '',
                    nextLabel: completed == puzzles.length ? L.t('done') : null,
                    next: _next,
                  )
          : started
          ? Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton(
                key: const Key('links-check'),
                onPressed: !busy && puzzle.accepts(placed) ? _submit : null,
                child: Text(L.t('check')),
              ),
            )
          : null,
    );
  }
}
