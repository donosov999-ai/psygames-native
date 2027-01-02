import 'dart:io';

import 'package:integration_test/integration_test.dart';

import '../test/support/championship_word_scenarios.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  registerChampionshipWordScenarios(
    capture: (name) async {
      final bytes = await binding.takeScreenshot(name);
      await File('${Directory.systemTemp.path}/words-championship-$name.png')
          .writeAsBytes(bytes, flush: true);
    },
  );
}
