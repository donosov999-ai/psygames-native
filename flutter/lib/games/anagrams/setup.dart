import 'package:flutter/material.dart';

import '../../shell/hub_screen.dart' show HubCardTap;
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_state.dart';
import '../languages/lang_names.dart';
import 'mode_switch.dart';
import 'model.dart';
import 'options.dart';
import 'setup_preview.dart';
import 'word_lang.dart';

class AnagramSetup extends StatefulWidget {
  const AnagramSetup({
    super.key,
    required this.state,
    required this.mode,
    required this.level,
    required this.lang,
    required this.height,
    required this.ladder,
    required this.onLevel,
    required this.onLanguage,
    this.learning = false,
    this.packCount,
    this.ringCount,
    this.bilingual = false,
    this.secondLang = 'es',
    this.hintsOn = true,
    this.theme = 'all',
    this.onBilingual,
    this.onSecondLang,
    this.onHints,
    this.onTheme,
  });

  final SharedState state;
  final AnagramMode mode;
  final int level;
  final String lang;
  final double height;
  final LevelLadder ladder;
  final ValueChanged<int> onLevel;
  final ValueChanged<String> onLanguage;
  final bool learning;
  final int? packCount;
  final int? ringCount;
  final bool bilingual;
  final String secondLang;
  final bool hintsOn;
  final String theme;
  final ValueChanged<bool>? onBilingual;
  final ValueChanged<String>? onSecondLang;
  final ValueChanged<bool>? onHints;
  final ValueChanged<String>? onTheme;

  @override
  State<AnagramSetup> createState() => _AnagramSetupState();
}

class _AnagramSetupState extends State<AnagramSetup> {
  LangNames _names = LangNames.empty;

  @override
  void initState() {
    super.initState();
    LangNames.load().then((names) {
      if (mounted) setState(() => _names = names);
    });
  }

  String get _params {
    if (widget.learning) {
      return L.t('pgStudyTheRoundUsesWordsFrom');
    }
    final p = AnagramLevel.of(widget.level);
    final args = {'n': '${p.trials}', 'l': '${p.length}', 'w': '${p.wordSec}'};
    return switch (widget.mode) {
      AnagramMode.all => L.t('anagramAllWordsLvlParams'),
      AnagramMode.square => L.t('anagramSquareLvlParams'),
      AnagramMode.guess => L.t('anagramGuessHint'),
      AnagramMode.cross => L.f('anagramsLvlParamsFree', args),
      AnagramMode.classic =>
        p.wordSec > 0
            ? L.f('anagramsLvlParamsTimed', args)
            : L.f('anagramsLvlParamsFree', args),
    };
  }

  String get _pass => switch (widget.mode) {
    AnagramMode.all => L.t('anagramAllWordsPass'),
    AnagramMode.square => L.t('anagramSquarePass'),
    AnagramMode.guess => L.t('anagramGuessHint'),
    AnagramMode.cross || AnagramMode.classic => L.t('anagramsPass'),
  };

  String get _hint => switch (widget.mode) {
    AnagramMode.classic => L.t('anagramClassicHint'),
    AnagramMode.all => L.t('anagramAllWordsHint'),
    AnagramMode.cross => L.t('anagramCrosswordHint'),
    AnagramMode.square => L.t('anagramSquareHint'),
    AnagramMode.guess => L.t('anagramGuessHint'),
  };

  void _pickMode(AnagramMode mode) {
    if (mode == widget.mode) return;
    Navigator.of(context)
        .pop(HubCardTap(anagramModeRoute(mode), replace: true));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final count = widget.mode == AnagramMode.square
        ? widget.ringCount
        : widget.packCount;
    return SetupScroll(
      height: widget.height,
      onStart: null,
      shellOwnsStart: true,
      children: [
        GameSetupLead.ranked(
          slug: 'anagrams',
          icon: Icons.shuffle_rounded,
          preview: AnagramSetupExample(
            key: ValueKey((
              widget.state.activeProfile,
              widget.mode,
              widget.level,
              widget.lang,
              widget.bilingual,
              widget.secondLang,
              widget.theme,
            )),
            state: widget.state,
            mode: widget.mode,
            level: widget.level,
            lang: widget.lang,
            bilingual: widget.bilingual,
            secondLang: widget.secondLang,
            theme: widget.theme,
          ),
          previewHeight: AnagramSetupExample.height,
          ladder: widget.ladder,
          onPick: widget.onLevel,
        ),
        Text(
          L.t('anagramsDesc'),
          textAlign: TextAlign.center,
          style: text.titleMedium,
        ),
        const SizedBox(height: 16),
        Text('${L.t('level')} ${widget.level}', style: text.titleLarge),
        const SizedBox(height: 6),
        Text(_params, textAlign: TextAlign.center, style: text.bodyMedium),
        const SizedBox(height: 4),
        Text(_pass, textAlign: TextAlign.center, style: text.bodySmall),
        const SizedBox(height: 16),
        if (widget.mode == AnagramMode.classic) ...[
          SetupChoice<bool>(
            label: L.t('bilingualMode'),
            options: [
              (true, L.t('label_on'), 'anagram-bilingual-on'),
              (false, L.t('label_off'), 'anagram-bilingual-off'),
            ],
            value: widget.bilingual,
            onPick: widget.onBilingual ?? (_) {},
          ),
          const SizedBox(height: 6),
          Text(
            widget.learning && widget.bilingual
                ? L.t('pgStudyOneMeaningInYourReference')
                : _names.bilingualDesc(widget.lang, widget.secondLang),
            textAlign: TextAlign.center,
            style: text.bodySmall,
          ),
          if (widget.bilingual) ...[
            const SizedBox(height: 12),
            SetupChoice<String>(
              label: L.t('wordLangLabel'),
              options: [
                for (final lang in anagramLangsOf(widget.mode))
                  (lang, _names.label(lang), 'anagram-second-lang-$lang'),
              ],
              value: widget.secondLang,
              onPick: widget.onSecondLang ?? (_) {},
            ),
          ],
          const SizedBox(height: 16),
          SetupChoice<String>(
            label: L.t('themeLabel'),
            options: [
              for (final theme in anagramThemes)
                (theme, anagramThemeName(theme), 'anagram-theme-$theme'),
            ],
            value: widget.theme,
            onPick: widget.onTheme ?? (_) {},
          ),
          const SizedBox(height: 16),
          SetupChoice<bool>(
            label: L.t('btn_hint'),
            options: [
              (true, L.t('label_on'), 'anagram-hints-on'),
              (false, L.t('label_off'), 'anagram-hints-off'),
            ],
            value: widget.hintsOn,
            onPick: widget.onHints ?? (_) {},
          ),
          const SizedBox(height: 16),
        ],
        if (anagramModeSwitchShown) ...[
          SetupChoice<AnagramMode>(
            label: L.t('mode'),
            options: [
              for (final mode in anagramSwitchModes)
                (
                  mode,
                  anagramModeName(mode),
                  'anagram-setup-mode-${mode.name}',
                ),
            ],
            value: widget.mode,
            onPick: _pickMode,
          ),
          const SizedBox(height: 8),
        ],
        Text(_hint, textAlign: TextAlign.center, style: text.bodySmall),
        if (widget.mode != AnagramMode.classic && count != null) ...[
          const SizedBox(height: 6),
          Text(
            L.f('anagramSquareCount', {'n': '$count'}),
            textAlign: TextAlign.center,
            style: text.bodySmall,
          ),
        ],
        if (!anagramWordLangFromStep()) ...[
          const SizedBox(height: 16),
          SetupChoice<String>(
            label: L.t('wordLangLabel'),
            options: [
              for (final lang in anagramLangsOf(widget.mode))
                (lang, _names.label(lang), 'anagram-setup-lang-$lang'),
            ],
            value: widget.lang,
            onPick: widget.onLanguage,
          ),
        ],
      ],
    );
  }
}
