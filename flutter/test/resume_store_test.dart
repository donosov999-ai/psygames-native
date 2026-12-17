import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// НЕЗАКОНЧЕННАЯ ПАРТИЯ ЧИТАЕТСЯ ОБЕИМИ ПОЛОВИНАМИ ОДИНАКОВО.
///
/// 🔴 Проба сверяет формат С ВЕБ-СТОРОНОЙ, а не сама с собой. Ключ и конверт
/// заданы в `frontend/src/services/resume.ts`; разойдутся — партия, сохранённая
/// одной половиной, не откроется другой, и это будет выглядеть как сломанное
/// сохранение, а не как разъехавшийся формат.
void main() {
  late SharedState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'psygames_active_profile': 'free'});
    state = await SharedState.open();
  });

  ResumeStore store({int v = 1}) => ResumeStore(state, 'sudoku', v);

  test('🔴 ключ ровно такой же, как у веб-версии', () async {
    await store().save({'board': '123'});
    expect(state.get('psygames_resume_sudoku___shared__'), isNotNull,
        reason: 'веб пишет psygames_resume_<игра>_<профиль> — расходиться нельзя');
  });

  test('🔴 конверт тот же: v, savedAt, state', () async {
    await store(v: 3).save({'board': '123'});
    final env = jsonDecode(state.get('psygames_resume_sudoku___shared__')!) as Map<String, dynamic>;
    expect(env.keys.toSet(), {'v', 'savedAt', 'state'});
    expect(env['v'], 3);
    expect(env['savedAt'], isA<int>());
    expect(env['state'], {'board': '123'});
  });

  test('партия читается обратно', () async {
    await store().save({'board': '123', 'moves': 7});
    expect(await store().load(), {'board': '123', 'moves': 7});
  });

  test('превью не трогает ни действующий, ни просроченный, ни битый снимок', () async {
    const key = 'psygames_resume_sudoku___shared__';
    await store().save({'board': '123'});
    final before = state.get(key)!;
    expect(store().peek(), {'board': '123'});
    expect(store(v: 2).peek(), isNull);
    expect(state.get(key), before);
    final old = DateTime.now().millisecondsSinceEpoch - ResumeStore.maxAge.inMilliseconds - 1;
    final expired = jsonEncode({'v': 1, 'savedAt': old, 'state': {'board': '1'}});
    for (final invalid in [expired, 'не json вовсе']) {
      await state.set(key, invalid);
      expect(store().peek(), isNull);
      expect(state.get(key), invalid);
    }
  });

  test('🔴 чужая версия состава не читается и стирается', () async {
    await store(v: 1).save({'board': '123'});
    expect(await store(v: 2).load(), isNull,
        reason: 'старая запись новым кодом дала бы доску, которой не бывает');
    expect(state.get('psygames_resume_sudoku___shared__'), isNull, reason: 'и не висит вечно');
  });

  test('🔴 просроченная партия не воскресает — срок тот же, что у веба', () async {
    final old = DateTime.now().millisecondsSinceEpoch - ResumeStore.maxAge.inMilliseconds - 1;
    await state.set('psygames_resume_sudoku___shared__',
        jsonEncode({'v': 1, 'savedAt': old, 'state': {'board': '1'}}));
    expect(await store().load(), isNull);
    expect(state.get('psygames_resume_sudoku___shared__'), isNull);
  });

  test('битая запись не роняет экран и не остаётся мусором', () async {
    await state.set('psygames_resume_sudoku___shared__', 'не json вовсе');
    expect(await store().load(), isNull);
    expect(state.get('psygames_resume_sudoku___shared__'), isNull);
  });

  test('пустое состояние не пишется — иначе «есть что продолжить», а нечего', () async {
    await store().save({});
    expect(state.get('psygames_resume_sudoku___shared__'), isNull);
  });

  test('🔴 партия общая: другой профиль видит ту же незаконченную доску', () async {
    await store().save({'board': '123'});
    await state.set('psygames_active_profile', 'nzt48');
    expect(await ResumeStore(state, 'sudoku', 1).load(), {'board': '123'});
  });

  test('доиграл — записи нет', () async {
    await store().save({'board': '123'});
    await store().clear();
    expect(await store().load(), isNull);
  });
}
