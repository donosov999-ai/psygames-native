import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final (language, level, instruction, reverse, length) in [
    ('ru', 1, 'Повторите в том же порядке', false, 3),
    ('en', 10, 'Reproduce in reverse order', true, 8),
  ]) {
    testWidgets(
      'personal Corsi L$level: start and reproduce the visible sequence ($language)',
      (t) async {
        GamePreset.clear();
        addTearDown(GamePreset.clear);
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': 'nzt48',
          'psygames_sound_enabled': 'false',
          'psygames_corsi_level_nzt48': '$level',
          'language': language,
        });
        final state = await SharedState.open();
        await L.load(language);
        await t.pumpWidget(
          MaterialApp(
            theme: appShellTheme(
              state,
              brightness: Brightness.light,
              templateOverride: UiTemplate.aurora,
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(1.7)),
              child: child!,
            ),
            home: AuroraGameScope(
              route: '/games/corsi',
              child: CorsiScreen(state: state),
            ),
          ),
        );
        final start = find.widgetWithText(FilledButton, L.t('start'));
        for (var i = 0; i < 80 && start.evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 75));
        }
        expect(find.text(instruction), findsOneWidget);
        expect(start, findsOneWidget);
        expect(find.byKey(const Key('warmup-skip-step')), findsNothing);
        expect(GamePreset.isWarmup, isFalse);
        await t.tap(start);
        await t.pump();

        final prompt = find.byKey(const Key('corsi-direction-prompt'));
        final board = find.byType(CorsiBoardView);
        final position = t.getRect(board);
        void checkPrompt() {
          expect(t.widget<Text>(prompt).data, instruction);
          final render = t.renderObject<RenderParagraph>(
            find.descendant(of: prompt, matching: find.byType(RichText)),
          );
          expect(render.didExceedMaxLines, isFalse);
          expect(t.getRect(board), position);
        }

        checkPrompt();
        Finder block(int n) => find.byKey(Key('corsi-block-$n'));
        bool glowing(int n) {
          final element = t.element(block(n));
          return element.findAncestorWidgetOfExactType<Material>()?.color ==
              Theme.of(element).colorScheme.primary;
        }

        final flashes = <int>[];
        int? last;
        for (
          var i = 0;
          i < 170 && t.widget<InkWell>(block(0)).onTap == null;
          i++
        ) {
          final glow = [
            for (var n = 0; n < 9; n++)
              if (glowing(n)) n,
          ];
          expect(glow.length, lessThanOrEqualTo(1));
          if (glow.isNotEmpty && glow.single != last) flashes.add(glow.single);
          last = glow.firstOrNull;
          await t.pump(const Duration(milliseconds: 60));
        }
        checkPrompt();
        expect(flashes, hasLength(length));
        expect(t.widget<InkWell>(block(0)).onTap, isNotNull);
        final sequence = reverse ? flashes.reversed : flashes;
        for (final n in sequence) {
          await t.tap(block(n));
          await t.pump();
        }
        expect(glowing(sequence.last), isTrue);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}
