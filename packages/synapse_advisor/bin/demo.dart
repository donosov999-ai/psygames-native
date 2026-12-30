// Prints what the pet would say over one day of Schulte tables — RU and EN.
import 'package:synapse_advisor/synapse_advisor.dart';

void main() {
  for (final loc in ['ru', 'en']) {
    final schulte = GameInfo(id: 'schulte_table', name: loc == 'ru' ? 'Таблицы Шульте' : 'Schulte Tables', category: 'attention');
    final proof = GameInfo(id: 'proofreading', name: loc == 'ru' ? 'Корректура' : 'Proofreading', category: 'attention');
    final adv = Advisor(locale: loc);
    final mem = AdvisorMemory();
    final hist = <SessionFact>[];
    final day = [
      (42, 2, 1, 1), (40, 1, 1, 1), (38, 3, 1, 1), (35, 0, 2, 1), (37, 6, 2, 2), (33, 1, 2, 2),
    ]; // seconds (lower is better), errors, level, levelBefore
    print('=== $loc ===');
    for (var i = 0; i < day.length; i++) {
      final (secs, err, lvl, before) = day[i];
      final f = SessionFact(gameId: 'schulte_table', outcome: Outcome.won, at: DateTime(2026, 10, 7, 10, i * 4),
          score: secs, higherIsBetter: false, unit: loc == 'ru' ? 'с' : 's', errors: err, level: lvl, levelBefore: before);
      final lines = adv.react(f, hist, game: schulte, catalog: [schulte, proof], memory: mem);
      print('партия ${i + 1}: $secs с, ошибок $err${lvl > before ? ", уровень $before→$lvl" : ""}');
      for (final l in lines) print('   • ${l.text}');
      if (lines.isEmpty) print('   • (молчит)');
      hist.add(f);
    }
  }
}
