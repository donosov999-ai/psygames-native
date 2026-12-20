/// «УГАДАЙ СЛОВО» — модель без экрана: загадка дня, раскраска попытки, клавиатура.
///
/// Жанр: слово из 5 букв за 6 попыток, после каждой — подсказка по буквам. Своё
/// оформление и свои правила подачи; чужие названия, цвета и вид не берём.
///
/// 🔴 ПОВТОРНЫЕ БУКВЫ — ДВА ПРОХОДА, ИНАЧЕ ПОДСКАЗКА ВРЁТ. Загадка «КАША», попытка
/// «ААААА»: «на месте» только 2-я и 4-я, остальные три — «нет», потому что букв «А»
/// в загадке ровно две и обе уже засчитаны. Однопроходная раскраска покрасила бы все
/// пять «А» как «есть», и игрок искал бы третью «А», которой нет.
library;

/// Подсказка по одной букве попытки.
enum LetterMark {
  /// Буквы в слове нет (или все её вхождения уже засчитаны).
  absent,

  /// Буква есть, но в другом месте.
  present,

  /// Буква стоит на своём месте.
  exact,
}

/// Раскраска попытки [guess] против загадки [answer]. Оба — одной длины, верхний регистр.
List<LetterMark> markGuess(String answer, String guess) {
  final a = answer.split('');
  final g = guess.split('');
  assert(a.length == g.length, 'Answer and guess lengths must match');
  final marks = List<LetterMark>.filled(g.length, LetterMark.absent);
  final left = <String, int>{};
  // Проход 1: точные совпадения; несовпавшие буквы загадки — в остаток.
  for (var i = 0; i < g.length; i++) {
    if (g[i] == a[i]) {
      marks[i] = LetterMark.exact;
    } else {
      left[a[i]] = (left[a[i]] ?? 0) + 1;
    }
  }
  // Проход 2: «есть» — только пока буква осталась в остатке.
  for (var i = 0; i < g.length; i++) {
    if (marks[i] == LetterMark.exact) continue;
    final n = left[g[i]] ?? 0;
    if (n > 0) {
      marks[i] = LetterMark.present;
      left[g[i]] = n - 1;
    }
  }
  return marks;
}

/// Нулевой день счёта загадок. Слово дня одно на всех: номер дня от этой даты.
final DateTime guessEpoch = DateTime.utc(2026, 1, 1);

/// Номер дня по местной дате игрока (полночь у человека, а не по Гринвичу).
int guessDayIndex(DateTime local) => DateTime.utc(
  local.year,
  local.month,
  local.day,
).difference(guessEpoch).inDays;

/// Загадка дня: детерминированная перестановка списка, чтобы соседние дни не шли по
/// алфавиту («АБЗАЦ», «АВАНС», «АВРАЛ»…). Шаг взаимно прост с длиной — каждое слово
/// выпадает раз за круг, повтор только через [answers.length] дней.
String guessWordOfDay(List<String> answers, int day) {
  final n = answers.length;
  if (n == 0) throw StateError('Empty answer list');
  final step = _coprimeStep(n);
  final i = ((day % n) * step + 7) % n;
  return answers[i];
}

int _coprimeStep(int n) {
  var s = (n * 0.618).floor() | 1;
  while (_gcd(s, n) != 1) {
    s += 2;
  }
  return s;
}

int _gcd(int a, int b) => b == 0 ? a : _gcd(b, a % b);

/// Лучший известный знак буквы на клавиатуре: «на месте» сильнее «есть», «есть» — «нет».
Map<String, LetterMark> keyboardMarks(String answer, Iterable<String> guesses) {
  final out = <String, LetterMark>{};
  for (final g in guesses) {
    final m = markGuess(answer, g);
    for (var i = 0; i < g.length; i++) {
      final prev = out[g[i]];
      if (prev == null || m[i].index > prev.index) out[g[i]] = m[i];
    }
  }
  return out;
}

/// Партия: загадка, попытки, исход. Без таймера: жанр про рассуждение, не скорость.
class GuessRound {
  GuessRound({required this.answer, required this.accept, this.maxTries = 6})
    : assert(answer.length == 5);

  final String answer;

  /// Слова, которые принимаются как попытка. Загадка входит всегда.
  final Set<String> accept;
  final int maxTries;
  final List<String> guesses = [];

  int get length => answer.length;
  bool get won => guesses.isNotEmpty && guesses.last == answer;
  bool get lost => !won && guesses.length >= maxTries;
  bool get over => won || lost;

  /// Почему попытка не принята; `null` — принята.
  GuessReject? check(String word) {
    if (over) return GuessReject.over;
    if (word.length != length) return GuessReject.short;
    if (word != answer && !accept.contains(word)) return GuessReject.unknown;
    return null;
  }

  /// Сделать попытку. Возвращает причину отказа или `null`, если ход засчитан.
  GuessReject? submit(String word) {
    final why = check(word);
    if (why == null) guesses.add(word);
    return why;
  }

  List<List<LetterMark>> get marks => [
    for (final g in guesses) markGuess(answer, g),
  ];
  Map<String, LetterMark> get keys => keyboardMarks(answer, guesses);
}

enum GuessReject { short, unknown, over }

/// Набор слов языка — `assets/guess/<lang>.json` (собирает `wordlist-build/build_guess_words.py`).
class GuessPack {
  const GuessPack(
    this.answers,
    this.accept,
    this.keyboardRows,
    this.sampleLetters,
  );

  factory GuessPack.fromJson(Map<String, dynamic> j) => GuessPack(
    List<String>.from(j['answers'] as List),
    Set<String>.from(j['accept'] as List),
    List<String>.from(j['keyboardRows'] as List),
    j['sampleLetters'] as String,
  );

  final List<String> answers;
  final Set<String> accept;
  final List<String> keyboardRows;
  final String sampleLetters;

  /// Языки, для которых собран набор.
  static const locales = <String>['ru', 'en', 'es', 'fr', 'it', 'pt'];
}

/// Серия дней: если вчера решено — +1, если пропуск — с 1. Хранится парой «день:серия».
({int day, int streak}) nextStreak({
  required int? lastDay,
  required int streak,
  required int today,
}) {
  if (lastDay == today) return (day: today, streak: streak);
  if (lastDay == today - 1) return (day: today, streak: streak + 1);
  return (day: today, streak: 1);
}

/* ═══════════ УЧЕБКА: РЕШАТЕЛЬ ПОКАЗЫВАЕТ ПРИЁМ ═══════════
 *
 * Учитель = решатель + сужение. Каждая попытка — слово, которое ещё не
 * противоречит ни одной прежней раскраске; из таких берётся то, где больше
 * РАЗНЫХ частых букв: так одна попытка проверяет больше букв. Шаг называет,
 * сколько слов осталось, — это и есть приём «каждая попытка сужает круг».
 * Учебное слово — НЕ слово дня: учебка не подсказывает сегодняшний ответ.
 */

/// Один шаг учебки: попытка, её раскраска и сколько слов ещё подходит после неё.
typedef GuessTeachStep = ({String guess, List<LetterMark> marks, int left});

/// Слово подходит, если каждая прежняя попытка раскрасилась бы на нём так же.
bool guessFits(
  String word,
  List<String> guesses,
  List<List<LetterMark>> marks,
) {
  for (var i = 0; i < guesses.length; i++) {
    final m = markGuess(word, guesses[i]);
    for (var j = 0; j < m.length; j++) {
      if (m[j] != marks[i][j]) return false;
    }
  }
  return true;
}

/// Разбор отгадывания [target] по списку загадок [answers]: до победы, не длиннее [maxTries].
List<GuessTeachStep> guessLesson(
  List<String> answers,
  String target, {
  int maxTries = 6,
}) {
  final pool = answers.where((w) => w.length == target.length).toList();
  final guesses = <String>[];
  final marks = <List<LetterMark>>[];
  final steps = <GuessTeachStep>[];
  var left = pool;
  while (steps.length < maxTries) {
    final freq = <String, int>{};
    for (final w in left) {
      for (final ch in w.split('').toSet()) {
        freq[ch] = (freq[ch] ?? 0) + 1;
      }
    }
    int score(String w) =>
        w.split('').toSet().fold(0, (s, ch) => s + (freq[ch] ?? 0));
    // Первая попытка — не сам ответ: иначе учить нечему.
    final options = guesses.isEmpty
        ? left.where((w) => w != target).toList()
        : left;
    if (options.isEmpty) break;
    var best = options.first;
    for (final w in options) {
      if (score(w) > score(best)) best = w;
    }
    final m = markGuess(target, best);
    guesses.add(best);
    marks.add(m);
    left = left.where((w) => guessFits(w, guesses, marks)).toList();
    steps.add((guess: best, marks: m, left: left.length));
    if (best == target) break;
  }
  return steps;
}

/// Учебное слово: детерминировано по дню, не совпадает со словом дня и решается
/// разбором не больше чем за шесть попыток.
String guessLessonTarget(List<String> answers, int day) {
  final today = guessWordOfDay(answers, day);
  for (var k = 1; k <= answers.length; k++) {
    final w = guessWordOfDay(answers, day + 400 + k);
    if (w == today) continue;
    final steps = guessLesson(answers, w);
    if (steps.length >= 2 && steps.last.guess == w) return w;
  }
  return answers.first;
}
