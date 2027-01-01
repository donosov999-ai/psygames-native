import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:psygames_flutter/shell/hub_start.dart';

/// У РАЗВИЛКИ ЕСТЬ МЕСТО ПОД ШАПКУ РАЗДЕЛА — И ОНО НАД КАРТОЧКАМИ.
///
/// 🔴 ЗАЧЕМ. В вебе над выбором игр стоит ЗАРЯДКА раздела: карточка, которая
/// ставит несколько упражнений подряд по их собственным лестницам. Такие есть у
/// «Шахмат» и у «Слов». Без слота раздел вынужден либо писать свой экран
/// развилки вместо общего — и счёт «правок каркаса ноль» кончается, — либо
/// включить перехват и молча отнять у человека рабочую зарядку.
///
/// ⚠️ Порядок не косметика: шапка ВЫШЕ градиентного заголовка, потому что
/// зарядка — это действие, а заголовок только называет раздел. Человек,
/// пришедший «размяться», не должен искать кнопку под описанием.
void main() {
  testWidgets('🔴 шапка показывается над карточками, и без неё развилка прежняя', (t) async {
    // ⚠️ ОДНА ПРОБА НА ОБА СЛУЧАЯ, А НЕ ДВЕ. Две пробы здесь зависели от ПОРЯДКА:
    // вторая не находила шапку, хотя поодиночке проходила обе. Причина — общий
    // экран грузит карточки из ассета, и незавершённый хвост первой пробы мешал
    // второй. Проба, зависящая от порядка, краснеет на чужой правке и уводит
    // искать дефект там, где его нет.
    SharedPreferences.setMockInitialValues({});
    final s = await SharedState.open();
    // Заголовок развилки идёт ключом словаря (с 30.09.2026), как в вебе: без
    // загруженного словаря экран показал бы сам ключ, а не «Шахматы».
    await L.load('ru');

    Widget hub({Widget? header}) => MaterialApp(
          home: HubScreen(
            state: s,
            hubRoute: '/games/chess-hub',
            icon: Icons.extension,
            gradient: const [Colors.blue, Colors.indigo],
            header: header,
          ),
        );

    await t.pumpWidget(hub());
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    // Имя раздела стоит один раз, в строке приложения: шапка занята тропой и забегами (01.01.2027).
    expect(find.text('Шахматы'), findsOneWidget, reason: 'развилка загрузилась');
    expect(find.text('зарядка раздела'), findsNothing, reason: 'без шапки её и нет');

    await t.pumpWidget(hub(header: const Text('зарядка раздела')));
    await t.pump();
    expect(find.text('зарядка раздела'), findsOneWidget);

    // Порядок не косметика: сверху продолжение тропы и забегов, под ним зарядка, ниже игры.
    final header = t.getTopLeft(find.text('зарядка раздела')).dy;
    expect(header, greaterThan(t.getTopLeft(find.byType(HubStart)).dy));
    expect(header, lessThan(t.getTopLeft(find.byKey(const ValueKey('hub-card-/games/chess-blind'))).dy));
  });
}
