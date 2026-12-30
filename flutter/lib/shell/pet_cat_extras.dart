import 'package:flutter/material.dart';
import 'package:synapse_pet/synapse_pet.dart' show SynapseCoats, SynapseFace;

import 'chrome_art.dart';
import 'l10n.dart';
import 'pet_cat.dart';
import 'shared_state.dart';

/// ТРЮКИ И ЦВЕТ ШЕРСТИ ВЕКТОРНОГО СИНАПСА — панель под сценой «Питомца».
///
/// Сцена с четырьмя кнопками ухода остаётся как принята; здесь — то, чего у кадров не было.
/// Трюк ничего не стоит и на уход не влияет. Цвет — общий для всех экранов ([PetCat.coatKey]).
class PetCatExtras extends StatelessWidget {
  const PetCatExtras({super.key, required this.state, required this.onTrick, required this.onCoat});
  final SharedState state;
  final ValueChanged<String> onTrick;
  final VoidCallback onCoat;

  // Каждый ключ — своим L.t: сборщик словаря не видит ключей в переменных.
  static List<({String motion, IconData icon, String title})> tricks() => [
    (motion: 'dance', icon: Icons.music_note, title: L.t('petTrickDance')),
    (motion: 'work', icon: Icons.laptop_mac, title: L.t('petTrickLaptop')),
    (motion: 'dig', icon: Icons.terrain, title: L.t('petTrickShovel')),
    (motion: 'lick', icon: Icons.favorite_border, title: L.t('petTrickLick')),
    (motion: 'bath', icon: Icons.bathtub_outlined, title: L.t('petTrickBath')),
    (motion: 'meditate', icon: Icons.self_improvement, title: L.t('petTrickMeditate')),
    (motion: 'phone', icon: Icons.smartphone, title: L.t('petTrickPhone')),
    (motion: 'toilet', icon: Icons.inbox_outlined, title: L.t('petTrickLitter')),
  ];

  static List<({String id, Color? color, String title})> coats() => [
    (id: 'purple', color: null, title: L.t('petCoatPurple')),
    (id: 'white', color: SynapseCoats.white, title: L.t('petCoatWhite')),
    (id: 'black', color: SynapseCoats.black, title: L.t('petCoatBlack')),
    (id: 'grey', color: SynapseCoats.grey, title: L.t('petCoatGrey')),
    (id: 'ginger', color: SynapseCoats.ginger, title: L.t('petCoatGinger')),
    (id: 'cream', color: SynapseCoats.cream, title: L.t('petCoatCream')),
    (id: 'chocolate', color: SynapseCoats.chocolate, title: L.t('petCoatChocolate')),
    (id: 'blue', color: SynapseCoats.blue, title: L.t('petCoatBlue')),
    (id: 'pink', color: SynapseCoats.pink, title: L.t('petCoatPink')),
    (id: 'mint', color: SynapseCoats.mint, title: L.t('petCoatMint')),
  ];

  Future<void> _dye(Color? c) async {
    await PetCat.setCoat(state, c);
    onCoat();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: state.writes,
    builder: (context, _, _) {
      final theme = Theme.of(context);
      final coat = PetCat.coat(state);
      final ready = coats();
      final own = coat != null && !ready.any((c) => c.color == coat);
      Widget title(String text) => Semantics(
        header: true,
        child: Text(text, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
      );
      return Container(
        key: const ValueKey('pet-cat-extras'),
        width: double.infinity,
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(14),
        decoration: ChromeArt.aurora(context)
            ? ChromeArt.panel(context)
            : BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border.all(color: theme.colorScheme.outlineVariant),
                borderRadius: BorderRadius.circular(15),
              ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            title(L.t('petFun')),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (final t in tricks())
                  ActionChip(
                    key: ValueKey('pet-trick-${t.motion}'),
                    avatar: Icon(t.icon, size: 18),
                    label: Text(t.title),
                    onPressed: () => onTrick(t.motion),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            title(L.t('petCoat')),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final c in ready)
                  _Swatch(
                    key: ValueKey('pet-coat-${c.id}'),
                    label: c.title,
                    color: c.color ?? SynapseCoats.lilac,
                    selected: coat == c.color,
                    onTap: () => _dye(c.color),
                  ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 4),
                  child: ActionChip(
                    key: const ValueKey('pet-coat-any'),
                    avatar: Icon(own ? Icons.circle : Icons.palette_outlined, color: own ? coat : null, size: 18),
                    label: Text(L.t('petCoatAny')),
                    onPressed: () async {
                      final picked = await showModalBottomSheet<Color>(
                        context: context,
                        useSafeArea: true,
                        isScrollControlled: true,
                        builder: (_) => _AnyCoat(start: coat ?? SynapseCoats.lilac),
                      );
                      if (picked != null) await _dye(picked);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

class _Swatch extends StatelessWidget {
  const _Swatch({super.key, required this.label, required this.color, required this.selected, required this.onTap});
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: label,
        child: InkResponse(
          onTap: onTap,
          radius: 24,
          child: SizedBox.square(
            dimension: 46,
            child: Center(
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? scheme.primary : scheme.outlineVariant,
                    width: selected ? 4 : 1,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Любой цвет тремя ползунками; мордочка показывает его сразу.
class _AnyCoat extends StatefulWidget {
  const _AnyCoat({required this.start});
  final Color start;

  @override
  State<_AnyCoat> createState() => _AnyCoatState();
}

class _AnyCoatState extends State<_AnyCoat> {
  late HSLColor _c = HSLColor.fromColor(widget.start);

  Widget _slider(String id, String name, double value, double max, ValueChanged<double> set) => Row(
    children: [
      SizedBox(width: 112, child: Text(name)),
      Expanded(
        child: Slider(
          key: ValueKey('pet-coat-$id'),
          value: value,
          max: max,
          label: name,
          onChanged: (v) => setState(() => set(v)),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Мордочка пересобирается на каждый цвет, поэтому шаг грубее ползунка.
        SynapseFace(coat: Color(_c.toColor().toARGB32() & ~0x070707), size: 120),
        _slider('hue', L.t('petCoatHue'), _c.hue, 360, (v) => _c = _c.withHue(v)),
        _slider('saturation', L.t('petCoatSaturation'), _c.saturation, 1, (v) => _c = _c.withSaturation(v)),
        _slider('lightness', L.t('petCoatLightness'), _c.lightness, 1, (v) => _c = _c.withLightness(v)),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const ValueKey('pet-coat-apply'),
            onPressed: () => Navigator.pop(context, _c.toColor()),
            child: Text(L.t('apply')),
          ),
        ),
      ],
    ),
  );
}
