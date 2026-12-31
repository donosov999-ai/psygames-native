// tool/talk_<язык>.txt → lib/src/talk_bank.dart. Править тексты только в txt:  dart run bin/build_talk.dart
// Метки (`@teen`, `@win`, `@lose`) ставятся только в talk_ru.txt: остальные языки берут их по номеру строки.
// Проверка перевода: python3 tool/check_talk.py <язык>
// 🔴 Память у людей хранит НОМЕР фразы: новую дописывай в конец раздела, старую заменяй на месте, не удаляй.
import 'dart:io';

void main() {
  final out = StringBuffer('// СОБРАНО из tool/talk_*.txt командой `dart run bin/build_talk.dart` — руками не править.\n'
      '// © 2026 Denis Onosov (ODV999). All rights reserved. Proprietary.\n'
      '// ignore_for_file: lines_longer_than_80_chars\n\n'
      'const talkBank = <String, Map<String, List<String>>>{\n');
  final files = Directory('tool').listSync().whereType<File>().where((f) => RegExp(r'talk_[\w-]+\.txt$').hasMatch(f.path)).toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  final tags = <String, List<String>>{};
  var topic = '';
  for (final line in File('tool/talk_ru.txt').readAsLinesSync()) {
    if (line.startsWith('## ')) {
      tags[topic = line.substring(3).trim()] = [];
    } else if (line.trim().isNotEmpty) {
      tags[topic]!.add(RegExp(r'^(@\w+ )*').stringMatch(line)!);
    }
  }
  for (final f in files) {
    final locale = RegExp(r'talk_([\w-]+)\.txt$').firstMatch(f.path)![1];
    out.writeln("  '$locale': {");
    var n = 0, i = 0, open = false;
    for (final line in f.readAsLinesSync()) {
      if (line.startsWith('## ')) {
        if (open) out.writeln('    ],');
        out.writeln("    '${line.substring(3).trim()}': [");
        topic = line.substring(3).trim();
        i = 0;
        open = true;
      } else if (line.trim().isNotEmpty) {
        final text = locale == 'ru' ? line.trim() : '${tags[topic]![i++]}${line.trim()}';
        out.writeln("      '${text.replaceAll(r'\', r'\\').replaceAll("'", r"\'").replaceAll(r'$', r'\$')}',");
        n++;
      }
    }
    out.writeln('    ],\n  },');
    stdout.writeln('$locale: $n');
  }
  out.writeln('};');
  File('lib/src/talk_bank.dart').writeAsStringSync(out.toString());
}
