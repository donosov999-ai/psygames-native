import 'package:flutter/material.dart';

import '../../shell/game_rules.dart';
import '../../shell/l10n.dart';
import '../languages/json_asset.dart';
import '../memory_palace/model.dart';
import '../word_pairs/model.dart';

/// Authored practice material is stored separately from the ranked banks.
class MnemonicsPracticeContent {
  MnemonicsPracticeContent.fromJson(Map<String, dynamic> json)
    : _strings = json['strings'] as Map<String, dynamic>,
      _events = (json['events'] as List).cast<List>(),
      householdRoute = (json['householdRoute'] as List)
          .cast<Map<String, dynamic>>()
          .map(PalaceLocus.fromJson)
          .toList(),
      householdRounds = (json['householdRounds'] as List)
          .cast<List>()
          .map((round) => round.cast<String>())
          .toList();

  final Map<String, dynamic> _strings;
  final List<List> _events;
  final List<PalaceLocus> householdRoute;
  final List<List<String>> householdRounds;

  static Future<MnemonicsPracticeContent> load() async =>
      MnemonicsPracticeContent.fromJson(
        await loadJsonAsset('assets/mnemonics-practice.json')
            as Map<String, dynamic>,
      );

  String text(String key) =>
      (_strings[L.locale]?[key] ?? _strings['en'][key]) as String;

  VoidCallback showRules(
    BuildContext context, {
    required String titleKey,
    required String ruleKey,
  }) =>
      () => showGameRules(
        context,
        title: text(titleKey),
        ruleText: text(ruleKey),
      );

  int get eventRoundCount => _events.length;

  List<WordPair> eventPairs(int round) => [
    for (final (index, row)
        in _events[round].cast<Map<String, dynamic>>().indexed)
      WordPair(
        id: index,
        left: (row[L.locale] ?? row['en']) as String,
        right: (row['year'] as int).toString(),
      ),
  ];
}

/// Normal games can boot without waiting for the optional practice bank.
class MnemonicsPracticeEntry extends StatelessWidget {
  const MnemonicsPracticeEntry({
    super.key,
    required this.content,
    required this.titleKey,
    required this.hintKey,
    required this.art,
    required this.onStart,
  });

  final Future<MnemonicsPracticeContent> content;
  final String titleKey;
  final String hintKey;
  final String art;
  final ValueChanged<MnemonicsPracticeContent> onStart;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: content,
    builder: (context, snapshot) {
      final data = snapshot.data;
      if (data == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            OutlinedButton.icon(
              onPressed: () => onStart(data),
              icon: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset(art, width: 36, height: 36),
              ),
              label: Text(data.text(titleKey)),
            ),
            Text(data.text(hintKey), textAlign: TextAlign.center),
          ],
        ),
      );
    },
  );
}
