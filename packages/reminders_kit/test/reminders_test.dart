import 'package:flutter_test/flutter_test.dart';
import 'package:reminders_kit/reminders_kit.dart';

class _Phone implements ReminderPhone {
  _Phone({this.granted = true, this.answer = true});
  bool granted, answer;
  int asked = 0;
  List<PhoneReminder> set = const [];
  @override
  set onOpen(void Function(String open) open) {}
  @override
  Future<bool> ask() async {
    asked++;
    return granted = answer;
  }

  @override
  Future<bool> allowed() async => granted;
  @override
  Future<String?> launchedWith() async => null;
  @override
  Future<void> replace(List<PhoneReminder> all) async => set = all;
}

class _Source implements ReminderSource {
  final memory = <String, String>{};
  @override
  bool doneOn(DateTime day) => false;
  @override
  ReminderText daily(DateTime at) => (title: 't', body: 'b', open: '/day');
  @override
  Future<({DateTime last, ReminderText text})?> comeback() async => null;
  @override
  String? read(String key) => memory[key];
  @override
  Future<void> write(String key, String value) async => memory[key] = value;
}

void main() {
  const both = ReminderPrefs(daily: true, hour: 19, comeback: true);
  Reminders app(_Phone phone, [_Source? source]) => Reminders(
    source ?? _Source(), phone, defaults: both, clock: () => DateTime(2027, 2, 25, 12),
  );

  test('выключил всё сам: не спрашиваем и отметку не ставим', () async {
    for (final granted in [false, true]) {
      final source = _Source(), phone = _Phone(granted: granted);
      await app(phone, source).save(const ReminderPrefs());
      expect(await app(phone, source).askOnce(), granted);
      expect((phone.asked, app(phone, source).asked), (0, false));
    }
  });

  test('раздел открыт до первой игры: спросили там же; после отказа переключатель спросит снова', () async {
    final phone = _Phone(granted: false, answer: false);
    final reminders = app(phone);
    expect(await reminders.askOnce(), isFalse);
    expect(await reminders.askOnce(), isFalse);
    expect(phone.asked, 1);
    // Без разрешения приложение может показывать всё выключенным: человек включает одно.
    expect(await reminders.save(const ReminderPrefs(daily: true, hour: 19)), isFalse);
    expect((phone.asked, phone.set.length), (2, 0));
    phone.answer = true;
    expect(await reminders.save(both), isTrue);
    expect((phone.asked, phone.set.length), (3, remindersAhead));
  });

  test('разрешение есть без вопроса (Android до 13): план встаёт при запуске', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final phone = _Phone();
    await app(phone).start();
    expect((phone.asked, phone.set.length), (0, remindersAhead));
  });

  test('включено, пока человек не выбрал; приложение может начать с другого', () async {
    final source = _Source();
    expect(Reminders(source, _Phone()).prefs.comeback, isTrue);
    const evening = ReminderPrefs(daily: true, hour: 19, comeback: true);
    final reminders = Reminders(source, _Phone(), defaults: evening);
    expect((reminders.prefs.daily, reminders.prefs.hour), (true, 19));
    await reminders.save(const ReminderPrefs());
    expect(Reminders(source, _Phone(), defaults: evening).prefs.on, isFalse);
  });

  for (final (ahead, want) in [(null, 3), (14, 14)]) {
    test('запас дней: просили $ahead — стоит $want, у каждого дня свой номер', () async {
      final phone = _Phone();
      DateTime clock() => DateTime(2027, 2, 25, 12);
      final reminders = ahead == null
          ? Reminders(_Source(), phone, clock: clock)
          : Reminders(_Source(), phone, clock: clock, ahead: ahead);
      await reminders.save(const ReminderPrefs(daily: true));
      expect(phone.set, hasLength(want));
      expect({for (final item in phone.set) item.id}, hasLength(want));
    });
  }
}
