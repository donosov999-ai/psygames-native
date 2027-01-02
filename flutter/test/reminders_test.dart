import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/reminders.dart';
import 'package:psygames_flutter/shell/settings_screen.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Phone implements ReminderPhone {
  bool granted = false;
  bool answer = true;
  int asked = 0;
  List<PhoneReminder> set = const [];

  /// Сколько раз телефон вообще трогали.
  int calls = 0;
  String? launch;
  late void Function(String) tap;

  @override
  set onOpen(void Function(String open) value) => tap = value;
  @override
  Future<bool> ask() async {
    asked++;
    return granted = answer;
  }

  @override
  Future<bool> allowed() async => granted;
  @override
  Future<String?> launchedWith() async => launch;
  @override
  Future<void> replace(List<PhoneReminder> all) async {
    calls++;
    set = all;
  }
}

/// Решения Дениса: «главное не перегрузить, чтобы не было слишком много» (01.01.2027);
/// «Продолжим?» включено у всех, разрешение просим сами один раз (02.01.2027).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final noon = DateTime(2027, 1, 5, 12);

  group('телефон', () {
    late SharedState state;
    late _Phone phone;
    late DateTime now;

    Future<Reminders> open({List<Map<String, Object?>> sessions = const [], List<Object?> history = const []}) async {
      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        'psygames_active_profile': 'free',
        'psygames_sessions': jsonEncode([
          for (final s in sessions) {'profile_id': 'free', 'time_seconds': 60, ...s},
        ]),
        'psygames_warmup_history': jsonEncode(history),
      });
      state = await SharedState.open();
      await L.load('ru');
      phone = _Phone();
      now = noon;
      return PsyGamesReminders.open(state, phone: phone, clock: () => now);
    }

    final played = [
      {'game_type': 'sudoku', 'timestamp': DateTime(2027, 1, 5, 9).toUtc().toIso8601String()},
    ];

    test('включено у всех; при запуске не спрашиваем и без разрешения ничего не ставим', () async {
      final reminders = await open(sessions: played);
      expect((reminders.prefs.comeback, reminders.prefs.daily), (true, false));
      await reminders.start();
      await reminders.refresh();
      expect((phone.asked, phone.calls), (0, 0));
      expect(state.get('psygames_reminders_plan_v1'), isNull);
    });

    test('после первой игры телефон спрашивает один раз; разрешил — «Продолжим?» стоит', () async {
      PsyGamesReminders.instance = await open();
      addTearDown(() => PsyGamesReminders.instance = null);
      await PsyGamesReminders.askAfterGame();
      expect(phone.asked, 0, reason: 'ещё не играл — звать некуда, рано');
      await state.set('psygames_sessions', jsonEncode([
        for (final s in played) {'profile_id': 'free', 'time_seconds': 60, ...s},
      ]));
      await PsyGamesReminders.askAfterGame();
      await PsyGamesReminders.askAfterGame();
      expect(phone.asked, 1);
      expect(phone.set.single.open, contains('sudoku'));
      expect(phone.set.single.at, DateTime(2027, 1, 6, 12));
    });

    test('отказал — сами больше не просим, выключатель работает и без разрешения', () async {
      final reminders = PsyGamesReminders.instance = await open(sessions: played);
      addTearDown(() => PsyGamesReminders.instance = null);
      phone.answer = false;
      await PsyGamesReminders.askAfterGame();
      await PsyGamesReminders.askAfterGame();
      await reminders.askOnce();
      await reminders.start();
      expect((phone.asked, phone.calls), (1, 0));
      expect(await reminders.save(const ReminderPrefs()), isTrue);
      expect(reminders.prefs.on, isFalse);
      // Разрешил потом в настройках телефона и включил — заработало.
      phone.granted = true;
      await reminders.save(const ReminderPrefs(comeback: true));
      expect(phone.set, hasLength(1));
    });

    test('обновление: свой выбор человека не меняется', () async {
      for (final (saved, want) in [
        ('{"daily":false,"hour":9,"comeback":false}', (false, false)),
        ('{"daily":true,"hour":21,"comeback":false}', (true, false)),
      ]) {
        final reminders = PsyGamesReminders.instance = await open(sessions: played);
        await state.set('psygames_reminders_v1', saved);
        await reminders.start();
        await PsyGamesReminders.askAfterGame();
        expect((reminders.prefs.daily, reminders.prefs.comeback), want);
        expect(phone.asked, want.$1 ? 1 : 0);
        PsyGamesReminders.instance = null;
      }
    });

    test('обновление: разрешение уже есть, выбора не было — встаёт без вопросов', () async {
      final reminders = await open(sessions: played);
      phone.granted = true;
      await reminders.start();
      expect(phone.asked, 0);
      expect(phone.set, hasLength(1));
    });

    test('отказал — ничего не включилось, при запуске снова не спрашиваем', () async {
      final reminders = await open();
      phone.answer = false;
      expect(await reminders.save(const ReminderPrefs(daily: true)), isFalse);
      expect(reminders.prefs.daily, isFalse);
      await reminders.start();
      expect(phone.asked, 1);
      expect(phone.set, isEmpty);
    });

    test('зарядка: слова по часу, ведёт на вкладку зарядки; выключил — снято', () async {
      final reminders = await open(history: [
        {'date': '2027-01-05', 'completed': true},
      ]);
      await reminders.save(const ReminderPrefs(daily: true, hour: 21));
      expect(phone.set, hasLength(3));
      expect(phone.set.first.at, DateTime(2027, 1, 6, 21), reason: 'сегодня зарядка уже сделана');
      expect(phone.set.first.title, 'Вечерняя зарядка');
      expect(phone.set.first.open, remindersWorkoutRoute);
      expect({for (final item in phone.set) item.id}, hasLength(3));
      await reminders.save(const ReminderPrefs());
      expect(phone.set, isEmpty);
    });

    test('зовём туда, где сыграно больше за последние сутки; поровну — в более свежую', () async {
      Map<String, Object?> play(String game, DateTime at) =>
          {'game_type': game, 'timestamp': at.toUtc().toIso8601String()};
      for (final (sudoku, schulte, want) in [(3, 1, 'sudoku'), (1, 3, 'schulte'), (1, 1, 'schulte')]) {
        final reminders = await open(sessions: [
          // Позавчера другая игра шла весь день: за сутки она не считается.
          for (var i = 0; i < 9; i++) play('corsi', DateTime(2027, 1, 3, 9, i)),
          for (var i = 0; i < sudoku; i++) play('sudoku', DateTime(2027, 1, 5, 9, i)),
          for (var i = 0; i < schulte; i++) play('schulte_table', DateTime(2027, 1, 5, 11, i)),
        ]);
        await reminders.save(const ReminderPrefs(comeback: true));
        final item = phone.set.single;
        expect(item.open, contains(want), reason: '$sudoku:$schulte');
        expect(item.body, 'Продолжим?');
        expect(item.title, isNotEmpty);
      }
    });

    test('шаги зарядки не выбирают игру', () async {
      final reminders = await open(sessions: [
        {'game_type': 'sudoku', 'timestamp': DateTime(2027, 1, 5, 9).toUtc().toIso8601String()},
        for (var i = 0; i < 4; i++)
          {
            'game_type': 'corsi', 'session_tag': 'warmup',
            'timestamp': DateTime(2027, 1, 5, 11, i).toUtc().toIso8601String(),
          },
      ]);
      await reminders.save(const ReminderPrefs(comeback: true));
      expect(phone.set.single.open, contains('sudoku'));
    });

    test('сработало сегодня — сменил час, второго сегодня не будет', () async {
      final reminders = await open();
      now = DateTime(2027, 1, 5, 8);
      await reminders.save(const ReminderPrefs(daily: true, hour: 9));
      expect(phone.set.first.at, DateTime(2027, 1, 5, 9));
      now = DateTime(2027, 1, 5, 10);
      await reminders.save(const ReminderPrefs(daily: true, hour: 20));
      expect(phone.set.first.at, DateTime(2027, 1, 6, 20));
    });

    test('нажатие отдаёт адрес оболочке и на живом приложении, и при запуске', () async {
      final reminders = await open();
      phone.tap('/games/sudoku');
      expect(reminders.opened.value, '/games/sudoku');
      final second = await open();
      await second.save(const ReminderPrefs(daily: true));
      phone.launch = remindersWorkoutRoute;
      await second.start();
      expect(second.opened.value, remindersWorkoutRoute);
    });

    testWidgets('настройки: включается, показывает час, отказ говорит, где разрешить', (t) async {
      late Reminders reminders;
      await t.runAsync(() async => reminders = await open());
      PsyGamesReminders.instance = reminders;
      addTearDown(() => PsyGamesReminders.instance = null);
      for (final (template, size, scale) in [
        (UiTemplate.aurora, const Size(390, 844), 1.0),
        (UiTemplate.aurora, const Size(320, 568), 2.0),
        (UiTemplate.classic, const Size(390, 844), 1.0),
      ]) {
        final at = '${template.name} $size';
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.runAsync(() => reminders.save(const ReminderPrefs()));
        await t.runAsync(() => state.set(uiTemplateKey, template.id));
        phone.answer = false;
        phone.granted = false;
        await t.pumpWidget(MaterialApp(
          key: ValueKey(at),
          theme: applyUiTemplate(ThemeData.light(), template),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: SettingsScreen(state: state),
        ));
        await t.pumpAndSettle();
        if (template == UiTemplate.aurora) {
          final link = find.byKey(const Key('settings-open-reminders'));
          await t.ensureVisible(link);
          await t.pumpAndSettle();
          await t.tap(link);
          await t.pumpAndSettle();
        }
        final workout = find.byKey(const Key('settings-remind-workout'));
        Future<void> press() async {
          await t.ensureVisible(workout);
          await t.pumpAndSettle();
          await t.tap(workout);
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
          await t.pumpAndSettle();
        }

        expect(find.byKey(const Key('settings-remind-hour')), findsNothing, reason: at);
        await press();
        expect(reminders.prefs.on, isFalse, reason: at);
        expect(find.text(L.t('remindDenied')), findsOneWidget, reason: at);
        phone.answer = true;
        await press();
        expect(reminders.prefs.daily, isTrue, reason: at);
        expect(find.byKey(const Key('settings-remind-hour')), findsOneWidget, reason: at);
        expect(find.text('09:00'), findsWidgets, reason: at);
        expect(find.text(L.t('remindOnceADay')), findsOneWidget, reason: at);
        expect(t.takeException(), isNull, reason: at);
      }
    });
  });
}
