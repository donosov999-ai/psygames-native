import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/mental_rotation/screen.dart';
import 'package:psygames_flutter/games/mental_rotation/words.dart';
import 'package:psygames_flutter/games/n_back/screen.dart';
import 'package:psygames_flutter/games/schulte/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/real_fonts.dart';

class _SilentVoice implements VoiceBackend {
  @override
  Future<bool> hasSystemVoice(String bcp47) async => false;

  @override
  Future<bool> playUrl(String url, double rate) async => false;

  @override
  Future<bool> speakSystem(String text, String bcp47, double rate) async =>
      false;

  @override
  Future<void> cancel() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final nBackData = jsonDecode(
    File('assets/l10n/n_back.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  setUpAll(() async {
    await loadRoboto();
    final icons = File(
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    await (FontLoader(
          'MaterialIcons',
        )..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync()))))
        .load();
  });

  testWidgets('capture shared mode screens across locales, themes and sizes', (
    tester,
  ) async {
    final dir = Platform.environment['MODE_PICKER_CAPTURE_DIR'];
    for (final locale in ['ru', 'en']) {
      await L.load(locale);
      await loadMentalRotationWords();
      for (final dark in [false, true]) {
        for (final size in [const Size(390, 844), const Size(360, 640)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          SharedPreferences.setMockInitialValues({
            '${SharedState.prefix}language': locale,
          });
          final state = await SharedState.open();
          final theme = appShellTheme(
            state,
            brightness: dark ? Brightness.dark : Brightness.light,
            templateOverride: UiTemplate.aurora,
          );
          final textScale = size.width == 360 ? 1.3 : 1.0;
          Future<void> mount(String game, Widget screen, String route) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: theme,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(textScale)),
                  child: child!,
                ),
                home: RepaintBoundary(
                  key: const Key('mode-picker-capture'),
                  child: AuroraGameScope(route: route, child: screen),
                ),
              ),
            );
            await tester.pump();
            await tester.pump();
            expect(find.byType(GameModeList), findsOneWidget, reason: game);
            expect(
              find.text(L.t('start')).hitTestable(),
              findsOneWidget,
              reason: '$game $locale $dark $size',
            );
            if (dir != null) {
              final boundary = tester.renderObject<RenderRepaintBoundary>(
                find.byKey(const Key('mode-picker-capture')),
              );
              await tester.runAsync(() async {
                final image = await boundary.toImage(pixelRatio: 1);
                final data = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                final name =
                    '$game-$locale-${dark ? 'dark' : 'light'}-'
                    '${size.width.toInt()}x${size.height.toInt()}.png';
                File('$dir/$name').writeAsBytesSync(data!.buffer.asUint8List());
                image.dispose();
              });
            }
            expect(
              tester.takeException(),
              isNull,
              reason: '$game $locale $dark $size',
            );
          }

          await mount(
            'n-back',
            NBackScreen(
              state: state,
              strings: NbStrings.fromJson(nBackData, locale),
              voice: VoiceLayer(
                backend: _SilentVoice(),
                soundOn: () => true,
                letters: const {},
              ),
            ),
            '/games/n-back',
          );
          await mount('schulte', SchulteScreen(state: state), '/games/schulte');
          await mount(
            'mental-rotation',
            MentalRotationScreen(state: state),
            '/games/mental-rotation',
          );
          await tester.ensureVisible(find.byKey(const Key('hub-mode-oblique')));
          await tester.pump();
          expect(tester.takeException(), isNull);
          if (dir != null) {
            final boundary = tester.renderObject<RenderRepaintBoundary>(
              find.byKey(const Key('mode-picker-capture')),
            );
            await tester.runAsync(() async {
              final image = await boundary.toImage(pixelRatio: 1);
              final data = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final name =
                  'mental-rotation-bottom-$locale-'
                  '${dark ? 'dark' : 'light'}-'
                  '${size.width.toInt()}x${size.height.toInt()}.png';
              File('$dir/$name').writeAsBytesSync(data!.buffer.asUint8List());
              image.dispose();
            });
          }
        }
      }
    }
  });
}
