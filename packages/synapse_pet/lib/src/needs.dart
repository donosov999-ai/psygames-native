/// Шесть шкал Синапса, как у персонажей в Симс. Четыре пополняет человек, сон и лоток кот устраивает сам.
/// Менять скорость — только здесь.
enum SynapseNeed {
  food('🍪', Duration(hours: 24)),
  sleep('🌙', Duration(hours: 16)),
  clean('🧼', Duration(hours: 96)),
  fun('🎾', Duration(hours: 36)),
  love('💜', Duration(hours: 24)),
  toilet('🪣', Duration.zero);

  const SynapseNeed(this.emoji, this.lasts);
  final String emoji;

  /// За сколько полная шкала опустеет. Лоток убывает от кормёжек, а не от времени.
  final Duration lasts;

  static const stored = [food, clean, fun, love];

  /// Ниже этого кот просит и говорит об этом.
  static const lowAt = .3;

  /// К ночи силы кончаются, за ночь (23–7) возвращаются: спит он сам.
  static double energyAt(DateTime now) {
    const least = .12;
    final t = now.toLocal(), h = t.hour + t.minute / 60 + t.second / 3600;
    return h >= 7 && h < 23 ? 1 - (h - 7) / 16 * (1 - least) : least + ((h + 1) % 24) / 8 * (1 - least);
  }

  /// Название шкалы; язык — в любом написании, см. `synapseLocale`.
  String label(String locale) => (_labels[locale] ?? _labels['en']!)[index];

  static const _labels = <String, List<String>>{
    'ru': ['Сытость', 'Сон', 'Чистота', 'Веселье', 'Ласка', 'Лоток'],
    'en': ['Food', 'Sleep', 'Clean', 'Fun', 'Love', 'Litter'],
    'es': ['Comida', 'Sueño', 'Aseo', 'Diversión', 'Cariño', 'Arenero'],
    'pt': ['Comida', 'Sono', 'Limpeza', 'Diversão', 'Carinho', 'Areia'],
    'de': ['Futter', 'Schlaf', 'Sauber', 'Spaß', 'Liebe', 'Klo'],
    'fr': ['Repas', 'Sommeil', 'Propreté', 'Jeu', 'Câlins', 'Litière'],
    'it': ['Cibo', 'Sonno', 'Pulizia', 'Gioco', 'Coccole', 'Lettiera'],
    'ja': ['ごはん', 'ねむり', 'きれい', 'あそび', 'なでなで', 'トイレ'],
    'ko': ['밥', '잠', '청결', '재미', '애정', '화장실'],
    'zh': ['饱足', '睡眠', '清洁', '快乐', '关爱', '猫砂'],
    'zh-Hant': ['飽足', '睡眠', '清潔', '快樂', '關愛', '貓砂'],
    'tr': ['Tokluk', 'Uyku', 'Temizlik', 'Eğlence', 'Sevgi', 'Kum'],
    'vi': ['No bụng', 'Ngủ', 'Sạch sẽ', 'Vui vẻ', 'Yêu thương', 'Cát'],
    'ar': ['الشبع', 'النوم', 'النظافة', 'المرح', 'الحنان', 'الرمل'],
    'hi': ['भोजन', 'नींद', 'सफ़ाई', 'मज़ा', 'प्यार', 'टॉयलेट'],
    'id': ['Kenyang', 'Tidur', 'Bersih', 'Senang', 'Sayang', 'Pasir'],
    'pl': ['Jedzenie', 'Sen', 'Czystość', 'Zabawa', 'Czułość', 'Kuweta'],
    'th': ['อิ่ม', 'นอน', 'สะอาด', 'สนุก', 'ความรัก', 'กระบะทราย'],
  };
}
