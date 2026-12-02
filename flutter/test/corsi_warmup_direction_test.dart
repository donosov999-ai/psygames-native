import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/warmup_step_bridge.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(GamePreset.clear);

  for (final (language, mode, expected) in [
    ('ru', 'forward', 'Повторите в том же порядке'),
    ('en', 'backward', 'Reproduce in reverse order'),
  ]) {
    testWidgets(
      'Corsi workout $language/$mode: direction before flash and on recall',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': 'nzt48',
          'psygames_corsi_level_nzt48':
              '12', // The personal ladder uses reverse here.
        });
        final state = await SharedState.open();
        await tester.runAsync(() => L.load(language));
        GamePreset.set({'wu': '1', 'mode': mode, 'startLen': '3'});
        final info = ValueNotifier<WarmupStepInfo?>(
          const WarmupStepInfo(idx: 1, total: 4, title: 'Corsi'),
        );
        addTearDown(info.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: applyUiTemplate(
              classicShellTheme(Brightness.light),
              UiTemplate.aurora,
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(1.7)),
              child: child!,
            ),
            home: WarmupStepFrame(
              info: info,
              onSkip: () => true,
              child: CorsiScreen(state: state),
            ),
          ),
        );
        await tester.pump();
        final prompt = find.byKey(const Key('corsi-direction-prompt'));
        final board = find.byType(CorsiBoardView);
        expect(tester.widget<Text>(prompt).data, expected);
        expect(find.byKey(const Key('warmup-skip-step')), findsOneWidget);
        final initial = tester.getRect(board);
        for (var i = 0; i < 9; i++) {
          await tester.pump(const Duration(milliseconds: 450));
        }
        expect(tester.widget<Text>(prompt).data, expected);
        expect(
          tester.getRect(board),
          initial,
          reason: 'phase must not move any memorized tile',
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
