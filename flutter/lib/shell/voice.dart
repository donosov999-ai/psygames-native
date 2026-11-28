/// Голосовой слой приложения: озвучка слов, фонем и псевдослов.
///
/// 🔴 ПЕРЕНОС, А НЕ ИЗОБРЕТЕНИЕ. Веб-сторона живёт двумя файлами, и их правила
/// переносятся сюда целиком:
/// · `frontend/src/services/tts.ts` — системный голос ОС, карта кодов BCP-47,
///   честная проверка «есть ли голос» и ЗАГЛУШКА вместо молчания;
/// · `frontend/src/services/voiceSamples.ts` — записи людей (Викисловарь),
///   которые раздаются ПО СЕТИ с psy-games.pro, а не лежат в сборке.
///
/// 🔴 ЗАПИСЬ ЖИВОГО ЧЕЛОВЕКА ВЫШЕ СИНТЕЗА, И ЭТО НЕ ВКУСОВЩИНА. Отчёт
/// тестировщика: «даже английский очень криво произносит машинным голосом».
/// После него веб-слой стал сперва искать запись и только потом синтезировать —
/// тот же порядок здесь: `sampleUrl` → системный голос → честный отказ.
///
/// 🔴 НЕ МОЛЧАТЬ БЕЗЗВУЧНО. Если голоса нет, упражнение обязано СКАЗАТЬ об этом,
/// а не показать тишину: человек иначе ждёт звука, которого не будет, и считает
/// сломанным себя. Поэтому `speak` возвращает `bool` (прозвучало или нет), а
/// `blockedReason` называет причину словом — экран показывает заглушку.
///
/// ⚠️ ПОЧЕМУ СЛОЙ НЕ ЗНАЕТ НИ ПРО СЕТЬ, НИ ПРО ОС. Всё, что умеет говорить и
/// качать, спрятано за `VoiceBackend`. Причина прозаична: проба, которая ходит
/// в сеть и в системный синтезатор, меряет не правила, а погоду на машине —
/// она то зелёная, то красная, и ей перестают верить. Здесь правила
/// проверяются подставным устройством, а настоящее живёт одной реализацией.
library;

/// Почему речи сейчас нет. Пустое значение — речь возможна.
enum VoiceBlock {
  /// Звук выключен самим человеком в настройках — чинить нечего, надо включить.
  soundOff,

  /// Голоса этого языка нет ни записью, ни в системе — упражнение показывает заглушку.
  noVoice,
}

/// Устройство, которое умеет издавать звук. Подменяется в пробах.
abstract class VoiceBackend {
  /// Проиграть готовую запись по ссылке. `true` — прозвучало.
  Future<bool> playUrl(String url, double rate);

  /// Сказать текст системным голосом. `true` — прозвучало.
  Future<bool> speakSystem(String text, String bcp47, double rate);

  /// Есть ли в системе голос под этот код. Проверяется ДО партии.
  Future<bool> hasSystemVoice(String bcp47);

  /// Прервать текущую озвучку: переход между раундами, уход с экрана.
  Future<void> cancel();
}

/// Optional native playback of a packaged recording, with no network or
/// streaming proxy. Ordinary VoiceBackend implementations need not support it.
abstract interface class AssetVoiceBackend {
  Future<bool> playAsset(String path, double rate);
}

/// Где лежат записи. Адреса те же, что у веб-стороны, — корпус один на оба
/// приложения, и расходиться им нельзя.
const String voiceBase = 'https://psy-games.pro/voice';
const String voiceLiveBase = 'https://psy-games.pro/voice-live';

/// Коды языков приложения → BCP-47 для голосов ОС. Список взят из
/// `frontend/src/services/tts.ts`: языков в приложении больше, но озвучены эти.
const Map<String, String> voiceBcp47 = {
  'en': 'en-US',
  'ru': 'ru-RU',
  'es': 'es-ES',
  'pt': 'pt-BR',
  'de': 'de-DE',
  'zh': 'zh-CN',
  'hi': 'hi-IN',
  'fr': 'fr-FR',
  'it': 'it-IT',
  'ja': 'ja-JP',
  'ko': 'ko-KR',
  'ar': 'ar-SA',
};

/// Скорость речи: медленнее 0.6 разваливает слово на звуки, быстрее 1.6
/// превращает в скороговорку. Границы те же, что в вебе (`tts.ts`, `сыграть`).
double clampVoiceRate(double rate) =>
    rate < 0.6 ? 0.6 : (rate > 1.6 ? 1.6 : rate);

/// Один голосовой слой на всё приложение.
class VoiceLayer {
  VoiceLayer({
    required this.backend,
    required this.soundOn,
    this.live = const {},
    this.samples = const {},
    this.letters = const {},
  });

  final VoiceBackend backend;

  /// Включён ли звук в настройках приложения. Читается КАЖДЫЙ раз, а не
  /// запоминается: человек выключает звук посреди партии.
  final bool Function() soundOn;

  /// Указатели «язык → слово → ИМЯ ФАЙЛА», ровно как у веб-стороны
  /// (`VOICE_LIVE` и `VOICE_INDEX`).
  ///
  /// 🔴 ИМЯ ФАЙЛА БЕРЁТСЯ ИЗ УКАЗАТЕЛЯ, А НЕ СТРОИТСЯ ИЗ СЛОВА. Первая редакция
  /// этого слоя складывала адрес из самого слова (`/voice/de/haus.opus`) — и была
  /// неправа: на psy-games.pro файлы названы хешем («аэропорт» → `c88ffb9f1d5b61e9.opus`).
  /// Пробы этого не поймали, потому что проверяли перенос ТОЙ ЖЕ формулой, которой
  /// он делался: такая проба зелёная всегда. Нашлось при переносе указателя.
  final Map<String, Map<String, String>> live;
  final Map<String, Map<String, String>> samples;

  /// Имена букв — ОТДЕЛЬНОЕ пространство имён: «B» как буква и «b» как слово это
  /// разные записи, и в вебе для них своя функция (`letterVoiceUrl`). Нужны
  /// слуховому n-back и подаче «голосом» у «Запомни цифры».
  final Map<String, String> letters;

  /// Ссылка на запись или `null`, если записи нет.
  ///
  /// ⚠️ ЖИВАЯ ЗАПИСЬ ПРОВЕРЯЕТСЯ ПЕРВОЙ. В вебе так же: `voice-live` — голоса
  /// людей из Викисловаря, `voice` — синтез, сделанный нами заранее. Порядок
  /// обратный сломал бы то, ради чего живые записи и заводили.
  String? sampleUrl(String text, String lang) {
    final liveName = live[lang]?[text];
    if (liveName != null) return '$voiceLiveBase/$lang/$liveName';
    final name = samples[lang]?[text];
    return name != null ? '$voiceBase/$lang/$name' : null;
  }

  /// Адрес записи имени буквы или `null`. Буквы лежат в живом корпусе отдельным
  /// каталогом `/voice-live/letters/` — там записи людей, машинного синтеза букв нет.
  String? letterUrl(String letter) {
    final name = letters[letter.toUpperCase()];
    return name != null ? '$voiceLiveBase/letters/$name' : null;
  }

  /// Произнести имя буквы. `false` — нечем, экран показывает заглушку.
  ///
  /// ⚠️ СИНТЕЗ БУКВЫ — НЕ ЗАМЕНА ЗАПИСИ. Системный голос читает «B» как слово
  /// своего языка («бэ», «би», «бета»), и слуховой n-back от этого перестаёт быть
  /// одним и тем же заданием у двух людей с разными телефонами. Поэтому здесь
  /// только запись: нет её — честное «нет», а не «что-нибудь похожее».
  Future<bool> speakLetter(String letter, {double rate = 0.9}) async {
    if (!soundOn()) return false;
    final url = letterUrl(letter);
    if (url == null) return false;
    return backend.playUrl(url, clampVoiceRate(rate));
  }

  /// Есть ли живая запись человека — экран источников показывает чтецов только
  /// для них (условие лицензий CC BY / CC BY-SA, а не украшение).
  bool isLive(String text, String lang) => live[lang]?[text] != null;

  /// Почему речь сейчас невозможна. `null` — возможна.
  ///
  /// Порядок ответов не случаен: выключенный звук чинится одним движением
  /// самого человека, и предлагать ему «голоса нет» вместо «включите звук»
  /// значит врать о причине.
  Future<VoiceBlock?> blockedReason(String lang) async {
    if (!soundOn()) return VoiceBlock.soundOff;
    if (await hasVoice(lang)) return null;
    return VoiceBlock.noVoice;
  }

  /// Есть ли запись ИМЕННО ЭТОГО текста. «Язык озвучен» ([hasVoice]) этого не говорит:
  /// у китайского 99 записей на 422 слога банка «Тонов», и язык считался озвученным,
  /// хотя три слога из четырёх шли в системный голос, которого на Android часто нет.
  bool hasRecording(String text, String lang) => sampleUrl(text, lang) != null;

  /// Есть ли системный голос языка — без учёта записей.
  Future<bool> hasSystemVoice(String lang) =>
      backend.hasSystemVoice(voiceBcp47[lang] ?? lang);

  /// Есть ли чем озвучить этот язык: запись или системный голос.
  Future<bool> hasVoice(String lang) async {
    final hasSamples =
        (live[lang]?.isNotEmpty ?? false) ||
        (samples[lang]?.isNotEmpty ?? false);
    if (hasSamples) return true;
    return backend.hasSystemVoice(voiceBcp47[lang] ?? lang);
  }

  /// Произнести текст. `true` — прозвучало; `false` — экран обязан показать
  /// заглушку и НЕ делать вид, что упражнение идёт.
  Future<bool> speak(
    String text,
    String lang, {
    double rate = 0.9,
    bool Function()? stillCurrent,
    bool requireSystemVoice = false,
    String? bundledAsset,
  }) async {
    bool canSpeak() => soundOn() && (stillCurrent?.call() ?? true);
    if (!canSpeak()) return false;
    final speed = clampVoiceRate(rate);
    final player = backend;
    if (bundledAsset != null && player is AssetVoiceBackend) {
      if (await (player as AssetVoiceBackend).playAsset(bundledAsset, speed)) {
        return true;
      }
      if (!canSpeak()) return false;
    }
    final liveName = live[lang]?[text];
    final sampleName = samples[lang]?[text];
    if (liveName != null &&
        await backend.playUrl('$voiceLiveBase/$lang/$liveName', speed)) {
      return true;
    }
    if (!canSpeak()) return false;
    if (sampleName != null &&
        await backend.playUrl('$voiceBase/$lang/$sampleName', speed)) {
      return true;
    }
    // A stale card must not fall back to TTS after remote playback fails.
    if (!canSpeak()) return false;
    final locale = voiceBcp47[lang] ?? lang;
    if (requireSystemVoice && !await backend.hasSystemVoice(locale)) {
      return false;
    }
    return canSpeak() && await backend.speakSystem(text, locale, speed);
  }

  /// Проговорить ряд слов по очереди — «слуховой охват» и «эхо псевдослов».
  /// Возвращает число прозвучавших: ряд, прозвучавший наполовину, — это не
  /// успех, и экран должен знать об этом числом.
  Future<int> speakSequence(
    List<String> words,
    String lang, {
    double rate = 0.9,
    Duration gap = const Duration(milliseconds: 600),
  }) async {
    var spoken = 0;
    for (final w in words) {
      if (await speak(w, lang, rate: rate)) spoken++;
      if (w != words.last) await Future<void>.delayed(gap);
    }
    return spoken;
  }

  Future<void> cancel() => backend.cancel();
}
