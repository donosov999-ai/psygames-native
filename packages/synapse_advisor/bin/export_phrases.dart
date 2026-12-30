// Exports the phrase bank to JSON for the JS advisor — one source for both, no drift.
import 'dart:convert';
import 'dart:io';
import 'package:synapse_advisor/synapse_advisor.dart';

void main(List<String> args) {
  final out = args.isNotEmpty ? args.first : '../synapse_advisor_js/phrases.json';
  File(out).writeAsStringSync(const JsonEncoder.withIndent(' ').convert(defaultPhrases));
  stdout.writeln('phrases → $out (${defaultPhrases.length} meanings)');
}
