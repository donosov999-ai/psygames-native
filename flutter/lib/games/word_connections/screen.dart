import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../shell/app_haptics.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../spatial_hub/native_lesson.dart';
import '../word_puzzles/locale.dart';
import 'model.dart';

class WordConnectionsScreen extends StatefulWidget {
  const WordConnectionsScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<WordConnectionsScreen> createState() => _WordConnectionsState();
}

class _WordConnectionsState extends State<WordConnectionsScreen> {
  late final _language = wordPuzzleLocale(widget.state.uiLanguage);
  late final ladder = LevelLadder(
    gameId: wordPuzzleProgressId('word_connections', _language),
    store: SharedLevelStore(widget.state),
    maxLevel: puzzles.length,
  );
  final key = <int, String>{};
  bool ready = false;
  bool playing = false;
  bool saving = false;
  bool incorrect = false;
  bool? won;
  int level = 1;

  late List<WordConnectionsPuzzle> puzzles;
  bool loadFailed = false;
  WordConnectionsPuzzle get puzzle => puzzles[level - 1];
  String get draftKey =>
      'psygames_word_connections_draft_${widget.state.activeProfile}_${puzzle.id}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      puzzles = await loadWordConnections(_language);
      if (!mounted) return;
      await ladder.load();
    } catch (_) {
      if (mounted) setState(() => loadFailed = true);
      return;
    }
    if (!mounted) return;
    setState(() {
      playing = GamePreset.autostart;
      _restore();
      ready = true;
    });
  }

  void _restore() {
    level = ladder.level.clamp(1, puzzles.length);
    key
      ..clear()
      ..addAll(puzzle.clues);
    final raw = widget.state.get(draftKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final entries = jsonDecode(raw) as Map;
      for (final entry in entries.entries) {
        final index = int.tryParse('${entry.key}');
        final value = entry.value;
        if (index != null &&
            index > 0 &&
            index <= puzzle.symbols.length &&
            !puzzle.clues.containsKey(index) &&
            value is String &&
            puzzle.symbols.contains(value) &&
            !key.containsValue(value)) {
          key[index] = value;
        }
      }
    } on FormatException {
      key
        ..clear()
        ..addAll(puzzle.clues);
    } on TypeError {
      key
        ..clear()
        ..addAll(puzzle.clues);
    }
  }

  Future<void> _choose(int index, String? value) async {
    if (saving ||
        won != null ||
        value == null ||
        puzzle.clues.containsValue(value)) {
      return;
    }
    setState(() {
      incorrect = false;
      key.removeWhere((_, letter) => letter == value);
      key[index] = value;
    });
    unawaited(AppHaptics(widget.state).hit());
    await widget.state.set(
      draftKey,
      jsonEncode(key.map((i, c) => MapEntry('$i', c))),
    );
  }

  Future<void> _check() async {
    if (saving || won != null) return;
    if (!puzzle.accepts(key)) {
      unawaited(AppHaptics(widget.state).miss());
      setState(() => incorrect = true);
      return;
    }
    setState(() => saving = true);
    unawaited(AppHaptics(widget.state).win());
    try {
      final counted = await ladder.win(stars: 3);
      await widget.state.set(draftKey, '');
      if (mounted) setState(() => won = counted);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  void _next() {
    if (level == puzzles.length) {
      GameShell.leaveFrom(context);
      return;
    }
    setState(() {
      won = null;
      incorrect = false;
      _restore();
    });
  }

  void _lesson() {
    // An independent example; opening the lesson cannot fill a saved key.
    final sample = puzzles.first;
    final pair = sample.roots.first;
    final plural = sample.plural(pair);
    final ending = sample.code(plural).last;
    final endingSymbol = sample.symbols[ending - 1];
    SpatialLessonFrame step(String explanation, {required bool apply}) => (
      explanation: explanation,
      field: (context, side) {
        final colors = Theme.of(context).colorScheme;
        return Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$pair → $plural',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                for (final root in sample.roots.take(apply ? 2 : 1))
                  Wrap(
                    spacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(sample.code(root).join(' ')),
                      const Text('→'),
                      for (final digit in sample.code(sample.plural(root)))
                        Chip(
                          backgroundColor: digit == ending
                              ? colors.primaryContainer
                              : colors.surfaceContainerHighest,
                          label: Text(
                            digit == ending && apply
                                ? '$digit · $endingSymbol'
                                : '$digit',
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
    NativeSpatialLesson([
      step(
        L.f('teachWordConnectionsEnding', {'word': pair, 'plural': plural}),
        apply: false,
      ),
      step(
        L.f('teachWordConnectionsSharedKey', {
          'digit': '$ending',
          'letter': sample.suffix,
        }),
        apply: true,
      ),
    ]).open(
      context,
      title: L.t('wordConnectionsTitle'),
      rule: L.t('wordConnectionsRules'),
    );
  }

  Widget _codedPair(BuildContext context, String root) {
    final colors = Theme.of(context).colorScheme;
    final codeDirection = _language == 'ar'
        ? TextDirection.rtl
        : TextDirection.ltr;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 8),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Directionality(
        textDirection: codeDirection,
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 5,
          children: [
            Text(
              puzzle.code(root).join(' '),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Icon(Icons.arrow_forward, size: 16, color: colors.primary),
            Text(
              puzzle.code(puzzle.plural(root)).join(' '),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!ready) {
      return Scaffold(
        body: Center(
          child: loadFailed
              ? Text(L.t('diogenLoadError'))
              : const CircularProgressIndicator(),
        ),
      );
    }
    final options = [...puzzle.symbols]..sort();
    return GameShell(
      title: L.t('wordConnectionsTitle'),
      onLesson: _lesson,
      allowPause: playing,
      startAction: playing
          ? null
          : GameStartAction(onTap: () => setState(() => playing = true)),
      hud: [
        HudItem(
          label: L.t('level'),
          value: '$level',
          icon: Icons.flag_outlined,
        ),
      ],
      field: (_, _) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(L.t('wordConnectionsRules'), textAlign: TextAlign.center),
              if (playing) ...[
                const SizedBox(height: 12),
                Text((puzzle.roots.toList()..sort()).join('  ·  ')),
                const SizedBox(height: 12),
                for (final root in puzzle.roots.reversed)
                  _codedPair(context, root),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  children: [
                    for (var i = 1; i <= options.length; i++)
                      DropdownButton<String>(
                        key: ValueKey('connections-code-$i'),
                        itemHeight: 52,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        borderRadius: BorderRadius.circular(10),
                        hint: Text('$i · ?'),
                        value: key[i],
                        items: [
                          for (final option in options.where(
                            (c) =>
                                puzzle.clues[i] == c ||
                                !puzzle.clues.containsValue(c),
                          ))
                            DropdownMenuItem(
                              value: option,
                              child: Text('$i · $option'),
                            ),
                        ],
                        onChanged:
                            saving || won != null || puzzle.clues.containsKey(i)
                            ? null
                            : (value) => _choose(i, value),
                      ),
                  ],
                ),
                if (incorrect)
                  Text(
                    L.t('wordConnectionsRetry'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
      toolbar: won != null
          ? LevelResult.rankedRound(
              layout: GameOutcomeLayout.inline,
              passed: true,
              countedWin: won!,
              playedLevel: level,
              ladder: ladder,
              next: _next,
              nextLabel: level == puzzles.length ? L.t('done') : null,
            )
          : playing
          ? Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton(
                key: const Key('connections-check'),
                onPressed: !saving && key.length == options.length
                    ? _check
                    : null,
                child: Text(L.t('check')),
              ),
            )
          : null,
    );
  }
}
