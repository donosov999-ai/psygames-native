import 'package:flutter_test/flutter_test.dart';
import 'package:reminders_kit/reminders_kit.dart';

class _Phone implements ReminderPhone {
  List<PhoneReminder> set = const [];
  @override
  set onOpen(void Function(String open) open) {}
  @override
  Future<bool> ask() async => true;
  @override
  Future<bool> allowed() async => true;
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
