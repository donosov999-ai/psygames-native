import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/shell/game_effect_audio.dart';
import 'package:psygames_flutter/shell/game_colors.dart';
import 'package:psygames_flutter/shell/pilot_liquid_surface.dart';
import 'package:psygames_flutter/shell/pilot_press_response.dart';
import 'package:psygames_flutter/shell/reward_effects.dart';

void main() {
  test('central jewel roles preserve the approved shades unchanged', () {
    expect(
      [
        ChromePilot.jewelStar,
        ChromePilot.selectedSkin,
        ChromePilot.controlGold,
        ChromePilot.onGoldAction,
        ChromePilot.headerGlint,
        ChromePilot.materializationGold,
        ChromePilot.materializationGlowDark,
        ChromePilot.materializationGlowLight,
      ].map((color) => color.toARGB32()).toList(),
      [
        0xffffc85b,
        0xffffcf78,
        0xffffbe58,
        0xff201300,
        0x22fff3c4,
        0xffffd77e,
        0xff75dfff,
        0xff3075b5,
      ],
    );
  });

  test(
    'approved release config enables UI but not experimental audio/haptics',
    () {
      final json =
          jsonDecode(File('config/approved-ui.json').readAsStringSync()) as Map;
      expect(json, {
        'PSYGAMES_UI_MOTION': true,
        'PSYGAMES_GOODS_MOTION': true,
        'PSYGAMES_REWARD_EFFECTS': true,
        'PSYGAMES_LIQUID_GLASS': true,
        'PSYGAMES_SFX_ENGINE': 'off',
        'PSYGAMES_EVENT_HAPTICS': false,
        // Кабинет преподавателя (coach/2, сервер применён 11.11.2026); на iOS вход только по почте (App Store 4.8).
        'PSY_COACH': true,
        'PSYGAMES_LANGUAGE_PILOT': true,
      });
      // Validate compiled constants too when invoked with the actual release file.
      if (const bool.fromEnvironment('VERIFY_APPROVED_UI_CONFIG')) {
        expect(uiMotionPilot, isTrue);
        expect(liquidGlassPilot, isTrue);
        expect(rewardEffectsPilot, isTrue);
        expect(gameSfxEngine, 'off');
        expect(languageLearningPilot, isTrue);
      }
    },
  );

  test(
    'both stores compile the same approved UI file with the real entrypoint',
    () {
      for (final platform in ['play', 'testflight']) {
        final workflow = File('../.github/workflows/flutter-$platform.yml')
            .readAsStringSync();
        final builds = workflow
            .split('\n')
            .where(
              (line) =>
                  RegExp(r'flutter build (ipa|appbundle|apk) ').hasMatch(line),
            );
        expect(builds.length, platform == 'play' ? 2 : 1);
        for (final line in builds) {
          expect(
            line,
            contains('--dart-define-from-file=config/approved-ui.json'),
          );
          expect(line, isNot(contains('design_integration_preview')));
          expect(
            line,
            contains(
              r'--dart-define-from-file="$RUNNER_TEMP/psygames-cloud.json"',
            ),
          );
        }
      }
    },
  );
}
