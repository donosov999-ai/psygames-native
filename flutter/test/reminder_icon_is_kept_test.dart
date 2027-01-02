import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Значок напоминаний зовут только по имени, поэтому сжатие ресурсов в релизе считает его
/// лишним. Без строки в keep.xml он пропадает, и напоминания на Android не включаются.
void main() {
  test('значок напоминаний защищён от сжатия ресурсов', () {
    const res = 'android/app/src/main/res';
    final icon = RegExp(r"androidIcon:\s*'(\w+)'")
        .firstMatch(File('lib/shell/reminders.dart').readAsStringSync())!
        .group(1)!;
    expect(
      File('$res/drawable/$icon.xml').existsSync(),
      isTrue,
      reason: 'нет рисунка $icon',
    );
    final kept = RegExp(r'tools:keep="([^"]*)"')
        .firstMatch(File('$res/raw/keep.xml').readAsStringSync())!
        .group(1)!
        .split(',')
        .map((e) => e.trim());
    expect(kept, contains('@drawable/$icon'));
  });
}
