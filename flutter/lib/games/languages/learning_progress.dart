import 'package:flutter/material.dart';

import '../vocab_srs/model.dart' show savedCustomWords;
import 'lang_names.dart';
import 'lang_picker.dart';
import 'learning_profile.dart';
import 'learning_setup.dart';

enum _Section {
  learning,
  recalled,
  due;

  String get title => switch (this) {
    learning => learningText('Знакомлюсь', 'Learning'),
    recalled => learningText('Уверенно вспоминаю', 'Remembered'),
    due => learningText('Пора повторить', 'Due for review'),
  };

  IconData get icon => switch (this) {
    learning => Icons.auto_stories_outlined,
    recalled => Icons.check_circle_outline,
    due => Icons.schedule,
  };

  static _Section forWord(WordLearning word, int now) {
    if (word.dueAt > 0 && word.dueAt <= now) return due;
    if (word.mastered &&
        (word.firstShownAt == null || word.recallDays.length >= 2)) {
      return recalled;
    }
    return learning;
  }
}

typedef _ProgressWord = ({String id, String term, String translation});

class LearningProgressScreen extends StatefulWidget {
  const LearningProgressScreen({
    super.key,
    required this.store,
    required this.languages,
    required this.names,
    required this.vocabulary,
  });

  final LearningStore store;
  final List<String> languages;
  final LangNames names;
  final List<Map<String, String>> vocabulary;

  @override
  State<LearningProgressScreen> createState() => _LearningProgressScreenState();
}

class _LearningProgressScreenState extends State<LearningProgressScreen> {
  late String _language = _initialLanguage();
  _Section? _selected;
  late final _catalog = {
    for (final row in widget.vocabulary) ?vocabularyId(row): row,
  };

  String _initialLanguage() {
    for (final lang in widget.languages) {
      if (widget.store.read(lang).words.isNotEmpty) return lang;
    }
    for (final lang in widget.languages) {
      if (widget.store.read(lang).startGroup != null) return lang;
    }
    final anchor = learningAnchor(widget.store.state);
    return widget.languages.firstWhere(
      (lang) => lang != anchor,
      orElse: () => widget.languages.first,
    );
  }

  Map<String, _ProgressWord> _words(LanguageLearning profile) {
    final preferred = learningAnchor(widget.store.state);
    final anchor = _language != preferred
        ? preferred
        : (_language == 'en' ? 'ru' : 'en');
    final result = <String, _ProgressWord>{};
    for (final id in profile.words.keys) {
      if (_catalog[id] case final row?) {
        if (row[_language] case final term?) {
          result[id] = (id: id, term: term, translation: row[anchor] ?? '');
        }
      }
    }
    for (final base in widget.languages) {
      if (base == _language) continue;
      final deck = widget.store.readDeck(base, _language);
      for (final custom in savedCustomWords(deck)) {
        final id = studyCardId(base, custom.id);
        if (!profile.words.containsKey(id)) continue;
        result[id] = (id: id, term: custom.target, translation: custom.base);
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.store.read(_language);
    final now = widget.store.now();
    final vocabulary = _words(profile);
    final groups = {
      for (final section in _Section.values) section: <_ProgressWord>[],
    };
    for (final entry in vocabulary.entries) {
      final section = _Section.forWord(
        profile.words[entry.key]!,
        now.millisecondsSinceEpoch,
      );
      groups[section]!.add(entry.value);
    }
    groups[_Section.due]!.sort(
      (a, b) =>
          profile.words[a.id]!.dueAt.compareTo(profile.words[b.id]!.dueAt),
    );
    final band = learningBandStatus(widget.store, _language, profile);
    final week = profile.pilotSummary(now);
    final today = profile.introducedToday(now);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(learningText('Мой словарь', 'My vocabulary'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: CustomScrollView(
              key: ValueKey('learning-progress-$_language'),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LangDropdown(
                          key: const Key('progress-study-language'),
                          keyPrefix: 'progress-study-language',
                          langs: widget.languages,
                          value: _language,
                          label: widget.names.name,
                          onChanged: (language) => setState(() {
                            _language = language;
                            _selected = null;
                          }),
                        ),
                        const SizedBox(height: 16),
                        if (band != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              band,
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                        Text(
                          learningText(
                            'Новых сегодня: $today/$dailyWordLimit',
                            'New today: $today/$dailyWordLimit',
                          ),
                        ),
                        if (week.tested > 0)
                          Text(
                            learningText(
                              'Через неделю и позже вспомнили ${week.recalled} из ${week.tested} проверенных слов.',
                              'After at least a week, you recalled ${week.recalled} of ${week.tested} tested words.',
                            ),
                          ),
                        const SizedBox(height: 16),
                        for (final section in _Section.values)
                          ListTile(
                            key: ValueKey('$_language-${section.name}'),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                            ),
                            leading: Icon(section.icon),
                            title: Text(section.title),
                            trailing: Text('${groups[section]!.length}'),
                            selected: _selected == section,
                            selectedTileColor:
                                theme.colorScheme.secondaryContainer,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            onTap: groups[section]!.isEmpty
                                ? null
                                : () => setState(() {
                                    _selected = _selected == section
                                        ? null
                                        : section;
                                  }),
                          ),
                      ],
                    ),
                  ),
                ),
                if (_selected case final section?)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    sliver: SliverList.builder(
                      itemCount: groups[section]!.length,
                      itemBuilder: (context, index) {
                        final word = groups[section]![index];
                        return ListTile(
                          key: ValueKey('progress-word-${word.id}'),
                          dense: true,
                          title: Text(word.term),
                          subtitle: word.translation.isEmpty
                              ? null
                              : Text(word.translation),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
