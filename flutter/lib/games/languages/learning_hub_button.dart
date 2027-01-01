import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/l10n.dart';
import '../../shell/shared_state.dart';
import 'lang_names.dart';
import 'lang_picker.dart';
import 'learning_course.dart';
import 'learning_profile.dart';
import 'learning_progress.dart';
import 'learning_setup.dart';

class LearningHubButton extends StatefulWidget {
  const LearningHubButton({
    super.key,
    required this.state,
    this.compact = false,
  });
  final SharedState state;
  final bool compact;

  @override
  State<LearningHubButton> createState() => _LearningHubButtonState();
}

class _LearningHubButtonState extends State<LearningHubButton> {
  static const _progressChoice = '@vocabulary';
  bool _open = false;

  Future<void> _choose({bool progress = false}) async {
    if (_open) return;
    setState(() => _open = true);
    final state = widget.state;
    final store = LearningStore(state, now: DateTime.now);
    var anchor = learningAnchor(state);
    try {
      final vocabulary = await loadLearningVocabulary();
      final names = await LangNames.load();
      await store.loadCourse();
      if (!mounted || state.activeProfile != store.profile) return;
      final languages = names.languages.keys
          .where(store.course.bands.containsKey)
          .toList();
      Future<void> openProgress() async {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => LearningProgressScreen(
              store: store,
              languages: languages,
              names: names,
              vocabulary: vocabulary,
            ),
          ),
        );
      }

      if (progress) {
        await openProgress();
        return;
      }
      final target = await showDialog<String>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, refresh) => SimpleDialog(
            title: Text(L.t('langToTrain')),
            children: [
              if (widget.compact)
                SimpleDialogOption(
                  key: const Key('hub-study-open-vocabulary'),
                  onPressed: () => Navigator.pop(context, _progressChoice),
                  child: Text(L.t('pgStudyMyVocabulary')),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(L.t('pgStudyTranslationLanguage')),
                    const SizedBox(height: 6),
                    LangDropdown(
                      key: const Key('hub-translation-language'),
                      keyPrefix: 'hub-translation-language',
                      langs: languages,
                      value: anchor,
                      label: names.name,
                      onChanged: (lang) => refresh(() => anchor = lang),
                    ),
                  ],
                ),
              ),
              for (final lang in languages)
                if (lang != anchor)
                  _languageOption(context, lang, names, store),
            ],
          ),
        ),
      );
      if (target == null || !mounted || state.activeProfile != store.profile) {
        return;
      }
      if (target == _progressChoice) {
        await openProgress();
        return;
      }
      final group = await chooseLearningStart(
        context: context,
        vocabulary: vocabulary,
        lang: target,
        anchor: anchor,
        names: names,
        course: store.course,
      );
      if (group == null || !mounted || state.activeProfile != store.profile) {
        return;
      }
      if (anchor != learningAnchor(state)) {
        await state.set(learningAnchorKey(state), anchor);
        if (!mounted || state.activeProfile != store.profile) return;
      }
      await store.setStart(target, group);
      if (!mounted || state.activeProfile != store.profile) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${names.name(target)} · ${learningBandName(group)}'),
        ),
      );
    } on Exception {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L.t('pgStudyCouldNotOpenTheVocabulary'))),
      );
    } finally {
      if (mounted) setState(() => _open = false);
    }
  }

  Widget _languageOption(
    BuildContext context,
    String lang,
    LangNames names,
    LearningStore store,
  ) {
    final status = learningBandStatus(store, lang, store.read(lang));
    return SimpleDialogOption(
      key: Key('hub-study-language-$lang'),
      onPressed: () => Navigator.pop(context, lang),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(names.name(lang)),
          if (status != null)
            Text(status, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (widget.compact) {
      return FilledButton.icon(
        key: const Key('hub-language-settings'),
        onPressed: _open ? null : _choose,
        style: FilledButton.styleFrom(
          backgroundColor: colors.surface,
          foregroundColor: colors.onSurface,
          minimumSize: const Size(0, 48),
        ),
        icon: const Icon(Icons.settings_outlined),
        label: Text(L.t('pgStudyChooseALanguage')),
      );
    }
    // «Языки»: рядом с тропой, в той же шапке, что у остальных разделов.
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton(
          key: const Key('languages-choose-start'),
          onPressed: _open ? null : _choose,
          style: FilledButton.styleFrom(
            backgroundColor: colors.surface,
            foregroundColor: colors.onSurface,
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 10),
          ),
          child: Text(
            L.t('pgStudyChooseALanguage'),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          key: const Key('languages-progress'),
          onPressed: _open ? null : () => _choose(progress: true),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: ChromePilot.hubOutline),
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 10),
          ),
          child: Text(
            L.t('pgStudyMyVocabulary'),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}
