import 'dart:math';

/// Готовая запись из сборки: реплика тренера или аркадного диктора.
abstract interface class VoiceClip {
  String get asset;
}

/// Моменты, на которых говорит тренер, и число вариантов каждой реплики.
///
/// Записи делаются заранее одним голосом (Achird) и лежат в сборке: телефон
/// ничего не синтезирует и не качает. Файл — `<папка>-<номер с единицы>.m4a`.
enum CoachMoment {
  win('win', 10),
  flawless('flawless', 6),
  comeback('comeback', 6),
  record('record', 5),
  /// Пятая запись зовёт в новую игру — её шаг тропы пока не обещает.
  trailStep('trail-step', 4),
  winKids('win-kids', 8),
  lose('lose', 8),
  struggle('struggle', 6),
  sessionStart('session-start', 6),
  /// Пятая запись — «самая длинная серия»: звучала бы неправдой в обычный день.
  streak('streak', 4),
  welcomeBack('welcome-back', 5),
  workoutEnd('workout-end', 5),
  lessonStart('lesson-start', 5),
  lessonEnd('lesson-end', 5);

  const CoachMoment(this.folder, this.variants);
  final String folder;
  final int variants;
}

class CoachClip implements VoiceClip {
  const CoachClip(this.moment, this.variant, this.lang);
  final CoachMoment moment;
  final int variant;
  final String lang;

  /// Языки, на которых тренер записан. На остальных звучит английский.
  static const languages = {'ru', 'en'};

  @override
  String get asset =>
      'assets/coach_voice/$lang/${moment.folder}-${variant + 1}.m4a';
}

/// Выбирает вариант наугад, но не тот же, что прозвучал на этом моменте только что.
class CoachPicker {
  CoachPicker([Random? random]) : _random = random ?? Random();
  final Random _random;
  final _last = <CoachMoment, int>{};

  CoachClip next(CoachMoment moment, String language) {
    final last = _last[moment];
    var variant = _random.nextInt(
      last == null || moment.variants == 1
          ? moment.variants
          : moment.variants - 1,
    );
    if (last != null && moment.variants > 1 && variant >= last) variant++;
    _last[moment] = variant;
    return CoachClip(
      moment,
      variant,
      CoachClip.languages.contains(language) ? language : 'en',
    );
  }
}
