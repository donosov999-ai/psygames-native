import 'package:flutter/material.dart';

import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import '../../../shell/lesson.dart';
import '../../../shell/lesson_player.dart';
import '../../../shell/level_ladder.dart';
import '../../../shell/setup_scroll.dart';
import '../../../shell/shared_level_store.dart';
import '../../../shell/shared_state.dart';
import '../../languages/lang_names.dart';
import '../../languages/lang_picker.dart';
import '../board.dart';
import 'model.dart';
import 'preview.dart';
import 'runtime.dart';

String anagramCourseTitle(AnagramCourseKind kind) => switch (kind) {
  AnagramCourseKind.native => L.t('anagramNativeCourse'),
  AnagramCourseKind.foreign => L.t('anagramForeignCourse'),
};

String anagramCourseDescription(AnagramCourseKind kind) => switch (kind) {
  AnagramCourseKind.native => L.t('anagramNativeCourseDesc'),
  AnagramCourseKind.foreign => L.t('anagramForeignCourseDesc'),
};

class AnagramCourseScreen extends StatefulWidget {
  const AnagramCourseScreen({
    super.key,
    required this.state,
    required this.kind,
  });

  final SharedState state;
  final AnagramCourseKind kind;

  @override
  State<AnagramCourseScreen> createState() => _AnagramCourseScreenState();
}

class _AnagramCourseScreenState extends State<AnagramCourseScreen> {
  static const _languages = [
    'ar',
    'de',
    'en',
    'es',
    'fr',
    'it',
    'ja',
    'ko',
    'pt',
    'ru',
  ];

  late String _base;
  late String _target;
  String _second = 'es';
  bool _bilingual = false;
  late LevelLadder _ladder;
  LangNames _names = LangNames.empty;
  bool _busy = false;
  bool _empty = false;
  bool _courseEnd = false;
  int _previewRevision = 0;

  @override
  void initState() {
    super.initState();
    _base = _languages.contains(widget.state.language)
        ? widget.state.language
        : 'en';
    _target = widget.kind == AnagramCourseKind.native
        ? _base
        : (_base == 'en' ? 'es' : 'en');
    _normalizeLanguages();
    _ladder = _newLadder();
    _load().then((_) {
      if (mounted) setState(() {});
    });
    LangNames.load().then((names) {
      if (mounted) setState(() => _names = names);
    });
  }

  /// Тройка языков курса обязана оставаться различной: у foreign target ≠ base,
  /// а second ≠ обоим, пока есть доступный язык. Уже валидный выбор не трогаем.
  void _normalizeLanguages() {
    if (widget.kind == AnagramCourseKind.native) {
      _target = _base;
      return;
    }
    if (_target == _base) {
      _target = _base == 'en' ? 'es' : 'en';
    }
    if (_second == _base || _second == _target) {
      final preferred = _target == 'es' ? 'de' : 'es';
      _second = preferred != _base && preferred != _target
          ? preferred
          : _languages.firstWhere(
              (language) => language != _base && language != _target,
            );
    }
  }

  AnagramCourseConfig get _config => AnagramCourseConfig(
    kind: widget.kind,
    baseLanguage: _base,
    targetLanguage: _target,
    secondLanguage: _bilingual ? _second : null,
  );

  LevelLadder _newLadder() => LevelLadder(
    gameId: _config.progressId,
    store: SharedLevelStore(widget.state),
  );

  Future<void> _load() => _ladder.load();

  Future<void> _changed(VoidCallback change) async {
    if (_busy) return;
    setState(() {
      change();
      _normalizeLanguages();
    });
    _empty = false;
    _courseEnd = false;
    _ladder = _newLadder();
    await _load();
    if (mounted) setState(() {});
  }

  Future<void> _skip() async {
    if (_busy || _ladder.isReplay) return;
    setState(() => _busy = true);
    try {
      final content = await AnagramCourseContent.load(_config);
      final level = _ladder.level;
      final current = await content.deal(level);
      if (current == null || !mounted) return;
      final replacement = await content.replacement(level, current);
      if (!mounted) return;
      if (replacement == null) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(L.t('pgStudyNoWordsFitThisRound'))),
        );
        return;
      }
      setState(() {
        _previewRevision++;
        _empty = false;
        _courseEnd = false;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openLesson() async {
    final config = _config;
    final content = await AnagramCourseContent.load(config);
    final deal = await content.deal(_ladder.level) ?? await content.deal(1);
    if (!mounted || deal == null) return;
    final target = deal.targets.first.toUpperCase();
    LessonUsed.mark();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => LessonPlayerScreen(
          title: anagramCourseTitle(widget.kind),
          steps: [
            LessonStep(
              text: anagramCourseDescription(widget.kind),
              payload: target,
            ),
            LessonStep(text: L.t('anagramClassicIntroDesc'), payload: target),
          ],
          board: (context, side, shown) => AnagramBoard(
            target: target,
            letters: target.characters.toList(),
            picked: const [],
            fieldHeight: side,
            hint: deal.translations[deal.targets.first],
            onPick: (_) {},
          ),
        ),
      ),
    );
  }

  Future<void> _start() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final config = _config..validate();
      final content = await AnagramCourseContent.load(config);
      final deal = await content.deal(_ladder.level);
      if (deal == null) {
        final courseEnd = await content.isTerminal(_ladder.level);
        if (!mounted) return;
        setState(() {
          _empty = true;
          _courseEnd = courseEnd;
        });
        return;
      }
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => anagramCourseGame(widget.state, config, deal, autoStart: true),
        ),
      );
      if (!mounted) return;
      await _load();
      if (mounted) setState(() {});
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GameShell(
      title: anagramCourseTitle(widget.kind),
      allowPause: false,
      onLesson: _openLesson,
      startAction: GameStartAction(
        onTap: _busy ? null : _start,
        announceRound: false,
      ),
      skipAction: _busy || _ladder.isReplay ? null : _skip,
      hud: [
        HudItem(
          label: L.t('level'),
          value: '${_ladder.level}',
          icon: Icons.flag_outlined,
        ),
      ],
      field: (context, height) => SetupScroll(
        height: height,
        onStart: null,
        shellOwnsStart: true,
        children: [
          GameSetupLead.ranked(
            slug: 'anagrams',
            icon: Icons.shuffle_rounded,
            preview: AnagramCoursePreview(
              key: ValueKey((_config.progressId, _ladder.level, _previewRevision)),
              config: _config,
              level: _ladder.level,
            ),
            previewHeight: AnagramCoursePreview.height,
            ladder: _ladder,
            onPick: (level) {
              if (!_busy) setState(() => _ladder.selectForSetup(level));
            },
          ),
          Text(
            anagramCourseDescription(widget.kind),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          if (widget.kind == AnagramCourseKind.foreign) ...[
            LangDropdown(
              key: const Key('anagram-course-base'),
              keyPrefix: 'anagram-course-base',
              langs: _languages,
              value: _base,
              label: _names.label,
              onChanged: (language) => _changed(() => _base = language),
            ),
            const SizedBox(height: 12),
          ],
          LangDropdown(
            key: const Key('anagram-course-target'),
            keyPrefix: 'anagram-course-target',
            langs: [
              for (final language in _languages)
                if (widget.kind == AnagramCourseKind.native ||
                    language != _base)
                  language,
            ],
            value: _target,
            label: _names.label,
            onChanged: (language) => _changed(() => _target = language),
          ),
          if (widget.kind == AnagramCourseKind.foreign) ...[
            SwitchListTile(
              key: const Key('anagram-course-bilingual'),
              title: Text(L.t('bilingualMode')),
              value: _bilingual,
              onChanged: (value) => _changed(() => _bilingual = value),
            ),
            if (_bilingual)
              LangDropdown(
                key: const Key('anagram-course-second'),
                keyPrefix: 'anagram-course-second',
                langs: [
                  for (final language in _languages)
                    if (language != _base && language != _target) language,
                ],
                value: _second,
                label: _names.label,
                onChanged: (language) => _changed(() => _second = language),
              ),
          ],
          if (_empty)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                L.t(_courseEnd ? 'anagramCourseEnd' : 'pgStudyNoWordsFitThisRound'),
                key: const Key('anagram-course-empty'),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}
