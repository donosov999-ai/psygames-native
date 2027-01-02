import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../shell/game_sound_family.dart';
import '../../../shell/game_play_surface.dart';
import '../../../shell/game_shell.dart';
import '../../../shell/game_preset.dart';
import '../../../shell/l10n.dart';
import '../../../shell/lesson.dart';
import '../../../shell/lesson_player.dart';
import '../../../shell/level_ladder.dart';
import '../../../shell/level_result.dart';
import '../../../shell/puzzle_cover_art.dart';
import '../../../shell/setup_scroll.dart';
import '../../../shell/shared_level_store.dart';
import '../../../shell/shared_state.dart';
import '../../word_puzzles/locale.dart';
import '../authored_bank.dart';
import 'model.dart';

class WordLinksScreen extends StatefulWidget {
  const WordLinksScreen({super.key, required this.state});
  final SharedState state;
  @override
  State<WordLinksScreen> createState() => _WordLinksScreenState();
}

class _WordLinksScreenState extends State<WordLinksScreen> {
  late final _haptics = GameCues(widget.state);
  late final bool _personal;
  late final _language = wordPuzzleLocale(widget.state.wordLanguage);
  late final AuthoredAnagramBank _bank;
  late final LevelLadder ladder = LevelLadder(
    gameId: wordPuzzleProgressId('anagrams_links', _language),
    store: SharedLevelStore(widget.state),
    maxLevel: puzzles.length,
  );
  bool ready = false, started = false, busy = false, counted = false;
  bool _loadFailed = false;
  int? completed;
  int currentLevel = 1;
  late List<String?> placed;
  List<WordLinkPuzzle> get puzzles => _bank.links;
  WordLinkPuzzle get puzzle =>
      puzzles[(currentLevel - 1).clamp(0, puzzles.length - 1)];
  String get draftKey =>
      'psygames_anagrams_links_draft_${widget.state.activeProfile}_${puzzle.id}';

  @override
  void initState() {
    super.initState();
    _personal = !GamePreset.isTransit && !GamePreset.isWarmup;
    unawaited(_load());
  }

  Future<void> _load() async {
    final auto = GamePreset.autostart || GamePreset.isTransit;
    try {
      final bank = await AuthoredAnagramBank.load(_language);
      if (!mounted) return;
      _bank = bank;
      await ladder.load();
      if (!mounted) return;
      setState(() {
        currentLevel = GamePreset.isPreset
            ? GamePreset.num('lvl', ladder.level).clamp(1, puzzles.length)
            : ladder.level;
        started = auto;
        _restore();
        ready = true;
      });
      if (started && _personal) _finishRestoredDraft();
    } on Exception {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  void _readSetupLevel() {
    currentLevel = ladder.level;
    _restore();
  }

  void _lesson() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => LessonPlayerScreen(
          title: L.t('anagramLinksTitle'),
          rule: L.t('anagramLinksRules'),
          steps: [
            LessonStep(
              text: L.f('anagramLinksLessonSame', {
                'from': _bank.linksExample[0],
                'to': _bank.linksExample[1],
              }),
            ),
            LessonStep(
              text: L.f('anagramLinksLessonChange', {
                'from': _bank.linksExample[1],
                'to': _bank.linksExample[2],
              }),
            ),
          ],
          board: (context, _, shown) {
            final words = _bank.linksExample;
            final style = Theme.of(context).textTheme.titleLarge;
            return FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(words[0], style: style),
                  Text('↓ ${L.t('anagramLinksSame')}'),
                  Text(words[1], style: style),
                  if (shown > 0) ...[
                    Text('↓ ${L.t('anagramLinksReplace')}'),
                    Text(words[2], style: style),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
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
    if (puzzle.accepts(placed)) {
      await _win();
      return;
    }
    unawaited(placed.contains(null) ? _haptics.hit() : _haptics.miss());
    if (!_personal) return;
    await widget.state.set(draftKey, jsonEncode(placed));
  }

  Future<void> _win() async {
    setState(() => busy = true);
    try {
      final played = currentLevel;
      final savedDraftKey = draftKey;
      final won = await ladder.win(stars: 3, mode: 'links');
      unawaited(_haptics.win());
      if (_personal) await widget.state.set(savedDraftKey, '');
      if (mounted) {
        setState(() {
          counted = won;
          completed = played;
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _finishRestoredDraft() {
    if (!busy &&
        completed == null &&
        puzzle.words.length > puzzle.clueCount &&
        puzzle.accepts(placed)) {
      unawaited(_win());
    }
  }

  void _start() {
    setState(() => started = true);
    _finishRestoredDraft();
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
    if (_loadFailed) {
      return GameShell(
        title: L.t('anagramLinksTitle'),
        allowPause: false,
        field: (_, _) => Center(child: Text(L.t('diogenLoadError'))),
      );
    }
    if (!ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final guestWin = LevelResult.authoredBoardWin(context, ladder);
    final colors = GamePlaySurface.boardOf(context);
    final wrongInk = colors.wrongInk;
    final full = !placed.contains(null);
    bool brokenLink(int i) =>
        full &&
        !wordLinkMatches(
          placed[i - 1]!,
          placed[i]!,
          i.isOdd ? WordLink.anagram : WordLink.substitution,
        );
    return GameShell(
      title: L.t('anagramLinksTitle'),
      allowPause: started,
      onLesson: _lesson,
      setupLadder: started ? null : ladder,
      onSetupLevelChanged: started ? null : () => setState(_readSetupLevel),
      startAction: started ? null : GameStartAction(onTap: _start),
      hud: [
        HudItem(
          label: L.t('level'),
          value: '$currentLevel',
          icon: Icons.flag_outlined,
        ),
      ],
      field: (context, height) => !started
          ? SetupScroll(
              height: height,
              shellOwnsStart: true,
              onStart: null,
              children: [
                GameSetupLead.ranked(
                  slug: ladder.gameId,
                  icon: Icons.shuffle,
                  art: PuzzleCoverArt.path('052'),
                  ladder: ladder,
                  onPick: (level) => setState(() {
                    ladder.selectForSetup(level);
                    _readSetupLevel();
                  }),
                ),
                Text(L.t('anagramLinksRules'), textAlign: TextAlign.center),
              ],
            )
          : CenteredGameField(
              padding: const EdgeInsets.all(12),
              child: Center(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 400),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: colors.cellAlt,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: colors.boardLine),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < puzzle.words.length; i++) ...[
                        if (i > 0)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  brokenLink(i)
                                      ? Icons.error_outline
                                      : i.isEven
                                      ? Icons.edit_outlined
                                      : Icons.shuffle,
                                  size: 16,
                                  color: brokenLink(i)
                                      ? wrongInk
                                      : i.isEven
                                      ? colors.highlight
                                      : colors.inkPlaced,
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  L.t(
                                    i.isEven
                                        ? 'anagramLinksReplace'
                                        : 'anagramLinksSame',
                                  ),
                                  style: Theme.of(context).textTheme.labelMedium
                                      ?.copyWith(
                                        color: brokenLink(i)
                                            ? wrongInk
                                            : colors.notesInk,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        OutlinedButton(
                          key: ValueKey('links-slot-$i'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(200, 48),
                            disabledForegroundColor: colors.onCell,
                            disabledBackgroundColor: i < puzzle.clueCount
                                ? Color.lerp(colors.cell, colors.link, .15)
                                : colors.cell,
                            backgroundColor: colors.cell,
                            foregroundColor: colors.inkPlaced,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            side: BorderSide(
                              color: i == placed.indexOf(null)
                                  ? colors.inkPlaced
                                  : colors.boardLine,
                              width: i == placed.indexOf(null) ? 2 : 1,
                            ),
                          ),
                          onPressed:
                              started &&
                                  i >= puzzle.clueCount &&
                                  placed[i] != null
                              ? () => _choose(placed[i]!)
                              : null,
                          child: Text(
                            placed[i] ?? '────',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: i < puzzle.clueCount
                                      ? colors.onCell
                                      : colors.inkPlaced,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                      ],
                      if (started) ...[
                        const SizedBox(height: 10),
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
                                backgroundColor: colors.cell,
                                labelStyle: TextStyle(
                                  color: colors.inkPlaced,
                                  fontWeight: FontWeight.w700,
                                ),
                                side: BorderSide(color: colors.boardLineStrong),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                onPressed: placed.contains(word)
                                    ? null
                                    : () => _choose(word),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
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
          : null,
    );
  }
}
