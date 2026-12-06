// 🔴 Окна мягкого старта — один вид у всех шести игр (решение Дениса 06.12.2026, «сначала
// поправь окна»). Кадры показали разнобой: у Шульте и SET окно белое, у OSpan и N-back —
// сиреневое, потому что окно брало тему ПОЛЯ, а поле у части игр ещё классическое.
// Закон: окно выбора «Разбор / Пробный заход» и окно пробного захода рисуются в теме
// РАМКИ игры (AuroraFrame — та же, что у шапки и паузы); заголовок пробного захода —
// «Пробный заход», а не «Разбор по шагам» (так звалась кнопка разбора — путались).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/n_back/screen.dart';
import 'package:psygames_flutter/games/ospan/screen.dart';
import 'package:psygames_flutter/games/schulte/screen.dart';
import 'package:psygames_flutter/games/set_game/screen.dart';
import 'package:psygames_flutter/games/stroop/screen.dart';
import 'package:psygames_flutter/games/switching_task/screen.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedState state;
  setUp(() async {
    GamePreset.clear();
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
    await L.load('ru');
  });
  tearDown(GamePreset.clear);

  // Рамка и поле нарочно разных цветов: по окну сразу видно, чью тему оно взяло.
  final frame = ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFE53935)));
  final field = ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3949AB)));

  Future<void> launch(WidgetTester tester, Widget game) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      theme: field,
      home: AuroraFrame(theme: frame, child: game),
    ));
    await tester.pumpAndSettle();
  }

  void expectFrameLook(WidgetTester tester, String where) {
    final dialog = find.byType(AlertDialog).last;
    expect(dialog, findsOneWidget, reason: '$where: окно открыто');
    expect(Theme.of(tester.element(dialog)).colorScheme.primary, frame.colorScheme.primary,
        reason: '$where: окно в теме рамки, а не поля');
  }

  for (final (id, title, make) in <(String, String, Widget Function(SharedState))>[
    ('schulte', 'Шульте', (s) => SchulteScreen(state: s)),
    ('set', 'SET', (s) => SetGameScreen(state: s)),
    ('ospan', 'OSpan', (s) => OspanScreen(state: s)),
    ('nb', 'N-back', (s) => NBackScreen(state: s)),
    ('stroop', 'Струп', (s) => StroopScreen(state: s)),
    ('switching', 'Переключение', (s) => SwitchingTaskScreen(state: s)),
  ]) {
    testWidgets('$title: выбор и пробный заход — в теме рамки, заголовок «Пробный заход»', (tester) async {
      await launch(tester, make(state));
      final help = find.byKey(const Key('game-help-menu'));
      if (help.evaluate().isNotEmpty) {
        await tester.tap(help);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const Key('game-lesson')));
      await tester.pumpAndSettle();
      expectFrameLook(tester, '$title, выбор');

      await tester.tap(find.byKey(Key('$id-practice-option')));
      await tester.pumpAndSettle();
      expectFrameLook(tester, '$title, пробный заход');
      // У SET первым идёт пример «что такое SET», заход — по его кнопке.
      final setGo = find.descendant(
          of: find.byType(AlertDialog), matching: find.widgetWithText(FilledButton, L.t('abName_practice_run')));
      if (id == 'set' && setGo.evaluate().isNotEmpty) {
        await tester.tap(setGo);
        await tester.pumpAndSettle();
        expectFrameLook(tester, '$title, пробный заход');
      }
      final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog).last);
      expect((dialog.title as Text?)?.data, L.t('abName_practice_run'),
          reason: '$title: окно пробного захода называется «Пробный заход»');
    });
  }
}
