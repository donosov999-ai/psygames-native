import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/chrome_art.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/profile_picker.dart';
import 'package:psygames_flutter/shell/profiles.dart';

void main() {
  const output = String.fromEnvironment('PROFILE_PICKER_CAPTURE');
  if (output.isEmpty) {
    test('optional profile picker screenshots', () {}, skip: true);
    return;
  }
  testWidgets('capture actual Flutter widget before and after filters', (
    tester,
  ) async {
    final profiles = await tester.runAsync(() async {
      await L.load('ru');
      if (Platform.isMacOS) {
        final font = File('/System/Library/Fonts/Supplemental/Arial.ttf')
            .readAsBytesSync();
        await (FontLoader(
          'Profile QA',
        )..addFont(Future.value(font.buffer.asByteData()))).load();
        final emoji = File('/System/Library/Fonts/Apple Color Emoji.ttc')
            .readAsBytesSync();
        await (FontLoader(
          'Profile Emoji',
        )..addFont(Future.value(emoji.buffer.asByteData()))).load();
      }
      final icons = await rootBundle.load('fonts/MaterialIcons-Regular.otf');
      await (FontLoader('MaterialIcons')..addFont(Future.value(icons))).load();
      return Profiles.parse(
        await rootBundle.loadString('assets/profiles.json'),
      );
    });
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final key = GlobalKey();
    final theme = classicShellTheme(Brightness.light);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme.copyWith(
            textTheme: theme.textTheme.apply(
              fontFamily: 'Profile QA',
              fontFamilyFallback: const ['Profile Emoji'],
            ),
          ),
          home: ProfilePicker(
            profiles: profiles!,
            initial: 'free',
            onConfirm: (_) async {},
            onSkip: () async {},
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await precacheImage(ChromeArt.compactAction.image, key.currentContext!);
      for (final id in const ['all', 'kids', 'men', 'women']) {
        await precacheImage(
          AssetImage('assets/profile_picker/$id.webp'),
          key.currentContext!,
        );
      }
      for (final id in const [
        'picture_pairs',
        'cats',
        'find_differences',
        'word_pairs',
        'schulte_table',
        'scholars_mate',
        'memory_matrix',
        'math_sprint',
        'targets',
        'tower_london',
        'n_back',
      ]) {
        await precacheImage(
          AssetImage('assets/game_icons/$id.webp'),
          key.currentContext!,
        );
      }
    });
    await tester.pumpAndSettle();
    Future<void> shot(String name) => tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$output/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
    await shot('flutter-first-profile-all-final');
    await tester.tap(find.byKey(const ValueKey('profile-audience-men')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-age-adult')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('picker-info-free')));
    await tester.pumpAndSettle();
    await shot('flutter-first-profile-age-and-info-final');
    expect(tester.takeException(), isNull);
  });
}
