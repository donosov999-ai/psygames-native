import 'package:flutter_test/flutter_test.dart';
import 'package:synapse_pet/synapse_pet.dart';

void main() {
  final t0 = DateTime(2026, 6, 1, 9);
  DateTime at(num days, [int hour = 9]) => DateTime(2026, 6, 1 + days.floor(), hour);
  SynapseCare eat(SynapseCare c, int from, int days, int meals) {
    for (var d = from; d < from + days; d++) {
      for (var m = 0; m < meals; m++) {
        c = c.fed(at(d, 9 + m));
      }
    }
    return c;
  }

  final newborn = SynapseLook.neutral.copyWith(age: SynapseAge.kitten);

  test('новый кот — обычный, чистый и весёлый котёнок', () => expect(SynapseCare.fresh(t0).look(t0), newborn));

  test('1–2 раза в день: вес не меняется', () {
    for (final meals in [1, 2]) {
      expect(eat(SynapseCare.fresh(t0), 0, 30, meals).weightAt(at(30, 8)), 0);
    }
    // раз в день, но утром, а назавтра вечером
    expect(SynapseCare.fresh(t0).fed(at(0, 9)).weightAt(at(1, 20)), 0);
  });

  test('чаще двух раз в день: шарик на 21-й день подряд, за один день не закормить', () {
    double after(int days, int meals) => eat(SynapseCare.fresh(t0), 0, days, meals).weightAt(at(days - 1, 8 + meals));
    expect(after(1, 9), closeTo(.093, .015), reason: 'сколько ни корми за день — один шаг');
    expect(after(1, 9), closeTo(after(1, 3), .02));
    expect(after(10, 5), closeTo(.5, .02));
    expect(after(20, 5), lessThan(.97));
    expect(after(21, 3), closeTo(1, .001));
    expect(after(60, 9), closeTo(1, .02), reason: 'не больше шарика');
  });

  test('шарик на обычной еде худеет до нормы за три недели, но не дальше', () {
    final fat = eat(SynapseCare.fresh(t0), 0, 21, 3);
    expect(eat(fat, 21, 10, 1).weightAt(at(30, 9)), closeTo(.53, .03));
    expect(eat(fat, 21, 22, 2).weightAt(at(42, 10)), 0);
  });

  test('не кормят: полтора дня держится, на 21-й день кожа да кости, еда возвращает', () {
    final c = SynapseCare.fresh(t0);
    expect(c.weightAt(t0.add(const Duration(hours: 36))), 0);
    expect(c.weightAt(at(7)), closeTo(-.28, .01));
    expect(c.weightAt(at(20)), greaterThan(-.96));
    expect(c.weightAt(at(21)), closeTo(-1, 1e-9));
    expect(c.weightAt(at(300)), -1);
    expect(eat(c, 21, 2, 2).weightAt(at(22, 10)), closeTo(-.6, .001), reason: 'отъедается дней за пять');
    expect(eat(c, 21, 5, 2).weightAt(at(25, 10)), closeTo(0, 1e-9));
  });

  test('у грязи и грусти свои сроки: 14 и 7 дней; мытьё и игра возвращают сразу', () {
    final c = SynapseCare.fresh(t0);
    expect((c.look(at(2)).dirt, c.look(at(1)).sad), (0, 0));
    expect((c.look(at(8)).dirt, c.look(at(4)).sad), (.5, .5));
    expect((c.look(at(7)).dirt < 1, c.look(at(7)).sad), (true, 1));
    expect(c.look(at(14)).dirt, 1);
    final w = c.washed(at(14)).look(at(14)), p = c.played(at(14)).look(at(14));
    expect((w.dirt, w.sad), (0, 1));
    expect((p.dirt, p.sad), (1, 0));
  });

  test('сколько раз ни спрашивай, ответ тот же; перевод часов назад не замораживает уход', () {
    var c = eat(SynapseCare.fresh(t0), 0, 1, 5);
    final once = c.washed(at(6)).weightAt(at(6));
    for (var d = 1; d <= 6; d++) {
      c = c.washed(at(d));
    }
    expect(c.weightAt(at(6)), closeTo(once, 1e-9));
    final future = SynapseCare.fresh(at(400)).fed(at(400)).washed(t0);
    expect(future.look(t0), newborn);
    expect(future.weightAt(at(21)), lessThan(-.9));
  });

  test('запись переживает перезапуск, испорченная не роняет приложение', () {
    final c = eat(SynapseCare.fresh(t0), 0, 1, 4), r = SynapseCare.fromJson(c.toJson())!;
    expect(r.toJson(), c.toJson());
    expect(r.mealsOn(at(0, 20)), 4);
    expect(r.mealsOn(at(1)), 0);
    for (final bad in [null, 'x', <String, Object>{}, {...c.toJson(), 'fed': 'вчера'}, {...c.toJson(), 'weight': double.nan}]) {
      expect(SynapseCare.fromJson(bad), isNull);
    }
  });

  testWidgets('кот считает сам: вид меняется после еды, цвет остаётся, приложение получает запись', (t) async {
    var now = t0;
    final saved = <SynapseCare>[];
    final c = SynapseController(advisor: Advisor(locale: 'ru'), care: SynapseCare.fresh(t0), onCare: saved.add, clock: () => now);
    c.look = c.look.copyWith(coat: SynapseCoats.black);
    for (var i = 0; i < 4; i++) {
      c.feed();
      await t.pump(SynapseController.feedFor);
    }
    expect(c.look.weight, closeTo(.1, .001));
    expect(c.look.coat, SynapseCoats.black);
    expect(saved, hasLength(4));
    now = at(1);
    c.refreshCare();
    c.feed();
    c.feed();
    c.feed();
    final before = c.look.weight;
    c.dance(); // перебили еду — съеденное не пропало
    expect(c.look.weight, greaterThan(before));
    await t.pump(SynapseController.danceFor);

    now = at(22);
    c.refreshCare();
    expect((c.look.dirt, c.look.sad), (1, 1));
    c.bath();
    await t.pump(SynapseController.bathFor);
    c.play();
    await t.pump(SynapseController.playFor);
    expect((c.look.dirt, c.look.sad), (0, 0));
    c.enabled = false;
    c.feed();
    expect(saved, hasLength(9), reason: 'спрятанного кота не кормят');
    c.dispose();
  });

  testWidgets('без care всё как раньше: вид задаёт приложение', (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'ru'))..look = const SynapseLook(weight: .5);
    c.feed();
    await t.pump(SynapseController.feedFor);
    c.refreshCare();
    expect(c.look, const SynapseLook(weight: .5));
    c.dispose();
  });
}
