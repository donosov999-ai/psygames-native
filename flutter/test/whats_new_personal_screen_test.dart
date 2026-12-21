import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/feedback_personal.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/screen_ui.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/web_theme.dart';
import 'package:psygames_flutter/shell/whats_new_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final realLoader = WhatsNewScreen.loadPersonal;
  late SharedState state;

  setUp(() async {
    L.useForTest(
      'ru',
      (jsonDecode(File('assets/l10n/ru.json').readAsStringSync()) as Map)
          .cast<String, String>(),
    );
    ScreenUi.reset();
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
    });
    state = await SharedState.open();
    WhatsNewScreen.appVersion = () async => '2.75.7';
  });

  tearDown(() {
    WhatsNewScreen.loadPersonal = realLoader;
    ScreenUi.reset();
  });

  Future<void> mount(WidgetTester t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(WebTheme.load);
    await t.pumpWidget(MaterialApp(home: WhatsNewScreen(state: state)));
    for (
      var i = 0;
      i < 40 && find.byKey(const ValueKey('whats-new-list')).evaluate().isEmpty;
      i++
    ) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await t.pump();
    }
    await t.runAsync(() => Future<void>.delayed(Duration.zero));
    await t.pump();
  }

  testWidgets('shows gratitude, own report, team reply and an available fix', (
    t,
  ) async {
    WhatsNewScreen.loadPersonal = (_, _) async => const PersonalFeedback(
      dialog: [
        {'id': 'r1', 'message': 'Моё обращение', 'dev_reply': 'Ответ команды'},
      ],
      fixed: [
        {
          'id': 'r2',
          'message': 'Второе обращение',
          'fixed_in_version': '2.75.7',
          'fix_note': 'Исправили переход',
        },
      ],
    );
    await mount(t);
    expect(find.byKey(const ValueKey('whats-new-personal')), findsOneWidget);
    expect(find.text(L.t('thanksForReports')), findsOneWidget);
    expect(find.text('«Моё обращение»'), findsOneWidget);
    expect(find.text('← Ответ команды'), findsOneWidget);
    expect(find.text('✓ ${L.t('fixedInThisUpdate')}'), findsOneWidget);
    expect(find.text('Исправили переход'), findsOneWidget);
    expect(find.byKey(const ValueKey('whats-new-v2.75.7')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'profile switch clears the old author and revokes a late response',
    (t) async {
      final old = Completer<PersonalFeedback>();
      WhatsNewScreen.loadPersonal = (s, _) {
        if (s.activeProfile == 'nzt48') return old.future;
        return Future.value(
          const PersonalFeedback(
            dialog: [
              {'id': 'free', 'message': 'Для FREE', 'dev_reply': null},
            ],
            fixed: [],
          ),
        );
      };
      await mount(t);
      await t.runAsync(() => state.set('psygames_active_profile', 'free'));
      await t.pump();
      await t.runAsync(() => Future<void>.delayed(Duration.zero));
      await t.pump();
      expect(find.text('«Для FREE»'), findsOneWidget);
      old.complete(
        const PersonalFeedback(
          dialog: [
            {
              'id': 'old',
              'message': 'Чужой старый ответ',
              'dev_reply': 'Не показывать',
            },
          ],
          fixed: [],
        ),
      );
      await t.pump();
      expect(find.textContaining('Чужой старый ответ'), findsNothing);
      expect(find.textContaining('Не показывать'), findsNothing);
      expect(find.text('«Для FREE»'), findsOneWidget);
    },
  );

  testWidgets(
    'personal network failure leaves the native release archive available',
    (t) async {
      WhatsNewScreen.loadPersonal = (_, _) async =>
          throw StateError('offline');
      await mount(t);
      expect(find.byKey(const ValueKey('whats-new-list')), findsOneWidget);
      expect(find.byKey(const ValueKey('whats-new-load-error')), findsNothing);
      expect(find.byKey(const ValueKey('whats-new-personal')), findsNothing);
      expect(find.text('${L.t('updCheckBtn')} · v2.75.7'), findsOneWidget);
    },
  );
}
