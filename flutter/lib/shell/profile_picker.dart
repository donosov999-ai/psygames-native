import 'package:flutter/material.dart';

import 'aurora_glass.dart';
import 'chrome_art.dart';
import 'game_pet.dart';
import 'screen_ui.dart' show cssColor;
import 'l10n.dart';
import 'main_tab_backdrop.dart';
import 'profile_picker_model.dart';
import 'profiles.dart';
import 'shared_state.dart';
import 'web_theme.dart';

class ProfilePicker extends StatefulWidget {
  const ProfilePicker({
    super.key,
    required this.profiles,
    required this.initial,
    required this.onConfirm,
    this.onSkip,
    this.state,
    this.origin,
  });
  final Profiles profiles;
  final String initial;
  final Future<void> Function(String) onConfirm;
  final Future<void> Function()? onSkip;
  final SharedState? state;
  final String? origin;

  @override
  State<ProfilePicker> createState() => _ProfilePickerState();
}

class _ProfilePickerState extends State<ProfilePicker> {
  static const _profileIcons = <String, String>{
    'free': 'picture_pairs',
    'preschool': 'kids_sort',
    'kids': 'cats',
    'women': 'find_differences',
    'polyglot': 'word_pairs',
    'vasilyeva': 'schulte_table',
    'chess': 'scholars_mate',
    'seniors': 'memory_matrix',
    'students': 'math_sprint',
    'drivers': 'targets',
    'execs': 'tower_london',
    'nzt48': 'n_back',
  };
  ProfileAudience _audience = ProfileAudience.all;
  ProfileAge _age = ProfileAge.any;
  late String _selected = widget.initial;
  String? _details;
  bool _busy = false;
  bool _error = false;

  Future<void> _submit(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      await action();
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _audienceLabel(ProfileAudience a) => switch (a) {
    ProfileAudience.all => L.t('profilePickerAll'),
    ProfileAudience.kids => L.t('profilePickerChildren'),
    ProfileAudience.men => L.t('profilePickerMen'),
    ProfileAudience.women => L.t('profilePickerWomen'),
  };

  /// Numeric bounds are non-overlapping and remain readable in two rows at
  /// large system text sizes rather than pushing cards off-screen.
  String _ageLabel(ProfileAge a) => switch (a) {
    ProfileAge.any => L.t('profilePickerAll'),
    ProfileAge.child => L.t('profilePickerAgeChild'),
    ProfileAge.teen => '13–19',
    ProfileAge.adult => '20–50',
    ProfileAge.older => '51+',
  };

  String _description(Profile p) => switch (p.id) {
    'free' || 'women' => widget.profiles.desc(p.id),
    _ =>
      '${widget.profiles.desc(p.id)}. ${L.t('profilePickerSharedDescription')}',
  };

  @override
  Widget build(BuildContext context) {
    final web = WebTheme.of(context);
    final accent = ChromeArt.selection(context);
    final visible = matchingProfiles(widget.profiles, _audience, _age);
    final selected = visible.any((p) => p.id == _selected);
    final scaffold = Scaffold(
      backgroundColor: MainTabBackdrop.surfaceOf(context),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    children: [
                      Row(
                        children: [
                          if (widget.onSkip == null)
                            IconButton(
                              icon: const BackButtonIcon(),
                              tooltip: L.t('back'),
                              onPressed: _busy
                                  ? null
                                  : () => Navigator.of(context).maybePop(),
                            ),
                          Expanded(
                            child: Text(
                              L.t('profilePickerTitle'),
                              style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          if (widget.state case final state?)
                            if (widget.origin case final origin?)
                              GamePet(
                                state: state,
                                origin: origin,
                                size: 48,
                                focusFace: true,
                                framelessFace: true,
                              ),
                        ],
                      ),
                      Text(
                        L.t('profilePickerLibrary'),
                        style: TextStyle(
                          color: web.textSecondary,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _caption(L.t('profilePickerAudience')),
                      LayoutBuilder(
                        builder: (context, box) {
                          final cols =
                              MediaQuery.textScalerOf(context).scale(13) > 18 ||
                                  box.maxWidth < 294
                              ? 2
                              : 4;
                          final width = (box.maxWidth - (cols - 1) * 6) / cols;
                          return Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final a in ProfileAudience.values)
                                SizedBox(
                                  width: width,
                                  child: _audienceCard(a, web, accent),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      _caption(L.t('profilePickerAge')),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final age in ProfileAge.values) ...[
                              if (age != ProfileAge.any)
                                const SizedBox(width: 4),
                              _ageChip(age, web, accent),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          visible.length == widget.profiles.list.length
                              ? L.f('profilePickerCount', {
                                  'n': '${visible.length}',
                                })
                              : L.f('profilePickerFiltered', {
                                  'n': '${visible.length}',
                                  'all': '${widget.profiles.list.length}',
                                }),
                          style: TextStyle(color: web.textSecondary),
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (visible.isEmpty) ...[
                        Text(L.t('profilePickerEmpty')),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(
                            key: const ValueKey('profile-reset-filters'),
                            onPressed: () => setState(() {
                              _audience = ProfileAudience.all;
                              _age = ProfileAge.any;
                            }),
                            child: Text(L.t('profilePickerReset')),
                          ),
                        ),
                      ],
                      for (var i = 0; i < visible.length; i += 2) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _profileCard(visible[i], web, accent),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: i + 1 < visible.length
                                    ? _profileCard(visible[i + 1], web, accent)
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                        ),
                        for (final p in visible.skip(i).take(2))
                          if (p.id == _details)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: _detail(p, web, accent),
                            ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_error)
                        Text(
                          L.t('profilePickerSaveFailed'),
                          key: const ValueKey('profile-save-error'),
                        ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          image: selected
                              ? ChromeArt.actionOn(context, compact: true)
                              : null,
                          color: selected ? null : web.card,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: TextButton(
                          key: const ValueKey('profile-confirm'),
                          onPressed: _busy || !selected
                              ? null
                              : () =>
                                    _submit(() => widget.onConfirm(_selected)),
                          style: TextButton.styleFrom(
                            foregroundColor: AuroraGlass.palette(
                              Theme.of(context).brightness == Brightness.dark,
                            ).onPrimary,
                            minimumSize: const Size.fromHeight(50),
                          ),
                          child: Text(
                            L.t(
                              widget.onSkip == null
                                  ? 'btn_switch_to_profile'
                                  : 'start',
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 17,
                            ),
                          ),
                        ),
                      ),
                      if (widget.onSkip case final skip?)
                        TextButton(
                          key: const ValueKey('profile-skip'),
                          onPressed: _busy ? null : () => _submit(skip),
                          child: Text(L.t('profilePickerHome')),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return WebTheme.textDefaults(context, scaffold);
  }

  Widget _caption(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.w800)),
  );

  Widget _audienceCard(ProfileAudience a, WebColors web, Color accent) {
    final active = _audience == a;
    final shape = RoundedRectangleBorder(
      side: BorderSide(
        color: active ? accent : web.border,
        width: active ? 2 : 1,
      ),
      borderRadius: BorderRadius.circular(12),
    );
    return Semantics(
      selected: active,
      child: OutlinedButton(
        key: ValueKey('profile-audience-${a.name}'),
        onPressed: _busy
            ? null
            : () => setState(() {
                _audience = a;
                _details = null;
              }),
        style: OutlinedButton.styleFrom(
          foregroundColor: web.text,
          backgroundColor: active
              ? Color.alphaBlend(accent.withValues(alpha: .15), web.card)
              : web.card,
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
          shape: shape,
          side: shape.side,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: Image.asset(
                'assets/profile_picker/${a.name}.webp',
                width: 40,
                height: 40,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Icon(switch (a) {
                  ProfileAudience.all => Icons.help_outline_rounded,
                  ProfileAudience.kids => Icons.child_care,
                  ProfileAudience.men => Icons.person_outline_rounded,
                  ProfileAudience.women => Icons.face_3_outlined,
                }, size: 34),
              ),
            ),
            Text(
              _audienceLabel(a),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }

  Widget _profileCard(Profile p, WebColors web, Color accent) {
    final active = _selected == p.id;
    final name = L.t('profileName_${p.id}');
    final color = cssColor(p.color, accent);
    return Material(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: active ? accent : web.border,
          width: active ? 2 : 1,
        ),
      ),
      color: Color.alphaBlend(
        color.withValues(alpha: active ? .15 : .065),
        web.card,
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              selected: active,
              button: true,
              child: InkWell(
                key: ValueKey('picker-profile-${p.id}'),
                onTap: _busy ? null : () => setState(() => _selected = p.id),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(7, 5, 1, 5),
                    child: Row(
                      children: [
                        if (_profileIcons[p.id] case final art?)
                          ExcludeSemantics(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Image.asset(
                                'assets/game_icons/$art.webp',
                                width: 24,
                                height: 24,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Icon(
                                  Icons.person_outline,
                                  size: 20,
                                  color: color,
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            name,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (active)
                          Icon(Icons.check_circle, color: accent, size: 14),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            key: ValueKey('picker-info-${p.id}'),
            tooltip: '${L.t('profilePickerDetails')}: $name',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 48),
            padding: EdgeInsets.zero,
            onPressed: _busy
                ? null
                : () =>
                      setState(() => _details = _details == p.id ? null : p.id),
            icon: Icon(Icons.info_outline, color: web.textSecondary, size: 19),
          ),
        ],
      ),
    );
  }

  Widget _ageChip(ProfileAge age, WebColors web, Color accent) {
    final selected = _age == age;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        key: ValueKey('profile-age-${age.name}'),
        style: OutlinedButton.styleFrom(
          foregroundColor: web.text,
          backgroundColor: selected
              ? Color.alphaBlend(accent.withValues(alpha: .15), web.card)
              : web.card,
          side: BorderSide(
            color: selected ? accent : web.border,
            width: selected ? 2 : 1,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
        ),
        onPressed: _busy
            ? null
            : () => setState(() {
                _age = age;
                _details = null;
              }),
        child: Text(
          _ageLabel(age),
          maxLines: 1,
          softWrap: false,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
      ),
    );
  }

  Widget _detail(Profile p, WebColors web, Color accent) => Semantics(
    liveRegion: true,
    child: Container(
      key: ValueKey('picker-details-${p.id}'),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 2, 8),
      decoration: BoxDecoration(
        color: web.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  L.t('profilePickerDetails'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                onPressed: () => setState(() => _details = null),
                tooltip: L.t('close'),
                icon: const Icon(Icons.close, size: 20),
              ),
            ],
          ),
          Text(_description(p)),
        ],
      ),
    ),
  );
}
