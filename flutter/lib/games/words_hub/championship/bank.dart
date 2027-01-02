import 'package:flutter/foundation.dart';

import '../../languages/json_asset.dart';
import 'bank_codec.dart';
import 'model.dart';

/// Language banks are real puzzle content, with the same ordered levels and
/// tile indices as the original authored boards. No language substitutes for
/// another: that would change both puzzles and saved drafts.
class ChampionshipWordBank {
  ChampionshipWordBank._(this._modes);

  final Map<WordChampionshipMode, List<ChampionshipBoard>> _modes;
  List<ChampionshipBoard> levels(WordChampionshipMode mode) => _modes[mode]!;

  static final _loaded = <String, ChampionshipWordBank>{};
  static final _loading = <String, Future<ChampionshipWordBank>>{};

  static Future<ChampionshipWordBank?> load(String language) {
    if (!WordChampionshipMode.supports(language)) return Future.value();
    if (_loaded[language] case final bank?) return SynchronousFuture(bank);
    return _loading.putIfAbsent(language, () async {
      try {
        return _loaded[language] = await _load(language);
      } finally {
        _loading.remove(language);
      }
    });
  }

  static Future<ChampionshipWordBank> _load(String language) async {
    final asset = await loadJsonAsset(
      'assets/championship_content/words-$language.json',
    );
    return ChampionshipWordBank._(
      decodeChampionshipWordBank(asset, language: language),
    );
  }
}
