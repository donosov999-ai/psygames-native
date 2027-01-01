import '../shell/hub_family.dart';
import 'attention_trail/families.dart';
import 'chess_hub/families.dart';
import 'counting_hub/families.dart';
import 'search_hub/families.dart';
import 'sorting_hub/families.dart';
import 'span_hub/families.dart';
import 'spatial_hub/families.dart';
import 'sudoku/hub_families.dart';
import 'words_hub/families.dart';

/// Семьи раздела — одни и те же на его витрине и в настройках его тропы.
List<HubFamily> familiesOf(String? hubRoute) => switch (hubRoute) {
  '/games/spatial-hub' => spatialFamilies,
  '/games/sorting-hub' => sortingFamilies,
  '/games/words-hub' => wordsFamilies,
  '/games/search-hub' => searchFamilies,
  '/games/counting-hub' => countingFamilies,
  '/games/attention-conflict' => attentionFamilies,
  '/games/span' => spanFamilies,
  '/games/chess-hub' => chessFamilies,
  '/games/sudoku-hub' => [
    for (final MapEntry(:key, :value) in sudokuHubSections.entries)
      HubFamily(key, value),
  ],
  _ => const [],
};
