import 'package:flutter_test/flutter_test.dart';
import 'package:practice_kit/practice_kit.dart';

void main() {
  tearDown(() => practiceTextTranslator = null);

  test('без словаря приложения: русский, английский, иначе английский', () {
    expect(builtInText('ru', 'Живот', 'Abdomen'), 'Живот');
    expect(builtInText('en', 'Живот', 'Abdomen'), 'Abdomen');
    expect(builtInText('tr', 'Живот', 'Abdomen'), 'Abdomen');
  });

  test('словарь приложения переводит остальные языки, но не ru и en', () {
    practiceTextTranslator = (locale, ru, en) => '$locale:$en';
    expect(builtInText('tr', 'Живот', 'Abdomen'), 'tr:Abdomen');
    expect(builtInText('ru', 'Живот', 'Abdomen'), 'Живот');
    expect(builtInText('en', 'Живот', 'Abdomen'), 'Abdomen');
  });
}
