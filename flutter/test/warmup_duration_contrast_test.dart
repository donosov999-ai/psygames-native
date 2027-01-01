import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/chrome_art.dart';
import 'package:psygames_flutter/shell/crystal_palette.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/gem_palette_material.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/warmup_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Решение Дениса 01.01.2027: «10 мин» и «15 мин» были тёмными на тёмной шапке зарядки.
/// Меряется нарисованный кадр: надпись против того, что под ней, у каждого профиля в обеих темах.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => WarmupUi.run = (_) async {});
  tearDown(() {
    WarmupUi.run = null;
    WarmupUi.picker.value = null;
  });

  Map<String, Object?> slot(String key, bool on) => {
    'key': key,
    'title': key,
    'on': on,
    'durs': on
        ? [
            for (final minutes in [5, 10, 15])
              {'value': minutes, 'label': '$minutes мин', 'selected': minutes == 5},
          ]
        : null,
    'steps': <String>[],
  };

  double ratio(Color a, Color b) {
    final (x, y) = (a.computeLuminance() + .05, b.computeLuminance() + .05);
    return x > y ? x / y : y / x;
  }

  final profiles = [for (final gem in CrystalPalette.selectableProfiles) gem.profileId];

  testWidgets('длина зарядки читается на шапке: ${profiles.length} профилей, обе темы', (t) async {
    expect(profiles, isNotEmpty);
    // Без камня шапка светлая и проба ничего не ловит: дефект виден на тёмной.
    await t.runAsync(GemPaletteEngine.initialize);
    // Настоящий шрифт: у пробного буквы вдвое шире, и плашка уезжает на светлый край камня.
    final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    await t.runAsync(() async {
      final roboto = FontLoader('Roboto');
      for (final weight in ['Regular', 'Bold', 'Black']) {
        final bytes = await File('$fonts/Roboto-$weight.ttf').readAsBytes();
        roboto.addFont(Future.value(bytes.buffer.asByteData()));
      }
      await roboto.load();
    });
    expect(GemPaletteEngine.available, isTrue);
    var darkHeaders = 0;
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final weak = <String>[];
    for (final crystal in ['0', '1']) {
      for (final profile in crystal == '0' ? profiles.take(1) : profiles) {
        for (final brightness in Brightness.values) {
          final at = '$profile · ${brightness.name} · камень $crystal';
          SharedPreferences.setMockInitialValues({
            'psygames_active_profile': profile!,
            crystalEnabledKey: crystal,
          });
          final state = await SharedState.open();
          WarmupUi.picker.value = {
            'slots': [slot('morning', true), slot('day', false)],
            'start': {'label': 'Начать', 'disabled': false},
          };
          // Шапка грузится до экрана: начатая внутри кадра загрузка в пробе не кончается.
          final crystals = CrystalPalette.read(state);
          final art = ChromeArt.header(
            brightness == Brightness.dark,
            paletteOverride: crystals.effective ? crystals : null,
          ).image;
          await t.runAsync(() async {
            final loaded = Completer<void>();
            art.resolve(ImageConfiguration.empty).addListener(
              ImageStreamListener((_, _) => loaded.complete(), onError: loaded.completeError),
            );
            await loaded.future.timeout(const Duration(seconds: 10));
          });
          final shot = GlobalKey();
          await t.pumpWidget(MaterialApp(
            key: ValueKey(at),
            theme: appShellTheme(state, brightness: brightness, templateOverride: UiTemplate.aurora),
            home: RepaintBoundary(key: shot, child: const WarmupPickerScreen()),
          ));
          final (bytes, width) = (await t.runAsync(() async {
            final image = await (shot.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
            final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
            final size = image.width;
            image.dispose();
            return (data!, size);
          }))!;
          Color pixel(Offset p) {
            final i = (p.dy.toInt() * width + p.dx.toInt()) * 4;
            return Color.fromARGB(255, bytes.getUint8(i), bytes.getUint8(i + 1), bytes.getUint8(i + 2));
          }

          for (final minutes in [10, 15]) {
            final chip = find.byKey(Key('warmup-durs-morning-$minutes'));
            final text = find.descendant(of: chip, matching: find.byType(Text));
            final ink = t.widget<Text>(text).style!.color!;
            final (box, word) = (t.getRect(chip), t.getRect(text));
            // Над и под надписью, внутри рамки: там только шапка.
            final under = [
              for (final y in [box.top + 5, box.bottom - 5])
                for (var x = word.left; x < word.right; x += 4) ratio(ink, pixel(Offset(x, y))),
            ]..sort();
            final ground = pixel(Offset(word.center.dx, box.top + 5)).computeLuminance();
            if (brightness == Brightness.light && ground < .2) darkHeaders++;
            // Середина, а не худшая точка: по камню идут тонкие светлые прожилки.
            final usual = under[under.length ~/ 2];
            if (usual < 4.5) weak.add('$at · $minutes мин: ${usual.toStringAsFixed(1)}');
          }
        }
      }
    }
    expect(weak, isEmpty);
    expect(darkHeaders, greaterThan(0), reason: 'проба пустая: тёмной шапки в светлой теме нет');
  });
}
