import 'package:flutter/widgets.dart';

import 'age.dart';

/// Готовые окраски. Подойдёт и любой другой [Color].
abstract final class SynapseCoats {
  /// Каким кружком показать родной окрас (в [all] он — null).
  static const lilac = Color(0xff8653b0);
  static const white = Color(0xfff4f1f6);
  static const black = Color(0xff2b2a33);
  static const grey = Color(0xff8d929c);
  static const ginger = Color(0xffe08a3c);
  static const cream = Color(0xffe9cfa6);
  static const chocolate = Color(0xff7a4b32);
  static const blue = Color(0xff4f8fd6);
  static const pink = Color(0xffe79ac0);
  static const mint = Color(0xff5cc3a0);

  /// null — родной лиловый.
  static const all = <Color?>[null, white, black, grey, ginger, cream, chocolate, blue, pink, mint];
}

/// Что надето. Держится на голове в любой позе.
abstract final class SynapseWear {
  static const partyHat = 'party_hat', bow = 'bow', glasses = 'glasses', bowTie = 'bow_tie';
  static const all = {partyHat, bow, glasses, bowTie};
}

/// Как выглядит кот от ухода: не кормят — худеет, закармливают — шарик, не моют — в грязи, не играют — грустит.
/// Числа считает `SynapseCare` по единым правилам; приложение может задать их и само.
@immutable
class SynapseLook {
  const SynapseLook({this.weight = 0, this.dirt = 0, this.sad = 0, this.coat, this.wear, this.age = SynapseAge.adult})
      : assert(weight >= -1 && weight <= 1),
        assert(dirt >= 0 && dirt <= 1),
        assert(sad >= 0 && sad <= 1);

  static const neutral = SynapseLook();

  /// −1 — кожа да кости, 0 — обычный, 1 — шарик.
  final double weight;

  /// 0 — чистый, 1 — весь в грязи, с мухами.
  final double dirt;

  /// 0 — весёлый, 1 — уши и хвост повисли.
  final double sad;

  /// Цвет шерсти; null — родной лиловый. Глаза, розовые ушки и бирюза не меняются.
  final Color? coat;

  /// Вещь из [SynapseWear]; null — ничего. Незнакомое имя — тоже ничего.
  final String? wear;

  /// Возраст меняет только пропорции: размер, голову, лапы, хвост.
  final SynapseAge age;

  SynapseLook copyWith({SynapseAge? age, double? weight, double? dirt, double? sad, Color? coat, bool nativeCoat = false, String? wear, bool bare = false}) => SynapseLook(
      weight: weight ?? this.weight, dirt: dirt ?? this.dirt, sad: sad ?? this.sad, coat: nativeCoat ? null : coat ?? this.coat,
      wear: bare ? null : wear ?? this.wear, age: age ?? this.age);

  /// Округление до десятых: шкала в приложении может ползти каждую минуту, а пересобирать позу ради этого незачем.
  SynapseLook get stepped => SynapseLook(
      weight: (weight * 10).round() / 10, dirt: (dirt * 10).round() / 10, sad: (sad * 10).round() / 10, coat: coat, wear: wear, age: age);

  /// Тело и шерсть обычные; вещь и возраст не считаются.
  bool get isNeutral => weight == 0 && dirt == 0 && sad == 0 && coat == null;

  @override
  bool operator ==(Object other) =>
      other is SynapseLook && other.weight == weight && other.dirt == dirt && other.sad == sad && other.coat == coat && other.wear == wear && other.age == age;
  @override
  int get hashCode => Object.hash(weight, dirt, sad, coat, wear, age);
  @override
  String toString() => 'SynapseLook(weight: $weight, dirt: $dirt, sad: $sad, coat: $coat, wear: $wear, age: ${age.name})';
}
