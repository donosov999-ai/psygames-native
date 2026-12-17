import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/mode_thumbs.dart';
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/games/goods_sort/model.dart';
import 'package:psygames_flutter/games/picture_pairs/screen.dart';
import 'package:psygames_flutter/games/semantic_sort/basket_field.dart';
import 'package:psygames_flutter/games/semantic_sort/screen.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    resetGameClock();
    gameWallMs = () => binding.clock.now().millisecondsSinceEpoch;
    GamePreset.clear();
    await L.load('en');
  });
  tearDown(() {
    GamePreset.clear();
    resetGameClock();
  });

  test('Aurora and Micro-relax use the NZT-48 visual defaults', () async {
    for (final profile in ['aurora', 'women']) {
      expect(
        shelfForProfile(profile),
        shelfForProfile('nzt48'),
        reason: 'один шкаф у всех профилей',
      );
      expect(
        profileThumbStyle(profile),
        profileThumbStyle('nzt48'),
        reason: 'один стиль превью у всех профилей',
      );
    }
    final data = jsonDecode(
      File('assets/pairs/themes.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final reference = PairsTheme.fromJson(data, 'nzt48');
    for (final profile in ['aurora', 'women']) {
      final theme = PairsTheme.fromJson(data, profile);
      expect(theme.sprites, reference.sprites);
      expect(theme.back, reference.back);
      expect(theme.icon, reference.icon);
    }
  });

  testWidgets('Corsi uses the same even 3x3 grid in Aurora and Micro-relax', (
    tester,
  ) async {
    for (final profile in ['aurora', 'women']) {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': profile,
      });
      final state = await SharedState.open();
      await tester.pumpWidget(MaterialApp(home: CorsiScreen(state: state)));
      await tester.pump();
      await tester.pump();
      expect(
        tester.widget<CorsiBoardView>(find.byType(CorsiBoardView)).layout,
        CorsiLayout.grid,
        reason: profile,
      );
      await tester.tap(find.text(L.t('start')));
      await tester.pump();
      final firstBlock = find.byKey(const Key('corsi-block-0'));
      for (var i = 0; i < 400; i++) {
        if (firstBlock.evaluate().isNotEmpty &&
            tester.widget<InkWell>(firstBlock).onTap != null) {
          break;
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      final centers = [
        for (var i = 0; i < 9; i++)
          tester.getCenter(find.byKey(Key('corsi-block-$i'))),
      ];
      expect(centers[0].dy, closeTo(centers[1].dy, .1), reason: profile);
      expect(centers[0].dx, closeTo(centers[3].dx, .1), reason: profile);
      expect(
        centers[1].dx - centers[0].dx,
        closeTo(centers[2].dx - centers[1].dx, .1),
        reason: profile,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('Semantic Sort opens baskets by default in both profiles', (
    tester,
  ) async {
    const vocab = <Map<String, String>>[
      {'en': 'soft', 'ru': 'мягкий', 'es': 'suave', 'cat': 'adjectives'},
      {'en': 'warm', 'ru': 'тёплый', 'es': 'cálido', 'cat': 'adjectives'},
      {'en': 'easy', 'ru': 'лёгкий', 'es': 'fácil', 'cat': 'adjectives'},
      {'en': 'bright', 'ru': 'яркий', 'es': 'brillante', 'cat': 'adjectives'},
      {'en': 'chair', 'ru': 'стул', 'es': 'silla', 'cat': 'home'},
      {'en': 'lamp', 'ru': 'лампа', 'es': 'lámpara', 'cat': 'home'},
      {'en': 'mirror', 'ru': 'зеркало', 'es': 'espejo', 'cat': 'home'},
      {'en': 'sofa', 'ru': 'диван', 'es': 'sofá', 'cat': 'home'},
    ];
    for (final profile in ['aurora', 'women']) {
      SharedPreferences.setMockInitialValues({
        'language': 'en',
        'psygames_active_profile': profile,
      });
      final state = await SharedState.open();
      await tester.pumpWidget(
        MaterialApp(
          home: SemanticSortScreen(
            state: state,
            random: () => .4,
            vocabOverride: vocab,
            distractorsOverride: const {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final start = find.byKey(const Key('semantic-start'));
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(find.byType(SemanticBasketField), findsOneWidget, reason: profile);
      expect(
        tester.widget<GameShell>(find.byType(GameShell)).auroraTransparentField,
        isTrue,
        reason: '$profile: поле использует общий фон Aurora',
      );
      expect(
        state.get(SharedState.gamePreferenceKey('semantic_sort_mode')),
        'baskets',
        reason: profile,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
