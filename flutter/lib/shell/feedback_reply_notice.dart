import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import 'feedback_installation.dart';
import 'feedback_personal.dart';
import 'l10n.dart';
import 'shared_state.dart';

typedef FeedbackReply = ({String bubble, DateTime at});

FeedbackReply? newestUnreadFeedbackReply(List<Map<String, Object?>> rows) {
  FeedbackReply? newest;
  for (final row in rows) {
    final id = row['id'];
    final at = DateTime.tryParse('${row['last_reply_at']}');
    if (row['unread'] != true || id is! String || at == null) continue;
    const kinds = [
      ('reply', 'dev_reply', 'dev_replied_at'),
      ('fix', 'fix_note', 'fixed_at'),
    ];
    for (final (kind, textKey, timeKey) in kinds) {
      final message = row[textKey];
      if (message is! String ||
          message.trim().isEmpty ||
          DateTime.tryParse('${row[timeKey]}') != at ||
          (kind == 'fix' && row['fixed_in_version'] == null)) {
        continue;
      }
      if (newest == null || at.isAfter(newest.at)) {
        newest = (bubble: '$id-$kind', at: at);
      }
    }
  }
  return newest;
}

/// Mounted only at the tab shell. No network or popup when a game/sheet covers
/// it, in the background, or in a build without the private reply backend.
class FeedbackReplyNotice extends StatefulWidget {
  const FeedbackReplyNotice({
    super.key,
    required this.state,
    required this.onOpen,
    this.enabled = feedbackAuthorBackendEnabled,
    this.load,
    this.pollEvery = const Duration(seconds: 45),
    this.bannerFor = const Duration(seconds: 8),
  });

  final SharedState state;
  final ValueChanged<String> onOpen;
  final bool enabled;
  final Future<PersonalFeedback> Function()? load;
  final Duration pollEvery;
  final Duration bannerFor;

  @override
  State<FeedbackReplyNotice> createState() => _FeedbackReplyNoticeState();
}

class _FeedbackReplyNoticeState extends State<FeedbackReplyNotice> {
  Timer? _poll, _collapse;
  late final AppLifecycleListener _lifecycle;
  var _epoch = 0;
  bool _current = false, _resumed = true, _loading = false, _expanded = false;
  FeedbackReply? _reply;
  final _shownHere = <String>{};

  bool get _eligible => widget.enabled && _current && _resumed;
  static const _shownKey = 'psygames_bugfix_reply_notice_installation_v1';

  @override
  void initState() {
    super.initState();
    _resumed = switch (WidgetsBinding.instance.lifecycleState) {
      null || AppLifecycleState.resumed => true,
      _ => false,
    };
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (!mounted) return;
        setState(() => _resumed = state == AppLifecycleState.resumed);
        _sync();
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) ?? true;
    if (current == _current) return;
    _current = current;
    _sync();
  }

  void _sync() {
    _poll?.cancel();
    _epoch++;
    _loading = false;
    if (!_eligible) {
      _collapse?.cancel();
      _expanded = false;
      _reply = null;
      return;
    }
    _poll = Timer.periodic(widget.pollEvery, (_) => unawaited(_refresh()));
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    if (!_eligible || _loading) return;
    final epoch = _epoch;
    _loading = true;
    PersonalFeedback result;
    try {
      // Only dialog rows are used here; installed-version filtering is handled
      // separately by "What's New".
      result =
          await (widget.load?.call() ??
              fetchPersonalFeedback(widget.state, '0.0.0'));
    } catch (_) {
      return;
    } finally {
      if (_epoch == epoch) _loading = false;
    }
    if (!mounted || !_eligible || _epoch != epoch) {
      return;
    }

    final next = newestUnreadFeedbackReply(result.dialog);
    if (_reply == next) return;
    _collapse?.cancel();
    final shown = <String>{};
    try {
      shown.addAll(
        (jsonDecode(widget.state.get(_shownKey) ?? '[]') as List)
            .whereType<String>(),
      );
    } catch (_) {
      /* A damaged local receipt must not break the dialog. */
    }
    final stamp = next == null
        ? null
        : '${next.bubble}:${next.at.toUtc().toIso8601String()}';
    final announce =
        stamp != null && !shown.contains(stamp) && _shownHere.add(stamp);
    setState(() {
      _reply = next;
      _expanded = announce;
    });
    if (announce) {
      shown.add(stamp);
      // Deduplicate banners only. This never updates the server read receipt.
      unawaited(
        widget.state
            .set(
              _shownKey,
              jsonEncode(
                shown.toList().reversed.take(60).toList().reversed.toList(),
              ),
            )
            .catchError((Object _) {}),
      );
      _collapse = Timer(widget.bannerFor, () {
        if (mounted) setState(() => _expanded = false);
      });
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _poll?.cancel();
    _collapse?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reply = _reply;
    if (!_eligible || reply == null) {
      return const SizedBox.shrink();
    }
    final label = L.t('feedbackNewReply');
    void open() => widget.onOpen(reply.bubble);
    if (!_expanded) {
      return Align(
        alignment: AlignmentDirectional.topEnd,
        child: IconButton.filledTonal(
          key: const ValueKey('feedback-unread'),
          tooltip: label,
          onPressed: open,
          icon: const Badge(child: Icon(Icons.chat_bubble_outline)),
        ),
      );
    }
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Material(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(14),
        elevation: 3,
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          key: const ValueKey('feedback-reply-banner'),
          leading: Icon(
            Icons.chat_bubble_outline,
            color: colors.onPrimaryContainer,
          ),
          title: Text(
            label,
            style: TextStyle(color: colors.onPrimaryContainer),
          ),
          subtitle: Text(L.t('feedbackTabDialog')),
          trailing: IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: () => setState(() => _expanded = false),
            icon: const Icon(Icons.close),
          ),
          onTap: open,
        ),
      ),
    );
  }
}
