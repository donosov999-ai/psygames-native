import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/cognitive_runner_kind.dart';
import 'package:psygames_flutter/games/runner/followup_runner_kind.dart';
import 'package:psygames_flutter/games/runner/lab_runner_kind.dart';
import 'package:psygames_flutter/games/runner/pilot_screen.dart' show runnerSeed;
import 'package:psygames_flutter/shell/l10n.dart';

import 'runner_native_route_board_test.dart' show ensureTestEngine;

/// В приложении зерно берётся из времени, а не маленькое число из лаборатории. 26.12.2026 на
/// миллисекундах целиком (больше 2³²) не открывались четыре забега «Пространства».
Future<void> _open(Future<Object> Function() load) async {
  try {
    await load();
  } on ArgumentError catch (e) {
    // Поля Тэтхэма зерна не берут; без настольной библиотеки их держат свои пробы.
    if (!'$e'.contains('libtatham')) rethrow;
    markTestSkipped('нет настольного движка');
  }
}

void main() {
  test('зерно влезает в 32 бита', () => expect(runnerSeed(), inInclusiveRange(0, 0x7ffffffe)));

  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    ensureTestEngine();
    await L.load('ru');
  });
  for (final seed in [runnerSeed(), 0x7ffffffe]) {
    for (final kind in <RunnerScenario>[...FollowupRunnerKind.values, ...LabRunnerKind.values]) {
      test('${kind.slug} открывается на зерне $seed', () => _open(() => kind.load(seed)));
    }
    for (final kind in CognitiveRunnerKind.values) {
      test('${kind.slug} открывается на зерне $seed', () => _open(() => kind.load(seed)));
    }
  }
}
