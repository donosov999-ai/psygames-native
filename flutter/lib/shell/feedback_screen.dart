import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'chrome_art.dart';
import 'crystal_palette.dart';
import 'feedback_report_metadata.dart';
import 'game_clock.dart' show GameHoldScope;
import 'gem_palette_presets.dart';
import 'ion_icon.dart';
import 'l10n.dart';
import 'screen_ui.dart';
import 'web_theme.dart';
import 'whats_new_model.dart';

/// ФОРМА ОТЗЫВА ПО МОДЕЛИ ВЕБА (задача c092cd47; правило 4e679f41).
///
/// Думает по-прежнему `FeedbackWidget` основной страницы — окно `#feedback`: отправка, очередь,
/// запись голоса, развилки «немая запись» и «обрывок», правила приватности. Сюда приходят готовые
/// строки, нажатия уходят действиями веба. Своё у оболочки два: снимок нативного экрана (страница
/// под ним устарела — [FeedbackHost.snap]) и окно отказа отправки (`alert` в WebView не виден).
/// Нативный чат занимает весь экран; транспорт, очередь и доступ к ответам остаются у веб-модели.
class FeedbackHost {
  FeedbackHost._();

  /// Окно основной страницы, не адрес (как `#switcher`).
  static const route = '#feedback';

  /// Корень приложения — кадр для снимка (`main.dart`, `MaterialApp.builder`).
  static final shotKey = GlobalKey();
  /// Версия, ради которой окно открылось само после обновления (`update_news.dart`); `null` — открыл человек.
  static String? freshVersion;

  static Future<Map<String, Object?>> Function() reportMetadata =
      loadFeedbackReportMetadata;

  /// Кадр того, что на экране сейчас, в PNG, в логических точках (как `scale: 1` у снимка
  /// страницы: для «где непонятно» хватает, и лишние мегабайты не льются). Нет корня — null.
  static Future<Uint8List?> snap() async {
    try {
      final box = shotKey.currentContext?.findRenderObject();
      if (box is! RenderRepaintBoundary) return null;
      final image = await box.toImage(pixelRatio: 1);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data?.buffer.asUint8List();
    } catch (_) {
      return null; // снимок — бонус, не блокер отправки
    }
  }

  /// Лист поверх всего, игра под ним стоит ([GameHoldScope]), как у паузы.
  static Route<void> sheetRoute() => PageRouteBuilder<void>(
    fullscreenDialog: true,
    transitionDuration: const Duration(milliseconds: 250),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (_, _, _) => const GameHoldScope(child: FeedbackScreen()),
    transitionsBuilder: (_, a, _, child) =>
        FadeTransition(opacity: a, child: child),
  );
}

typedef _M = Map<String, Object?>;
_M _map(Object? v) => v is Map ? Map<String, Object?>.from(v) : const {};
List<_M> _list(Object? v) =>
    v is List ? [for (final x in v) _map(x)] : const [];
String _s(Object? v) => v == null ? '' : '$v';
_M? _opt(Object? v) => v is Map ? Map<String, Object?>.from(v) : null;

const _red = Color(0xFFEF4444);
const _amber = Color(0xFFB45309);
const _green = Color(0xFF22C55E);
const _white = Color(0xFFFFFFFF);
// Потерянное вложение («спасибо»: запись/снимок не долетели) — один цвет на оба места.
const _lost = Color(0xFFE0574A);

class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  static final _diamond = CrystalPalette(
    enabled: true,
    recipe: extraGemPresets.firstWhere((preset) => preset.id == 'diamond'),
  );
  final _model = ScreenUi.model(FeedbackHost.route);
  final _field = TextEditingController();
  final _focus = FocusNode();
  final _repeatField = TextEditingController();
  final _repeatFocus = FocusNode();
  final _replyAnchor = GlobalKey();
  final _timeline = ScrollController();
  final _freshAnchor = GlobalKey();
  /// Модель заметок пишет версию с «v».
  late final String? _fresh = switch (FeedbackHost.freshVersion) { final v? => 'v$v', _ => null };
  bool _freshShown = false;

  /// После обновления внизу «Понятно»; форма ждёт за «Написать нам» — как в Chess & Go (Денис, 02.01.2027).
  late bool _writing = _fresh == null;
  List<_M> _news = const [];
  int? _knownTimelineSize;
  bool _loadingNews = false;
  String? _scrollToReply;
  int _repeatSeq = 0;

  /// Номер последней правки поля. Текст веба встаёт в поле, только когда модель ответила именно на
  /// неё (как у «Друзей»): иначе ответ на «a» затёр бы уже набранное «ab». Первая модель — черновик
  /// веба (текст не стирается при закрытии, только после отправки) — принимается целиком.
  int _seq = 0;
  bool _adopted = false;
  // Поле повторения — по тому же правилу: при первом открытии нативного State принимает сохранённый
  // черновик веба (иначе после закрытия/переоткрытия поле пустое, а веб отправил бы скрытый текст),
  // дальше — только ответы на свои правки.
  bool _repeatAdopted = false;
  String? _shownError;

  @override
  void initState() {
    super.initState();
    _model.addListener(_sync);
    _sync();
  }

  @override
  void dispose() {
    _model.removeListener(_sync);
    _timeline.dispose();
    _field.dispose();
    _focus.dispose();
    _repeatField.dispose();
    _repeatFocus.dispose();
    super.dispose();
  }

  void _act(String action, [List<Object?> args = const []]) =>
      ScreenUi.act(FeedbackHost.route, action, args);

  void _sync() {
    final m = _model.value;
    if (m == null || m['open'] != true) return;
    if (m['messenger'] == true && !_loadingNews) {
      _loadingNews = true;
      unawaited(_loadReleaseNews());
    }
    final form = _map(m['form']);
    if (form.isNotEmpty) {
      final text = _s(form['text']);
      final seq = form['textSeq'];
      if (!_adopted) {
        _adopted = true;
        if (seq is int) _seq = seq;
        _put(text);
      } else if (seq == _seq && _field.text != text) {
        _put(text);
      }
      final repeat = _opt(form['repeat']);
      if (repeat != null) {
        final repeatText = _s(repeat['text']);
        final repeatSeq = repeat['textSeq'];
        if (!_repeatAdopted) {
          _repeatAdopted = true;
          if (repeatSeq is int) _repeatSeq = repeatSeq;
          _putRepeat(repeatText);
        } else if (repeatSeq == _repeatSeq && _repeatField.text != repeatText) {
          _putRepeat(repeatText);
        }
      }
    }
    final error = m['error'];
    if (error is String && error != _shownError) {
      _shownError = error;
      WidgetsBinding.instance.addPostFrameCallback((_) => _alert(error));
    } else if (error == null) {
      _shownError = null;
    }
  }

  Future<void> _loadReleaseNews() async {
    try {
      final results = await Future.wait<Object>([
        _packageVersion(),
        WhatsNewData.load(),
      ]);
      if (!mounted) return;
      final notes = whatsNewModel(
        results[1] as _M,
        version: results[0] as String,
        primary: '',
      );
      final versions = (notes['recentVersions'] as List).toSet();
      final added = <Object?>{};
      setState(
        () => _news = [
          for (final entry in _list(notes['entries']))
            if (versions.contains(entry['version']) &&
                added.add(entry['version']))
              {...entry, 'timestamp': entry['date'], 'publicRelease': true},
        ],
      );
    } catch (_) {
      // The bundled archive is optional here; composing and reading remain available.
    }
  }

  Future<String> _packageVersion() async =>
      (await PackageInfo.fromPlatform()).version;

  void _put(String text) => _field.value = TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: text.length),
  );

  void _putRepeat(String text) => _repeatField.value = TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: text.length),
  );

  /// Отказ отправки: у веба это `alert` — окно с «ОК"; текст в поле остаётся.
  Future<void> _alert(String text) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        key: const ValueKey('feedback-error'),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(),
            child: Text(MaterialLocalizations.of(c).okButtonLabel),
          ),
        ],
      ),
    );
    _act('clearError');
  }

  void _close() {
    _act('close');
    Navigator.of(context).maybePop();
  }

  void _focusReply(String key) {
    if (_scrollToReply == key) return;
    _scrollToReply = key;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final anchor = _replyAnchor.currentContext;
      if (!mounted || anchor == null || _scrollToReply != key) return;
      await Scrollable.ensureVisible(anchor, alignment: 0.12);
      if (!mounted ||
          !anchor.mounted ||
          _scrollToReply != key ||
          ModalRoute.isCurrentOf(context) == false) {
        return;
      }
      final box = anchor.findRenderObject();
      final viewport = Scrollable.maybeOf(anchor)?.context.findRenderObject();
      if (box is! RenderBox ||
          viewport is! RenderBox ||
          !box.hasSize ||
          !viewport.hasSize) {
        return;
      }
      final top = viewport.globalToLocal(box.localToGlobal(Offset.zero)).dy;
      // The reply itself must actually be on screen; opening the sheet or
      // switching tabs alone is not a read receipt.
      if (top < -1 || top >= viewport.size.height - 16) return;
      _act('replyVisible', [key]);
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) _act('close');
    },
    child: Scaffold(
      backgroundColor: WebTheme.of(context).surface,
      resizeToAvoidBottomInset: true,
      body: Material(
        color: WebTheme.of(context).surface,
        child: SafeArea(
          bottom: false,
          child: ValueListenableBuilder<_M?>(
            valueListenable: _model,
            builder: (context, m, _) {
              if (m == null || m['open'] != true) {
                return const Center(
                  key: ValueKey('feedback-screen-loading'),
                  child: CircularProgressIndicator(),
                );
              }
              if (m['messenger'] == true) return _messenger(context, m);
              return LayoutBuilder(
                builder: (context, box) => Align(
                  alignment: Alignment.bottomCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: box.maxHeight * 0.88,
                    ),
                    child: _sheet(context, m),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ),
  );

  Widget _messenger(BuildContext context, _M m) {
    final web = WebTheme.of(context);
    final dialog = _map(m['dialog']);
    final form = _map(m['form']);
    final footer = _map(m['footer']);
    final shot = _map(form['shot']);
    final shotAttached = shot['available'] == true && shot['on'] == true;
    final primary = cssColor(
      m['primary'],
      Theme.of(context).colorScheme.primary,
    );
    final entries = <_M>[..._list(dialog['bubbles']), ..._news];
    DateTime timestamp(_M e) =>
        DateTime.tryParse(_s(e['timestamp'])) ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    // Take stored timestamps rather than localized presentation strings. Tie-break
    // using the original sequence so equal report and reply timestamps stay ordered.
    final ordered = entries.indexed.toList()
      ..sort((a, b) {
        final cmp = timestamp(a.$2).compareTo(timestamp(b.$2));
        return cmp != 0 ? cmp : a.$1.compareTo(b.$1);
      });
    final target = dialog['focus'];
    final settled = dialog['loading'] != true;
    if (target is String) {
      _focusReply(target);
    } else {
      _scrollToReply = null;
    }
    if (settled && _knownTimelineSize != entries.length) {
      final first = _knownTimelineSize == null;
      _knownTimelineSize = entries.length;
      if (_fresh != null && !_freshShown) {
        // Новость наверх; пока карточки нет (архив ещё читается), лента не прыгает в конец.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final card = _freshAnchor.currentContext;
          if (!mounted || card == null) return;
          _freshShown = true;
          Scrollable.ensureVisible(card);
        });
      } else if (target == null &&
          (first ||
              (_timeline.hasClients && _timeline.position.extentAfter < 72))) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scrollToReply == null && _timeline.hasClients) {
            _timeline.jumpTo(_timeline.position.maxScrollExtent);
          }
        });
      }
    }
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, box) => Column(
          key: const ValueKey('feedback-messenger'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _messengerHeader(context, m),
            Expanded(
              child: SingleChildScrollView(
                key: const ValueKey('feedback-scroll'),
                controller: _timeline,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    if (dialog['loading'] == true)
                      const Center(
                        child: LinearProgressIndicator(minHeight: 2),
                      ),
                    if (dialog['empty'] case final String text)
                      Text(
                        text,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: web.textSecondary),
                      ),
                    for (final (_, item) in ordered)
                      if (item['publicRelease'] == true)
                        KeyedSubtree(
                          key: item['version'] == _fresh ? _freshAnchor : null,
                          child: _releaseCard(web, item, _s(m['newsLabel'])),
                        )
                      else
                        _bubble(web, item, dialog, primary),
                    if (_opt(m['thanks']) case final th?)
                      _thanks(web, th, compact: true),
                  ],
                ),
              ),
            ),
            if (form.isNotEmpty)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: box.maxHeight * .61),
                child: SingleChildScrollView(
                  key: const ValueKey('feedback-composer'),
                  child: !_writing ? _gotIt(primary) : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ExpansionTile(
                        key: const ValueKey('feedback-report-details'),
                        maintainState: true,
                        title: Text(_s(m['details'])),
                        leading: Icon(
                          shotAttached
                              ? Icons.check_circle_outline
                              : Icons.attach_file,
                        ),
                        subtitle:
                            shotAttached &&
                                _s(m['shotAttachedLabel']).isNotEmpty
                            ? Text(
                                _s(m['shotAttachedLabel']),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              )
                            : null,
                        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                        childrenPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                        ),
                        children: _form(web, form, composer: false),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 3, 12, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: _form(
                            web,
                            form,
                            compact: true,
                            details: false,
                          ),
                        ),
                      ),
                      if (footer.isNotEmpty)
                        _footer(
                          context,
                          web,
                          footer,
                          compact: true,
                          primary: primary,
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static Color _inkOn(Color fill) =>
      ThemeData.estimateBrightnessForColor(fill) == Brightness.dark
      ? _white
      : const Color(0xFF17131D);

  /// Второй выход, под большим пальцем: «Закрыть» в шапке замечают не все.
  Widget _gotIt(Color primary) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          key: const ValueKey('feedback-got-it'),
          style: FilledButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: _inkOn(primary),
            minimumSize: const Size(0, 52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: _close,
          child: Text(
            L.t('btn_got_it'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ),
        TextButton(
          key: const ValueKey('feedback-write-us'),
          style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: () => setState(() => _writing = true),
          child: Text(L.t('feedbackWriteUs'), textAlign: TextAlign.center),
        ),
      ],
    ),
  );

  Widget _messengerHeader(BuildContext context, _M m) {
    final ink = _diamond.foreground;
    return Container(
      key: const ValueKey('feedback-crystal-header'),
      margin: const EdgeInsets.fromLTRB(8, 2, 8, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        image: ChromeArt.header(false, paletteOverride: _diamond),
      ),
      child: Row(
        children: [
          Icon(Icons.chat_bubble_outline, color: ink),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _s(m['title']),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: ink,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 8),
          _closePill(context, _s(m['close']), ink),
        ],
      ),
    );
  }

  /// Выход словом на тёмной плашке: тонкий крестик терялся на бликах шапки
  /// (Денис, 24.12.2026). Высота постоянная, длинное слово и крупный текст
  /// ужимаются внутри и не вытесняют заголовок.
  Widget _closePill(BuildContext context, String label, Color ink) {
    final width = MediaQuery.sizeOf(context).width;
    // Очень крупный текст на узком экране: остаётся крестик на той же плашке,
    // чтобы заголовок не обрезался. Слово при этом слышит экранный диктор.
    final iconOnly = width / MediaQuery.textScalerOf(context).scale(1) < 240;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width * 0.42),
      child: FilledButton(
        key: const ValueKey('feedback-close'),
        onPressed: _close,
        style: FilledButton.styleFrom(
          backgroundColor: ink,
          foregroundColor: Colors.white,
          // Плашка 40 не задевает рамку; зона нажатия 48, как у прежней
          // кнопки, поэтому шапка не меняется ни на пиксель.
          minimumSize: const Size(48, 40),
          maximumSize: const Size.fromHeight(40),
          tapTargetSize: MaterialTapTargetSize.padded,
          visualDensity: VisualDensity.standard,
          padding: EdgeInsets.symmetric(horizontal: iconOnly ? 0 : 14),
          shape: const StadiumBorder(),
        ),
        child: iconOnly
            ? Icon(Icons.close, size: 26, semanticLabel: label)
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.close, size: 20),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _releaseCard(WebColors web, _M entry, String label) => Material(
    key: ValueKey('feedback-release-${entry['version']}'),
    color: web.background,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: web.border),
    ),
    child: ExpansionTile(
      initiallyExpanded: entry['version'] == _fresh,
      shape: const Border(), // иначе черта раскрытой плитки торчит за скруглённые углы карточки
      leading: Icon(Icons.campaign_outlined, color: web.textSecondary),
      title: Text(
        '$label · ${entry['version']}',
        style: TextStyle(color: web.text, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        _s(entry['date']),
        style: TextStyle(color: web.textSecondary),
      ),
      childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in (entry['items'] as List? ?? const []))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text('• $item', style: TextStyle(color: web.text)),
          ),
      ],
    ),
  );

  Widget _sheet(BuildContext context, _M m) {
    final dialog = _opt(m['dialog']);
    final target = dialog?['focus'];
    if (target is String) {
      _focusReply(target);
    } else {
      _scrollToReply = null;
    }
    final web = WebTheme.of(context);
    final primary = cssColor(
      m['primary'],
      Theme.of(context).colorScheme.primary,
    );
    final footer = _opt(m['footer']);
    return Container(
      key: const ValueKey('feedback-sheet'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: web.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              key: const ValueKey('feedback-scroll'),
              padding: const EdgeInsets.all(20),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(web, m),
                  _tabs(web, m, primary),
                  if (dialog != null) _dialog(web, dialog, primary),
                  if (_opt(m['thanks']) case final th?) _thanks(web, th),
                  if (_opt(m['form']) case final f?) ..._form(web, f),
                ],
              ),
            ),
          ),
          if (footer != null) _footer(context, web, footer),
        ],
      ),
    );
  }

  Widget _header(WebColors web, _M m) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Expanded(
          child: Text(
            _s(m['title']),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: web.text,
            ),
          ),
        ),
        Semantics(
          button: true,
          label: _s(m['close']),
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey('feedback-close'),
            behavior: HitTestBehavior.opaque,
            onTap: _close,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: IonIcon(
                'close-circle',
                size: 28,
                color: web.textSecondary,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _tabs(WebColors web, _M m, Color primary) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      spacing: 8,
      children: [
        for (final tab in _list(m['tabs']))
          Expanded(
            child: Semantics(
              button: true,
              selected: tab['id'] == m['tab'],
              child: GestureDetector(
                key: ValueKey('feedback-tab-${tab['id']}'),
                onTap: () => _act('tab', [tab['id']]),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: tab['id'] == m['tab'] ? primary : Colors.transparent,
                    border: Border.all(
                      color: tab['id'] == m['tab'] ? primary : web.border,
                    ),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    _s(tab['label']),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: tab['id'] == m['tab'] ? _white : web.text,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _dialog(WebColors web, _M d, Color primary) {
    Widget center(String text, {double? height}) => Padding(
      padding: const EdgeInsets.all(16),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(color: web.textSecondary, height: height),
      ),
    );
    return Padding(
      key: const ValueKey('feedback-dialog'),
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (d['loading'] == true) center('…'),
          if (d['empty'] != null) center(_s(d['empty']), height: 20 / 14),
          for (final b in _list(d['bubbles']))
            _bubble(web, b, d, primary, legacy: true),
          Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Semantics(
                button: true,
                child: GestureDetector(
                  key: const ValueKey('feedback-dialog-write'),
                  onTap: () => _act('tab', ['form']),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      border: Border.all(color: primary),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 6,
                      children: [
                        IonIcon('create-outline', size: 16, color: primary),
                        Text(
                          _s(d['write']),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubble(
    WebColors web,
    _M message,
    _M dialog,
    Color primary, {
    bool legacy = false,
  }) {
    final me = message['me'] == true;
    final unread = message['unread'] == true;
    final alignment = me
        ? AlignmentDirectional.centerEnd
        : AlignmentDirectional.centerStart;
    final meta = [
      if (_s(message['at']).isNotEmpty) _s(message['at']),
      if (_s(message['state']).isNotEmpty) _s(message['state']),
    ].join(' · ');
    return Align(
      key: dialog['focus'] != null && message['key'] == dialog['focus']
          ? _replyAnchor
          : null,
      alignment: alignment,
      child: FractionallySizedBox(
        widthFactor: .86,
        child: Align(
          alignment: alignment,
          child: Container(
            key: ValueKey('feedback-bubble-${message['key']}'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: me && legacy
                  ? primary
                  : me || unread
                  ? Color.alphaBlend(primary.withValues(alpha: .1), web.card)
                  : web.card,
              border: Border.all(color: unread ? primary : web.border),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                if (message['sender'] case final String sender)
                  Text(
                    sender,
                    style: TextStyle(
                      color: web.text,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                if (dialog['unreadLabel'] case final String label when unread)
                  Text(
                    label,
                    style: TextStyle(
                      color: web.text,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                if (message['fixed'] case final String fixed)
                  Text(
                    fixed,
                    style: TextStyle(
                      color: web.text,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                Text(
                  _s(message['text']),
                  style: TextStyle(
                    fontSize: 14,
                    color: me && legacy ? _white : web.text,
                  ),
                ),
                if (meta.isNotEmpty)
                  Text(
                    meta,
                    style: TextStyle(
                      fontSize: 11,
                      color: me && legacy
                          ? const Color(0xB3FFFFFF)
                          : web.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _thanks(WebColors web, _M th, {bool compact = false}) {
    Widget line(String text, Color color) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
    return Padding(
      key: const ValueKey('feedback-thanks'),
      padding: EdgeInsets.symmetric(vertical: compact ? 4 : 30),
      child: Column(
        spacing: 10,
        children: [
          if (!compact)
            Text(_s(th['icon']), style: const TextStyle(fontSize: 44)),
          Text(
            _s(th['title']),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: web.text,
            ),
          ),
          if (th['audioSent'] != null)
            line(_s(th['audioSent']), web.textSecondary),
          if (th['audioLost'] != null) line(_s(th['audioLost']), _lost),
          if (th['shotSent'] != null)
            line(_s(th['shotSent']), web.textSecondary),
          if (th['shotLost'] != null) line(_s(th['shotLost']), _lost),
        ],
      ),
    );
  }

  /// Строка-кнопка с рамкой (`styles.shotRow` веба): запись, прослушивание, снимок.
  Widget _row(
    WebColors web, {
    required String key,
    required Widget icon,
    required String label,
    required VoidCallback? onTap,
    Color? border,
    Widget? trailing,
    String? semantics,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Semantics(
      button: true,
      enabled: onTap != null,
      label: semantics,
      child: GestureDetector(
        key: ValueKey(key),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          // 13 по вертикали: у веба значок — строка шрифта (~22), а не 20, и строка выходит 48 (замер пар 07.10).
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          decoration: BoxDecoration(
            border: Border.all(color: border ?? web.border),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            spacing: 10,
            children: [
              icon,
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 13, color: web.text),
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    ),
  );

  List<Widget> _form(
    WebColors web,
    _M f, {
    bool composer = true,
    bool details = true,
    bool compact = false,
  }) {
    final on = _map(f['kindOn']);
    final onBg = cssColor(on['bg'], _red);
    final onFg = cssColor(on['fg'], _white);
    final voice = _opt(f['voice']);
    final shot = _opt(f['shot']);
    return [
      if (details) ...[
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            _s(f['ctx']),
            key: const ValueKey('feedback-ctx'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: web.textSecondary,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            _s(f['hint']),
            style: TextStyle(
              fontSize: 12,
              height: 17 / 12,
              color: web.textSecondary,
            ),
          ),
        ),
      ],
      if (composer) ...[
        Padding(
          padding: EdgeInsets.only(bottom: compact ? 6 : 12),
          child: Row(
            spacing: 8,
            children: [
              for (final k in _list(f['kinds']))
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: k['on'] == true,
                    child: GestureDetector(
                      key: ValueKey('feedback-kind-${k['key']}'),
                      onTap: () => _act('kind', [k['key']]),
                      child: Container(
                        constraints: BoxConstraints(
                          minHeight: compact ? 44 : 48,
                        ),
                        padding: EdgeInsets.symmetric(
                          vertical: compact ? 5 : 10,
                          horizontal: compact ? 3 : 0,
                        ),
                        decoration: BoxDecoration(
                          color: k['on'] == true ? onBg : web.card,
                          border: Border.all(
                            color: k['on'] == true ? onBg : web.border,
                            width: 1.5,
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          spacing: 5,
                          children: [
                            if (!compact)
                              Text(
                                _s(k['emoji']),
                                style: const TextStyle(fontSize: 15),
                              ),
                            Flexible(
                              child: Text(
                                _s(k['label']),
                                maxLines: compact ? 2 : 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: k['on'] == true ? onFg : web.text,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        // Рамка и фон — на обёртке с `minHeight: 110` веба: у самого поля рамка рисуется по строкам
        // текста, и под ней оставалась пустота (пара кадров 07.10). Тап по пустому месту — курсор в поле.
        Padding(
          padding: EdgeInsets.only(bottom: compact ? 2 : 12),
          child: GestureDetector(
            onTap: _focus.requestFocus,
            child: Container(
              key: const ValueKey('feedback-text-box'),
              constraints: BoxConstraints(minHeight: compact ? 44 : 110),
              alignment: Alignment.topLeft,
              decoration: BoxDecoration(
                color: web.card,
                border: Border.all(color: web.border),
                borderRadius: BorderRadius.circular(12),
              ),
              child: TextField(
                key: const ValueKey('feedback-text'),
                controller: _field,
                focusNode: _focus,
                autofocus: !compact,
                minLines: 1,
                maxLines: compact ? 3 : null,
                keyboardType: TextInputType.multiline,
                textAlignVertical: TextAlignVertical.top,
                onChanged: (v) => _act('text', [v, ++_seq]),
                // Высота строки и разрядка — веба (`normal` браузера ≈ 1,2), а не `bodyLarge` M3 (1,5 и 0,5).
                style: TextStyle(
                  fontSize: 15,
                  height: 18 / 15,
                  letterSpacing: 0,
                  color: web.text,
                ),
                decoration: InputDecoration(
                  hintText: _s(f['placeholder']),
                  hintStyle: TextStyle(
                    fontSize: 15,
                    height: 18 / 15,
                    letterSpacing: 0,
                    color: web.textSecondary,
                  ),
                  hintMaxLines: compact ? 1 : 4,
                  isDense: true,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.all(12),
                ),
              ),
            ),
          ),
        ),
      ],
      if (details) ...[
        if (_opt(f['repeat']) case final repeat?) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              _s(repeat['label']),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: web.text,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              decoration: BoxDecoration(
                color: web.card,
                border: Border.all(color: web.border),
                borderRadius: BorderRadius.circular(12),
              ),
              child: TextField(
                key: const ValueKey('feedback-repeat'),
                controller: _repeatField,
                focusNode: _repeatFocus,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                onChanged: (v) => _act('repeat', [v, ++_repeatSeq]),
                style: TextStyle(
                  fontSize: 15,
                  height: 18 / 15,
                  color: web.text,
                ),
                decoration: InputDecoration(
                  hintText: _s(repeat['placeholder']),
                  hintStyle: TextStyle(fontSize: 15, color: web.textSecondary),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.all(12),
                ),
              ),
            ),
          ),
        ],
        if (voice != null) _voice(web, voice),
        if (shot != null)
          _row(
            web,
            key: 'feedback-shot',
            icon: IonIcon(
              shot['on'] == true ? 'checkbox' : 'square-outline',
              size: 20,
              color: shot['on'] == true ? _green : web.textSecondary,
            ),
            label:
                shot['available'] == false && _s(shot['unavailable']).isNotEmpty
                ? _s(shot['unavailable'])
                : _s(shot['label']),
            onTap: shot['available'] == false ? null : () => _act('attach'),
          ),
      ],
    ];
  }

  Widget _voice(WebColors web, _M v) {
    final b = _map(v['button']);
    final level = _opt(v['level']);
    final levelText = _opt(v['levelText']);
    final play = _opt(v['play']);
    Widget note(Object? text, Color color, {bool bold = false, String? key}) =>
        Text(
          _s(text),
          key: key == null ? null : ValueKey(key),
          style: TextStyle(
            fontSize: 12,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            color: color,
          ),
        );
    return Column(
      key: const ValueKey('feedback-voice'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        _row(
          web,
          key: 'feedback-record',
          semantics: _s(b['a11y']),
          border: b['border'] == null
              ? null
              : cssColor(b['border'], web.border),
          icon: IonIcon(
            _s(b['icon']),
            size: 20,
            color: cssColor(b['iconColor'], web.textSecondary),
          ),
          label: _s(b['label']),
          onTap: () => _act('record'),
          trailing: b['drop'] == true
              ? GestureDetector(
                  key: const ValueKey('feedback-drop'),
                  onTap: () => _act('drop'),
                  child: IonIcon(
                    'close-circle-outline',
                    size: 19,
                    color: web.textSecondary,
                  ),
                )
              : null,
        ),
        if (level != null)
          Semantics(
            label: _s(level['a11y']),
            child: Container(
              key: const ValueKey('feedback-level'),
              height: 10,
              margin: const EdgeInsets.only(bottom: 2),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: web.card,
                border: Border.all(color: web.border),
                borderRadius: BorderRadius.circular(5),
              ),
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: ((level['frac'] as num?) ?? 0).toDouble().clamp(
                  0.0,
                  1.0,
                ),
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: cssColor(level['color'], _amber),
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
            ),
          ),
        if (v['nativeRec'] != null)
          note(v['nativeRec'], web.textSecondary, bold: true),
        if (levelText != null)
          note(
            levelText['text'],
            cssColor(levelText['color'], _amber),
            bold: true,
            key: 'feedback-level-text',
          ),
        if (v['ceiling'] != null) note(v['ceiling'], _amber, bold: true),
        if (play != null)
          _row(
            web,
            key: 'feedback-play',
            semantics: _s(play['label']),
            icon: IonIcon(
              play['playing'] == true ? 'pause-circle' : 'play-circle',
              size: 20,
              color: web.textSecondary,
            ),
            label: _s(play['label']),
            onTap: () => _act('play'),
          ),
        if (v['denied'] != null) note(v['denied'], web.textSecondary),
        if (v['silent'] != null)
          note(v['silent'], _amber, bold: true, key: 'feedback-silent'),
        if (v['check'] != null) note(v['check'], web.textSecondary),
      ],
    );
  }

  Widget _footer(
    BuildContext context,
    WebColors web,
    _M f, {
    bool compact = false,
    Color primary = _red,
  }) {
    final sending = f['sending'] == true;
    final sendInk = _inkOn(primary);
    const spinner = SizedBox.square(
      dimension: 20,
      child: CircularProgressIndicator(strokeWidth: 2.5, color: _white),
    );
    Widget body;
    if (f['mode'] == 'choice') {
      final keep = _map(f['keep']);
      final go = _map(f['go']);
      Widget btn(
        String key,
        Widget child,
        Color border,
        Color bg,
        VoidCallback? onTap,
      ) => Expanded(
        child: Semantics(
          button: true,
          child: GestureDetector(
            key: ValueKey(key),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              decoration: BoxDecoration(
                color: bg,
                border: Border.all(color: border, width: 1.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: child,
            ),
          ),
        ),
      );
      Text label(Object? text, Color color) => Text(
        _s(text),
        maxLines: 2,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 12.5,
          color: color,
        ),
      );
      body = Container(
        key: const ValueKey('feedback-choice'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: web.card,
          border: Border.all(color: _amber, width: 1.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Text(
              _s(f['title']),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: _amber,
              ),
            ),
            Text(
              _s(f['body']),
              style: TextStyle(
                fontSize: 12.5,
                height: 17 / 12.5,
                color: web.text,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(
                spacing: 8,
                children: [
                  btn(
                    'feedback-keep',
                    label(keep['label'], web.text),
                    web.border,
                    web.surface,
                    () {
                      if (keep['action'] == 'focus') {
                        _focus.requestFocus();
                      } else {
                        _act(_s(keep['action']));
                      }
                    },
                  ),
                  btn(
                    'feedback-go',
                    sending ? spinner : label(go['label'], _white),
                    _amber,
                    _amber,
                    sending
                        ? null
                        : () => _act(_s(go['action']), [_field.text]),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    } else {
      final enabled = f['enabled'] == true && !sending;
      body = Semantics(
        button: true,
        enabled: enabled,
        child: GestureDetector(
          key: const ValueKey('feedback-send'),
          // 🔴 Текст поля — вместе с «Отправить» (задача 8a54415a): на iPhone до веба доходила только первая
          // правка, и уходило «I». Веб берёт самый полный из своего состояния и этого текста.
          onTap: enabled ? () => _act('send', [_field.text]) : null,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: EdgeInsets.symmetric(vertical: compact ? 8 : 15),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: f['enabled'] == true ? primary : web.border,
              borderRadius: BorderRadius.circular(12),
            ),
            child: sending
                ? spinner
                : Text(
                    _s(f['label']),
                    style: TextStyle(
                      color: enabled ? sendInk : web.textSecondary,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      height: 19 / 16,
                    ),
                  ),
          ),
        ),
      );
    }
    return Container(
      key: const ValueKey('feedback-footer'),
      padding: compact
          ? const EdgeInsets.fromLTRB(12, 4, 12, 6)
          : EdgeInsets.fromLTRB(
              20,
              10,
              20,
              16 +
                  MediaQuery.viewPaddingOf(context).bottom *
                      (MediaQuery.viewInsetsOf(context).bottom > 0 ? 0 : 1),
            ),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: web.border, width: 0.5)),
      ),
      // 🔴 Отзыв 0824bc32 (задача 2437d60a): отправка идёт 5–10 с, а видно было только
      // крутилку на кнопке — «кажется зависшей». Пока идёт отправка, под кнопкой — полоса
      // хода, счётчик секунд и (после 3 с) пояснение, что это нормально.
      child: sending
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                body,
                _SendingProgress(color: _amber, text: web.textSecondary),
              ],
            )
          : body,
    );
  }
}

/// Ход отправки отзыва: полоса, «Отправляем… N с», а с 3-й секунды — пояснение.
/// Живёт ровно столько, сколько идёт отправка (виджет снимается вместе с флагом).
class _SendingProgress extends StatefulWidget {
  const _SendingProgress({required this.color, required this.text});
  final Color color;
  final Color text;
  @override
  State<_SendingProgress> createState() => _SendingProgressState();
}

class _SendingProgressState extends State<_SendingProgress> {
  int _sec = 0;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _sec++);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('feedback-sending-progress'),
    padding: const EdgeInsets.only(top: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            minHeight: 4,
            color: widget.color,
            backgroundColor: widget.color.withValues(alpha: .18),
          ),
        ),
        Text(
          L.t('feedbackSendingProgress').replaceAll('{n}', '$_sec'),
          key: const ValueKey('feedback-sending-seconds'),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: widget.text,
          ),
        ),
        if (_sec >= 3)
          Text(
            L.t('feedbackSendingSlow'),
            key: const ValueKey('feedback-sending-slow'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, height: 16 / 12, color: widget.text),
          ),
      ],
    ),
  );
}
