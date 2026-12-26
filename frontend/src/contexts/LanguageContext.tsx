import React, { createContext, useContext, useState, useEffect } from 'react';
import AsyncStorage from '@react-native-async-storage/async-storage';
import esT from './translations/es';
import ptT from './translations/pt';
import hiT from './translations/hi';
import zhT from './translations/zh';
import deT from './translations/de';
import frT from './translations/fr';
import itT from './translations/it';
import jaT from './translations/ja';
import koT from './translations/ko';
import arT from './translations/ar';
import trT from './translations/tr';

type Language = 'ru' | 'en' | 'es' | 'de' | 'zh' | 'hi' | 'pt' | 'fr' | 'it' | 'ja' | 'ko' | 'ar';

/** v1.22.0: 6 базовых языков. Ключи, переведённые только на ru/en, в t()
 *  падают на EN → приложение работает на всех 6, наполнение es/de/zh/hi
 *  доезжает отдельными проходами. */
export const LANGUAGES: { code: Language; name: string }[] = [
  { code: 'en', name: 'English' },   // БАЗА (источник). Остальное — переводы.
  { code: 'es', name: 'Español' },   // крупный рынок
  { code: 'pt', name: 'Português' }, // Бразилия — топ-3 рынок Play по объёму
  { code: 'hi', name: 'हिन्दी' },      // India — #1 рынок Google Play по объёму
  { code: 'zh', name: '中文' },
  { code: 'de', name: 'Deutsch' },
  { code: 'fr', name: 'Français' },
  { code: 'it', name: 'Italiano' },
  { code: 'ja', name: '日本語' },
  { code: 'ko', name: '한국어' },
  { code: 'ar', name: 'العربية' },
  { code: 'ru', name: 'Русский' },
];
const LANG_CODES = LANGUAGES.map((l) => l.code) as string[];

/** Машинные переводы контента (493 ключа на язык), сгенерированы воркфлоу
 *  translate-psygames-i18n. en/ru — инлайн в translations ниже; es/pt/hi/zh/de
 *  — здесь. t() смотрит: инлайн → overlay → EN → RU → key. */
const OVERLAYS: Partial<Record<Language, Record<string, string>>> = {
  es: esT, pt: ptT, hi: hiT, zh: zhT, de: deT,
  // v1.129.0: паритет с сайтом (транскреация с EN-базы; ar готов в translations/, ждёт RTL-заход)
  fr: frT, it: itT, ja: jaT, ko: koT, ar: arT,
};

/** Языки в бете: подписи есть, данных игр нет. Язык страницы остаётся английским, а язык
 *  подписей кладёт приложение в `window.__psyCaptionLang` (`shared_state.dart`, bootstrapJs).
 *  Нет перевода — английский. */
const BETA_CAPTIONS: Record<string, Record<string, string>> = { tr: trT };

/** Язык, на котором человек ЧИТАЕТ: в бете он не равен языку страницы. */
export function captionLang(lang: string): string {
  if (lang !== 'en' || typeof window === 'undefined') return lang;
  const caption = (window as { __psyCaptionLang?: string }).__psyCaptionLang;
  return caption && BETA_CAPTIONS[caption] ? caption : lang;
}

function betaCaption(lang: string, key: string): string | undefined {
  return BETA_CAPTIONS[captionLang(lang)]?.[key] || undefined;
}

interface Translations {
  [key: string]: {
    ru: string;
    en: string;
    es?: string;
    de?: string;
    zh?: string;
    hi?: string;
    pt?: string;
    // v1.129.0: инлайн-переводы для этих языков не ведём — живут в OVERLAYS,
    // но тип обязан знать ключи, иначе translation[language] не типизируется.
    fr?: string;
    it?: string;
    ja?: string;
    ko?: string;
    ar?: string;
  };
}

const translations: Translations = {
  pgStudyLearningDueNewToday: { ru: "В изучении: {value1} · К повтору: {value2} · Новых сегодня: {value3}/{value4}", en: "Learning: {value1} · Due: {value2} · New today: {value3}/{value4}" },
  pgStudyWhereToStart: { ru: "С чего начать?", en: "Where to start?" },
  pgStudyTranslationLanguage: { ru: "Язык перевода", en: "Translation language" },
  pgStudyToMasterAWordType: { ru: "Чтобы освоить слово, напечатайте перевод правильно в два разных дня.", en: "To master a word, type its translation correctly on two different days." },
  pgStudyYourTranslation: { ru: "Ваш перевод", en: "Your translation" },
  pgStudyIDonTRemember: { ru: "Не помню", en: "I don’t remember" },
  pgStudyCheck: { ru: "Проверить", en: "Check" },
  pgStudyWordRhythm: { ru: "Ритм слов", en: "Word rhythm" },
  pgStudyTypeTheAnswer: { ru: "Вписывать ответ", en: "Type the answer" },
  pgStudyTypeTheMissingWord: { ru: "Впишите пропущенное слово", en: "Type the missing word" },
  pgStudyYourAnswer: { ru: "Ваш ответ", en: "Your answer" },
  pgStudyTechnology: { ru: "Технологии", en: "Technology" },
  pgStudyRecallPsygamesDictionaryWordsOn: { ru: "За отведённое время вспомните слова этой темы из словаря PsyGames.", en: "Recall PsyGames dictionary words on this topic before time runs out." },
  pgStudyByTopic: { ru: "По теме", en: "By topic" },
  pgStudyByLetter: { ru: "На букву", en: "By letter" },
  pgStudyTopic: { ru: "Тема", en: "Topic" },
  pgStudyTypeAWord: { ru: "Введите слово", en: "Type a word" },
  pgStudyThisExerciseNeedsThreeAvailable: { ru: "Для упражнения нужны три доступных слова.", en: "This exercise needs three available words." },
  pgStudyNoVoiceForThisLanguage: { ru: "Нет озвучки на этом языке. Выберите другой язык или включите голос в системе.", en: "No voice for this language. Choose another language or enable a system voice." },
  pgStudyCouldNotPrepareAudioTry: { ru: "Не удалось подготовить озвучку. Попробуйте ещё раз.", en: "Could not prepare audio. Try again." },
  pgStudyCouldNotLoadTheVocabulary: { ru: "Словарь не загрузился.", en: "Could not load the vocabulary." },
  pgStudyCorrectOf: { ru: "Точно: {value1} из {value2}", en: "Correct: {value1} of {value2}" },
  pgStudyListenToThreeWordsAnd: { ru: "Послушайте три слова и определите, где пауза длиннее.", en: "Listen to three words and identify the longer pause." },
  pgStudyRound: { ru: "Вопрос {value1}/{value2}", en: "Round {value1}/{value2}" },
  pgStudyWhereIsTheLongerPause: { ru: "Где пауза длиннее?", en: "Where is the longer pause?" },
  pgStudyListen: { ru: "Послушать", en: "Listen" },
  pgStudyAudioWasIncompleteListenAgain: { ru: "Не удалось озвучить все слова. Послушайте ещё раз.", en: "Audio was incomplete. Listen again." },
  pgStudyAfterTheFirstWord: { ru: "После первого слова", en: "After the first word" },
  pgStudyAfterTheSecondWord: { ru: "После второго слова", en: "After the second word" },
  pgStudyClose: { ru: "Закрыть", en: "Close" },
  pgStudyOptionsAreShownInPinyin: { ru: "Ответы даны в пиньине.", en: "Options are shown in pinyin." },
  pgStudyCheckMyVocabulary: { ru: "Проверить словарный запас", en: "Check my vocabulary" },
  pgStudyQuestionsAboutTheMeaningOf: { ru: "8–24 вопроса на понимание слов из игр.", en: "8–24 questions about the meaning of words used in games." },
  pgStudyChooseASetManually: { ru: "Выбрать набор вручную", en: "Choose a set manually" },
  pgStudyOtherVocabularyTests: { ru: "Другие словарные тесты", en: "Other vocabulary tests" },
  pgStudyChooseAStartingSet: { ru: "Выберите стартовый набор", en: "Choose a starting set" },
  pgStudyCorrectByGroup: { ru: "Верных ответов по группам: {value1}", en: "Correct by group: {value1}" },
  pgStudyRecommended: { ru: "рекомендовано", en: "recommended" },
  pgStudyWordRecognition: { ru: "Распознавание слов", en: "Word recognition" },
  pgStudyItemsDistinguishRealWordsFrom: { ru: "60 заданий: отличить реальные слова от вымышленных.", en: "60 items: distinguish real words from invented ones." },
  pgStudyTypeWordsFromOpenvltMaterials: { ru: "Вписать слова по материалам OpenVLT", en: "Type words from OpenVLT materials" },
  pgStudyPsygamesExerciseRecallEnglishWords: { ru: "Восстановить пропущенное английское слово.", en: "PsyGames exercise: recall English words in sentences." },
  pgStudyBasicWords: { ru: "Базовые слова", en: "Basic words" },
  pgStudyIKnowTheBasics: { ru: "База уже знакома", en: "I know the basics" },
  pgStudyLessCommonWords: { ru: "Менее частотные слова", en: "Less common words" },
  pgStudyAllSetsUnlocked: { ru: "Все наборы открыты", en: "All sets unlocked" },
  pgStudyNextSet: { ru: "{value1} · До перехода: {value2}/{value3}", en: "{value1} · Next set: {value2}/{value3}" },
  pgStudyFromOpenvltMaterials: { ru: "По материалам OpenVLT", en: "From OpenVLT materials" },
  pgStudyPsygamesVocabularyCheck: { ru: "Проверка слов PsyGames", en: "PsyGames vocabulary check" },
  pgStudyTypeTheWord: { ru: "Введите слово", en: "Type the word" },
  pgStudyAnswer: { ru: "Ответить", en: "Answer" },
  pgStudyIDonTKnow: { ru: "Не знаю", en: "I don’t know" },
  pgStudyNoWordsFitThisRound: { ru: "Нет подходящих слов для этой партии. Попробуйте другую игру или вернитесь к повтору позже.", en: "No words fit this round. Try another game or come back for reviews later." },
  anagramCourseEnd: { ru: "Вы дошли до конца доступной части курса. Продолжение появится вместе с новыми словарями.", en: "You've reached the end of the available part of this course. More levels will arrive with new word banks." },
  pgStudyCouldNotOpenTheVocabulary: { ru: "Не удалось открыть словарь. Попробуйте ещё раз.", en: "Could not open the vocabulary. Try again." },
  pgStudyCheckYourVocabularyOrChoose: { ru: "Проверьте словарный запас или выберите стартовый набор.", en: "Check your vocabulary or choose a starting set." },
  pgStudyChooseALanguage: { ru: "Выбрать язык", en: "Choose a language" },
  pgStudyMyVocabulary: { ru: "Мой словарь", en: "My vocabulary" },
  pgStudyTrialsDistinguishRealWordsFrom: { ru: "60 заданий: отличите реальные слова от вымышленных. Написание видно 2 секунды, ответить можно после этого. Тест работает без интернета.", en: "60 trials: distinguish real words from invented ones. Each word is visible for 2 seconds. You can answer after it disappears. Works offline." },
  pgStudyCouldNotLoadTheItems: { ru: "Не удалось загрузить задания. Попробуйте ещё раз.", en: "Could not load the items. Try again." },
  pgStudyCorrectOf2: { ru: "Верно: {value1} из {value2}", en: "Correct: {value1} of {value2}" },
  pgStudyRealWordsInventedWords: { ru: "Реальные слова: {value1}/{value2}\nВымышленные слова: {value3}/{value2}", en: "Real words: {value1}/{value2}\nInvented words: {value3}/{value2}" },
  pgStudyTheResultShowsWordRecognition: { ru: "Результат показывает точность распознавания слов. Стартовый набор можно выбрать вручную или подобрать по словарю PsyGames.", en: "The result shows word recognition accuracy. Choose a starting set manually or find one using the PsyGames dictionary." },
  pgStudyFindAPsygamesSet: { ru: "Подобрать набор PsyGames", en: "Find a PsyGames set" },
  pgStudyRealWord: { ru: "Реальное слово", en: "Real word" },
  pgStudyInventedWord: { ru: "Вымышленное слово", en: "Invented word" },
  pgStudyLearning: { ru: "Знакомлюсь", en: "Learning" },
  pgStudyRemembered: { ru: "Уверенно вспоминаю", en: "Remembered" },
  pgStudyDueForReview: { ru: "Пора повторить", en: "Due for review" },
  pgStudyNewToday: { ru: "Новых сегодня: {value1}/{value2}", en: "New today: {value1}/{value2}" },
  pgStudyAfterAtLeastAWeek: { ru: "Через неделю и позже вспомнили {value1} из {value2} проверенных слов.", en: "After at least a week, you recalled {value1} of {value2} tested words." },
  pgStudyThereAreNoPhrasesWith: { ru: "Пока нет фраз с доступными словами для этого языка.", en: "There are no phrases with available words for this language yet." },
  pgStudyPractice: { ru: "Тренировка", en: "Practice" },
  pgStudyAWordDidNotPlay: { ru: "Одно из слов не прозвучало. Прослушайте ряд ещё раз.", en: "A word did not play. Listen to the sequence again." },
  pgStudyReferenceLanguage: { ru: "Язык перевода: {value1}", en: "Reference language: {value1}" },
  pgStudyTheRoundUsesWordsFrom: { ru: "Слова для партии подбираются из вашего набора.", en: "The round uses words from your starting set and reviews." },
  pgStudyOneMeaningInYourReference: { ru: "Одно значение на опорном и двух изучаемых языках.", en: "One meaning in your reference language and two study languages." },
  pgStudyFourWordsShareCornersThe: { ru: "Четыре слова делят углы. Стрелки показывают, откуда читать каждую сторону.", en: "Four words share corners. The arrows show where to start reading each side." },
  pgStudyTheseWordsHaveNoShared: { ru: "У этих слов нет общих начал или окончаний. Начнём с самых коротких и соберём каждое отдельно.", en: "These words have no shared beginnings or endings. Start with the shortest and build each one separately." },
  pgStudyRetryLoading: { ru: "Повторить загрузку", en: "Retry loading" },
  pgStudyStartTest: { ru: "Начать тест", en: "Start test" },
  pgStudyBackToStartingSets: { ru: "К выбору набора", en: "Back to starting sets" },
  settingsTrainingProfile: { ru: "Режим тренировки", en: "Training profile" },
  settingsSoundHaptics: { ru: "Звук и вибрация", en: "Sound & haptics" },
  settingsVoice: { ru: "Голос", en: "Voice" },
  settingsVoiceCoach: { ru: "Тренер", en: "Coach" },
  settingsVoiceArcade: { ru: "Аркадный диктор", en: "Arcade announcer" },
  settingsVoiceOff: { ru: "Без голоса", en: "No voice" },
  settingsLanguageAccess: { ru: "Язык и доступность", en: "Language & accessibility" },
  settingsCloudBackups: { ru: "Облако и резервные копии", en: "Cloud & backups" },
  settingsHelpAbout: { ru: "Помощь и о приложении", en: "Help & about" },
  settingsOn: { ru: "Вкл.", en: "On" },
  settingsOff: { ru: "Выкл.", en: "Off" },
  settingsPersonalize: { ru: "Персонализация", en: "Personalize" },
  settingsSynapseSummary: { ru: "Показ, движение, размер", en: "Visibility, movement, size" },
  settingsDataSupport: { ru: "Данные и поддержка", en: "Data & support" },
  settingsHelpSummary: { ru: "Обучение, отзывы, обновления", en: "Tutorial, feedback, updates" },
  settingsPresetCount: { ru: "Все пресеты: {n}", en: "All {n} presets" },
  settingsCustomize: { ru: "Настроить палитру", en: "Customize palette" },
  settingsTransferOptions: { ru: "Другие способы переноса", en: "More transfer options" },
  settingsOwnerTools: { ru: "Инструменты владельца", en: "Owner tools" },
  gemPaletteTitle: { ru: "Палитра кристаллов", en: "Crystal palette" },
  gemPaletteEnabled: { ru: "Использовать цвета кристаллов", en: "Use crystal colours" },
  gemPaletteHint: { ru: "Меняет шапки, навигацию и фон вкладок «Авроры». Цвета заданий и светлая или тёмная тема не меняются.", en: "Changes Aurora headers, navigation, and tab backgrounds. Game colours and the light or dark theme stay unchanged." },
  gemPaletteHue: { ru: "Оттенок", en: "Hue" },
  gemPaletteLightness: { ru: "Светлота", en: "Lightness" },
  gemPaletteSaturation: { ru: "Насыщенность", en: "Saturation" },
  gemPaletteGlow: { ru: "Свечение", en: "Glow" },
  gemPaletteBackground: { ru: "Оттенок фона", en: "Background hue" },
  gemPaletteCustom: { ru: "Свой вариант", en: "Custom" },
  gemPaletteUnavailable: { ru: "Кристальное оформление недоступно. Сохраняется прежний дизайн.", en: "Crystal rendering is unavailable. The existing design remains active." },
  gemPaletteSaveError: { ru: "Не удалось сохранить. Повторите попытку.", en: "Could not save. Please try again." },
  gemDiamond: { ru: "Светлый бриллиант", en: "Light diamond" },
  gemBlackDiamond: { ru: "Чёрный бриллиант", en: "Black diamond" },
  gemPinkDiamond: { ru: "Бледно-розовый бриллиант", en: "Pale pink diamond" },
  gemSapphire: { ru: "Сапфир", en: "Sapphire" },
  gemRuby: { ru: "Рубин", en: "Ruby" },
  gemAmethyst: { ru: "Аметист", en: "Amethyst" },
  sudokuSupportTitle: { ru: 'Поддержка прогресса Судоку', en: 'Sudoku progress support' },
  sudokuSupportExplanation: { ru: 'Отдельное добровольное разрешение на 24 часа для выбранного режима Судоку. Поддержка увидит почту аккаунта, режим и текущий уровень, но не доску, баллы, покупки или питомца. Исправление можно получить здесь без файлов и кодов; оно только открывает уровень, не засчитывая победу.', en: 'Separate, optional 24-hour permission for the selected Sudoku mode. Support can see your account email, mode and current level, but not your board, points, purchases or pet. Receive fixes here without files or codes; a fix only unlocks a level and does not record a win.' },
  sudokuSupportProfile: { ru: 'Профиль-режим: {profile}', en: 'Play profile: {profile}' },
  sudokuSupportRoad: { ru: 'Режим Судоку', en: 'Sudoku mode' },
  sudokuSupportSignIn: { ru: 'Сначала войдите в аккаунт и включите облачное сохранение.', en: 'Sign in and enable cloud backup first.' },
  sudokuSupportEnable: { ru: 'Разрешить поддержку этого режима на 24 часа', en: 'Allow support for this mode for 24 hours' },
  sudokuSupportUntil: { ru: 'Разрешение действует до {time}', en: 'Permission expires at {time}' },
  sudokuSupportRevoke: { ru: 'Отозвать разрешение', en: 'Revoke permission' },
  sudokuSupportRefresh: { ru: 'Проверить исправления', en: 'Check for fixes' },
  sudokuSupportNoChanges: { ru: 'Исправлений для этого режима пока нет.', en: 'No fixes for this mode yet.' },
  sudokuSupportTarget: { ru: 'Открыть уровень не ниже {level}', en: 'Unlock at least level {level}' },
  sudokuSupportApply: { ru: 'Применить исправление', en: 'Apply fix' },
  sudokuSupportApplied: { ru: 'Исправление применено', en: 'Fix applied' },
  sudokuSupportError: { ru: 'Действие не подтверждено. Проверьте соединение и разрешение, затем повторите. Не начинайте новую партию, пока незавершённое исправление не будет восстановлено.', en: 'Action not confirmed. Check your connection and permission, then retry. Do not start another game until any interrupted fix has recovered.' },
  sudokuSupportSavedTitle: { ru: 'Есть сохранённая партия', en: 'A saved game exists' },
  sudokuSupportSavedHint: { ru: 'Чтобы открыть исправленный уровень, нужно начать новую доску. Текущая партия будет сохранена в локальной резервной записи; её удаление из продолжения требует вашего согласия. Победы и награды не добавляются.', en: 'Opening the corrected level requires a new board. The current game will be preserved in a local safety record; removing it from Continue requires your approval. No wins or rewards are added.' },
  sudokuSupportRestart: { ru: 'Сохранить копию и открыть новую доску', en: 'Keep a safety copy and open a new board' },
  cloudPilotDeleteAccount: { ru: "Удалить общий аккаунт", en: "Delete shared account" },
  cloudPilotDeleteAccountWarning: { ru: "Это навсегда удалит ваш общий аккаунт и облачные копии в PsyGames, Smart Alarm, Chess & Go и TypeFree. Локальный прогресс на ваших устройствах сохранится. В других приложениях потребуется войти снова. Это действие нельзя отменить.", en: "This permanently deletes your shared account and cloud copies across PsyGames, Smart Alarm, Chess & Go and TypeFree. Local progress on your devices stays. You will need to sign in again in the other apps. This cannot be undone." },
  cloudPilotAccountDeleteError: { ru: "Удаление аккаунта не подтверждено. Локальный прогресс в безопасности. Войдите снова, прежде чем повторить попытку.", en: "Account deletion was not confirmed. Local progress is safe. Sign in again before retrying." },
  cloudPilotTitle: { ru: "Облачное сохранение", en: "Cloud backup" },
  cloudPilotTest: { ru: "По желанию · PsyGames", en: "Optional · PsyGames" },
  cloudPilotOn: { ru: "Облачное сохранение включено", en: "Cloud backup is on" },
  cloudPilotLocal: { ru: "Данные остаются на устройстве", en: "Data stays on this device" },
  cloudPilotLocalHint: { ru: "Без интернета игры работают как обычно. Отключение облака не удаляет прогресс.", en: "Games keep working offline. Turning cloud backup off does not delete progress." },
  cloudPilotBegin: { ru: "Настроить облачное сохранение", en: "Set up cloud backup" },
  cloudPilotIncluded: { ru: "Сохраняем настройки, прогресс и историю игр, достижения, имя и вид питомца, покупки за игровые баллы, баллы и бонусы.", en: "We save settings, game progress and history, achievements, your pet’s name and appearance, purchases with earned points, points and bonuses." },
  cloudPilotExcluded: { ru: "Не отправляем фото, дневник, набранный текст или данные других приложений. Вход ещё не разрешает загрузку прогресса: сначала вы увидите историю и подтвердите выбор.", en: "We do not send photos, diaries, typed text or other apps’ data. Signing in does not authorize progress uploads: review your history and confirm first." },
  cloudPilotAgree: { ru: "Согласен, перейти ко входу", en: "I agree, continue to sign in" },
  cloudPilotEmail: { ru: "Электронная почта", en: "Email address" },
  cloudPilotSend: { ru: "Отправить ссылку для входа", en: "Send sign-in link" },
  feedbackSendingProgress: { ru: "Отправляем… {n} с", en: "Sending… {n}s" },
  feedbackSendingSlow: { ru: "Снимок экрана и запись уходят на сервер — обычно до 10 секунд. Не закрывайте окно.", en: "Uploading the screenshot and recording — usually up to 10 seconds. Please keep this open." },
  cloudPilotLinkSent: { ru: "Запрос принят. Откройте ссылку из письма на этом устройстве. Прогресс ещё не загружается.", en: "Request accepted. Open the email link on this device. Progress is not being uploaded yet." },
  cloudPilotHistory: { ru: "Выберите, какую историю использовать", en: "Choose which history to use" },
  cloudPilotHistoryHint: { ru: "Можно включить сохранение местной истории или сначала просмотреть облачную копию. При конфликте потребуется ваш выбор; баллы не складываются.", en: "You can enable backup of local history or preview a cloud copy first. Conflicts require your choice; balances are never added together." },
  cloudPilotNoCopies: { ru: "Облачных копий пока нет", en: "No cloud copies yet" },
  cloudPilotEnable: { ru: "Сохранять мою местную историю в облаке", en: "Back up my local history to the cloud" },
  cloudPilotSave: { ru: "Сохранить сейчас", en: "Back up now" },
  cloudPilotKeepLocal: { ru: "Сохранить местную историю новой копией", en: "Save local history as a new copy" },
  cloudPilotRestorePreview: { ru: "В копии {n} записей настроек и прогресса. Восстановление заменит местную историю целиком, не складывая баллы. Перед заменой сохраняется локальная резервная копия.", en: "This copy contains {n} settings and progress entries. Restoring replaces local history without adding balances. A local safety copy is saved before replacement." },
  cloudPilotRestore: { ru: "Подготовить восстановление после перезапуска", en: "Prepare restore for restart" },
  cloudPilotRestart: { ru: "Восстановление подготовлено, но ещё не применено. Закройте и снова откройте приложение, чтобы завершить. Не начинайте новую игру до завершения.", en: "Restore is prepared but not applied yet. Close and reopen the app to finish. Do not start a new game until it completes." },
  cloudPilotOff: { ru: "Отключить облако и оставить данные на устройстве", en: "Turn cloud off and keep data on this device" },
  cloudPilotSignOut: { ru: "Выйти из аккаунта в этом приложении", en: "Sign out of this app" },
  cloudPilotDelete: { ru: "Удалить облачные копии PsyGames", en: "Delete PsyGames cloud copies" },
  cloudPilotDeleteWarning: { ru: "Это необратимо удалит облачные копии только PsyGames. Местный прогресс и общий аккаунт не удаляются.", en: "This permanently deletes PsyGames cloud copies only. Local progress and your shared account are not deleted." },
  cloudPilotConflict: { ru: "В облаке есть другая версия. Просмотрите её или явно выберите сохранение местной истории новой копией.", en: "The cloud has a different version. Preview it or explicitly choose to save local history as a new copy." },
  cloudPilotError: { ru: "Не удалось завершить действие. Местный прогресс сохранён; проверьте соединение и повторите.", en: "Could not complete this action. Local progress is safe; check your connection and try again." },
  cloudPilotEmailInvalid: { ru: "Введите корректный адрес электронной почты", en: "Enter a valid email address" },
  cloudPilotVersion: { ru: "Копия {n} · {date}", en: "Copy {n} · {date}" },
  switcherProfileGames: { ru: "Тренажёров в профиле: {n}", en: "Exercises in this profile: {n}" },
  theme_selection: { ru: 'Тема оформления', en: 'Appearance' },
  ui_template_title: { ru: 'Шаблон интерфейса', en: 'Interface template' },
  ui_template_hint: { ru: 'Аврора — первый этап нового оформления, пока без перестройки экранов. Тема, профиль и прогресс сохраняются.', en: 'Aurora is the first styling step, not a full screen redesign yet. Your appearance mode, profile and progress are preserved.' },
  theme_light: { ru: 'Светлая', en: 'Light' },
  theme_dark: { ru: 'Тёмная', en: 'Dark' },
  theme_system: { ru: 'Как в системе', en: 'System' },
  theme_profile: { ru: 'По профилю', en: 'Profile default' },

  // Home — hero cards (complexes) + header
  homeSwitchHint: { ru: 'нажми на чип чтобы сменить профиль', en: 'tap the chip to switch profile' },
  a11ySwitchProfile: { ru: 'Сменить профиль', en: 'Switch profile' },
  complexWarmup: { ru: 'ЗАРЯДКА', en: 'WARM-UP' },
  complexEvening: { ru: 'ПЕРЕД СНОМ', en: 'BEFORE SLEEP' },
  complexAssessment: { ru: 'ОЦЕНКА', en: 'ASSESSMENT' },
  seriesGroup: { ru: 'Серии', en: 'Series' },
  seriesBlocksMeta: { ru: 'Три правила подряд на одном поле', en: 'Three rules in a row on one field' },
  seriesBlocksCount: { ru: 'Блоков', en: 'Blocks' },
  seriesGroupNote: { ru: 'Набор упражнений подряд с одним итогом', en: 'A fixed run of exercises with a single result' },
  seriesFixedNote: { ru: 'Состав неизменен — иначе замеры несравнимы', en: 'Fixed set — otherwise measurements can’t be compared' },
  // Свои серии («поток») — заводятся в редакторе плейлистов и назначаются профилю файлом.
  ownSeriesGroup: { ru: 'Свои серии', en: 'Your series' },
  ownSeriesGroupNote: { ru: 'Поток: одно умение подряд, 5–15 минут', en: 'Flow: one skill in a row, 5–15 min' },
  ownSeriesMeta: { ru: 'Свой набор из файла настроек', en: 'Your own set from the settings file' },
  restDay: { ru: 'Сегодня набора нет', en: 'No set today' },
  fractalTitle: { ru: 'Фрактальная судоку', en: 'Fractal Sudoku' },
  fractalDesc: { ru: 'За каждой клеткой верхней сетки спрятана целая судоку', en: 'Behind every cell of the top grid hides a whole sudoku' },
  // ⚠️ ЧИСЛО ЗДЕСЬ НЕ ЗАШИВАТЬ. Порог открытия растёт с уровнем (fractalLevels.ts):
  // было «до 17 верных клеток», и на верхних уровнях описание врало про механику —
  // ровно как правила маджонга объясняли три слоя, когда выкладывалось четыре.
  fractalHowTo: { ru: "Это судоку из судоку: решается снизу вверх, за три шага. 1) Открой любую нижнюю сетку и реши в ней столько клеток, сколько просит счётчик на её плитке. 2) Счётчик набран — сетка отдаёт свою цифру наверх, в корневую сетку (цифра остаётся видна на плитке). 3) Когда все девять сеток отдали цифры, дорешай корень как обычную судоку. Порталы ⇄ связывают две сетки общей цифрой: застрял в одной — зайди в парную.", en: "It is a sudoku made of sudokus: solve it bottom-up, in three steps. 1) Open any lower grid and solve as many cells as its tile counter asks. 2) Counter reached — the grid sends its digit up into the root grid (the digit stays visible on the tile). 3) Once all nine grids have sent their digits, finish the root like a normal sudoku. Portals ⇄ link two grids with a shared digit: stuck in one — enter its twin." },
  fractalRoot: { ru: 'Корневая сетка', en: 'Root grid' },
  fractalChildren: { ru: 'Нижние сетки', en: 'Lower grids' },
  fractalChildN: { ru: 'Сетка', en: 'Grid' },
  fractalOpened: { ru: 'Открыто', en: 'Opened' },
  fractalToUnlock: { ru: 'до открытия', en: 'to unlock' },
  fractalFeedHint: { ru: 'Подсвеченная клетка в центре — та самая цифра, которая уйдёт в корневую сетку', en: 'The highlighted centre cell is the digit that will move up into the root grid' },
  fractalLinkHint: { ru: 'подсвеченная клетка корня: реши эту сетку — её цифра встанет туда. Коснись клетки ещё раз, чтобы открыть сетку', en: 'the highlighted root cell: solve this grid and its digit lands there. Tap the cell again to open the grid' },
  fractalLinkHintDone: { ru: 'эта сетка уже отдала свою цифру в подсвеченную клетку. Коснись клетки ещё раз, чтобы открыть сетку', en: 'this grid has already sent its digit into the highlighted cell. Tap the cell again to open the grid' },
  sudokuFractalDeepIntroDesc: { ru: 'Судоку, вложенная в судоку до трёх слоёв. Проваливайся по пунктирным клеткам до самого дна и решай там: цифры всплывают наверх слой за слоем. Дорешай корневую сетку — победа. Партия сохраняется сама.', en: 'A sudoku nested in a sudoku up to three layers deep. Dive through the dashed cells to the very bottom and solve there: digits float up layer by layer. Finish the root grid to win. The game saves itself.' },
  deepTitle: { ru: 'Фрактал: Бездна', en: 'Fractal: The Abyss' },
  deepDesc: { ru: 'Судоку в судоку в судоку — марафон вглубь', en: 'Sudoku inside sudoku inside sudoku — a marathon into the deep' },
  deepHowTo: { ru: 'Первая сетка — вершина. Под пунктирными клетками спрятаны свои судоку: проваливайся вниз до дна, решай листья — цифры всплывают наверх. Дорешай корневую — победа. Партия длинная и сохраняется сама: возвращайся в любой момент.', en: 'The first grid is the top. Dashed cells hide their own sudokus: dive down to the bottom, solve the leaves — digits float up. Finish the root grid to win. The game is long and saves itself: come back anytime.' },
  deepPreset_scout: { ru: 'Разведка', en: 'Scouting' },
  deepPresetDesc_scout: { ru: '2 слоя, девять нижних сеток — попробовать механику', en: '2 layers, nine lower grids — a taste of the mechanic' },
  deepPreset_trek: { ru: 'Экспедиция', en: 'Expedition' },
  deepPresetDesc_trek: { ru: '3 слоя, по двенадцать сеток под узлом — на несколько вечеров', en: '3 layers, twelve grids per node — several evenings' },
  deepPreset_abyss: { ru: 'Бездна', en: 'The Abyss' },
  deepPresetDesc_abyss: { ru: '3 слоя, пазл под каждой пустой клеткой — марафон на недели', en: '3 layers, a puzzle under every empty cell — a weeks-long marathon' },
  deepPuzzles: { ru: 'пазлов', en: 'puzzles' },
  deepWon: { ru: 'Корень собран!', en: 'The root is complete!' },
  deepLost: { ru: 'Партия закрыта', en: 'Game closed' },
  deepDiveHint: { ru: 'Пунктирная клетка — вход во вложенную судоку: коснись, чтобы провалиться', en: 'A dashed cell is a door into a nested sudoku: tap to dive in' },
  deepLeafHint: { ru: 'Это дно. Реши сетку до порога — центральная цифра всплывёт наверх', en: 'This is the bottom. Solve the grid to its threshold — the centre digit floats up' },
  deepSpice: { ru: 'Приправа глубины', en: 'Spice of the deep' },
  deepSpiceDesc: { ru: 'На нижнем слое появятся термометры и клетки-суммы, а подсказок станет меньше', en: 'The bottom layer gets thermometers and sum cages, and fewer given digits' },
  deepSpiceRuleThermo: { ru: 'Термометр: от колбы цифры растут — каждая следующая больше предыдущей', en: 'Thermometer: digits grow from the bulb — each next one is larger' },
  deepSpiceRuleCage: { ru: 'Термометр растёт от колбы; цифры цветной группы дают её сумму и не повторяются', en: 'Digits grow from the bulb; a coloured cage sums to its clue with no repeats' },
  deepEntryHint: { ru: 'Их масштаб: тысячи вложенных сеток, партия на недели', en: 'Full scale: thousands of nested grids, a weeks-long game' },
  fractalPortal: { ru: 'Портал', en: 'Portal' },
  fractalPortals: { ru: 'Порталы', en: 'Portals' },
  fractalPortalGo: { ru: 'В сетку', en: 'Go to grid' },
  fractalPortalHint: { ru: 'Клетка с кольцом — одна и та же в двух сетках сразу. Порознь ни одна из них цифру не выдаёт: сузьте кандидатов здесь, сузьте там — ответ даст пересечение.', en: 'A ringed cell is one and the same cell in two grids at once. Neither grid names its digit alone: narrow the candidates here, narrow them there, and the answer is what both allow.' },
  fractalRedDigit: { ru: 'Красная цифра — ошибка: такая уже стоит в этой строке, столбце или квадрате. Она остаётся на доске, чтобы было видно, что исправить.', en: 'A red digit is a mistake: the same one already stands in this row, column or box. It stays on the board so you can see what to fix.' },
  fractalUndecided: { ru: 'Здесь задача пока не определена: цифра не нарушает ни одного правила, но и не выводится. Это не ошибка — сначала разрешите портал.', en: 'This cell is not decided yet: the digit breaks no rule, but it does not follow either. That is not a mistake — resolve the portal first.' },
  fractalSolutionAskChild: { ru: "Показать ответ этой нижней сетки? Уровень за партию не засчитается, но и не понизится.", en: "Show the answer to this lower grid? The level won't count for this game, but it won't drop either." },
  fractalSolutionAskAll: { ru: "Показать ответ всей судоку? Партия закончится разбором: уровень не засчитается, но и не понизится.", en: "Show the answer to the whole sudoku? The game ends as a review: the level won't count, but it won't drop either." },
  fractalSolutionUsed: { ru: "Решение показано — уровень за эту партию не засчитается.", en: "Solution shown — the level won't count for this game." },
  fractalPortalRule: { ru: 'С шестого уровня появляются порталы: пара клеток из РАЗНЫХ нижних сеток — на деле одна клетка. Ни одна из двух сеток не решается сама по себе; цифру даёт только то, что обе про неё допускают. Это вывод, которого нет ни в одном из пазлов по отдельности.', en: 'From level six portals appear: a pair of cells in DIFFERENT lower grids is really one cell. Neither of the two grids can be solved on its own; the digit comes only from what both of them allow. That is an inference neither puzzle holds by itself.' },
  ctaStart: { ru: 'СТАРТ', en: 'START' },
  // Карточка зарядки ведёт на ВЫБОР набора, а не запускает его. Подпись «СТАРТ»
  // обещала запуск — Валя об этом и писала: «заходишь в „не спится“, а там все
  // зарядки». Обещание кнопки должно совпадать с тем, что произойдёт.
  ctaChoose: { ru: 'ВЫБРАТЬ', en: 'CHOOSE' },
  ctaRepeat: { ru: 'ПОВТОР', en: 'REPEAT' },
  ctaWait: { ru: 'ЖДЁМ', en: 'WAIT' },
  unitGame: { ru: 'игра', en: 'game' },
  unitGames: { ru: 'игр', en: 'games' },
  unitMin: { ru: 'мин', en: 'min' },
  unitDayShort: { ru: 'д', en: 'd' },
  calm: { ru: 'спокойно', en: 'calm' },
  assessmentMeta: { ru: '12 тестов · ~12 мин', en: '12 tests · ~12 min' },
  finBrainMeta: { ru: 'Iowa→BART→PRL · ~25 мин', en: 'Iowa→BART→PRL · ~25 min' },

  // Profiles — display_name + description (consumed via t('profileName_'+id) / t('profileDesc_'+id))
  /**
   * ⚠️ Витрина свежего. Ключи заведены НЕ сразу: профиль сперва был скрыт из
   * выбора (`tier: 'owner'`), и его подписи никто не запрашивал. Как только он
   * стал виден, человек увидел на карточке сырые `profileName_whatsnew` —
   * ровно та беда, из-за которой существует гейт битых вызовов словаря.
   */
  profileName_whatsnew: { ru: 'Новинки', en: 'What\'s new' },
  profileDesc_whatsnew: { ru: 'Новое и обновлённое за 3 месяца', en: 'New and reworked over 3 months' },
  profileName_odv999: { ru: 'ODV999', en: 'ODV999' },
  profileDesc_odv999: { ru: 'Все игры ({n}) · Зарядка · Financial · Assessment', en: 'All {n} games · Warm-up · Financial · Assessment' },
  profileName_chess: { ru: 'Шахматист', en: 'Chess Player' },
  profileDesc_chess: { ru: 'Расчёт ходов · spatial · sustained attention', en: 'Move calculation · spatial · sustained attention' },
  profileName_kids: { ru: 'Дети 7+', en: 'Kids 7+' },
  profileDesc_kids: { ru: 'Память, счёт и первые головоломки для детей от 7 лет', en: 'Memory, counting and first puzzles for ages 7+' },
  profileName_preschool: { ru: 'Дети 4–6', en: 'Kids 4–6', es: 'Niños 4–6', de: 'Kinder 4–6', zh: '儿童 4–6 岁', hi: 'बच्चे 4–6', pt: 'Crianças 4–6', fr: 'Enfants 4–6', it: 'Bambini 4–6', ja: '子ども 4〜6歳', ko: '어린이 4–6세', ar: 'الأطفال 4–6' },
  profileDesc_preschool: { ru: 'Цвета, формы и память: первые игры без чтения и счёта', en: 'Colors, shapes and memory: first games without reading or counting', es: 'Colores, formas y memoria: primeros juegos sin leer ni contar', de: 'Farben, Formen und Gedächtnis: erste Spiele ohne Lesen oder Zählen', zh: '颜色、形状和记忆：无需识字或数数的入门游戏', hi: 'रंग, आकार और याददाश्त: बिना पढ़े या गिने शुरुआती खेल', pt: 'Cores, formas e memória: primeiros jogos sem ler nem contar', fr: 'Couleurs, formes et mémoire : des premiers jeux sans lire ni compter', it: 'Colori, forme e memoria: primi giochi senza leggere o contare', ja: '色、形、記憶：読み書きや計算なしで遊べる入門ゲーム', ko: '색, 모양과 기억력: 읽기나 숫자 세기 없이 시작하는 게임', ar: 'الألوان والأشكال والذاكرة: ألعاب أولى لا تتطلب القراءة أو العد' },
  profileName_vasilyeva: { ru: 'Скорочтение', en: 'Speed Reading' },
  profileDesc_vasilyeva: { ru: 'Поле зрения · скорость глаз · удержание текста', en: 'Visual field · eye speed · text retention' },
  profileName_nzt48: { ru: 'NZT-48', en: 'NZT-48' },
  profileDesc_nzt48: { ru: 'Полная батарея префронталки · максимум', en: 'Full prefrontal battery · maximum' },
  // «FREE» обещало, что где-то есть платное — а платный проект отложен. Ещё
  // хуже, что оно читалось как «урезанная проба»: набор из 9 тренажёров не
  // урезан, он подобран. Вываливать человеку все 60 сразу нельзя — он уйдёт и
  // не вернётся, поэтому 9-10 в профиле это норма, а не ограничение.
  profileName_free: { ru: 'Стандарт', en: 'Standard' },
  profileDesc_free: { ru: 'Универсальный порядок игр, подборка зарядок и базовое оформление.', en: 'A general-purpose game order, workout selection and default appearance.' },
  profileName_drivers: { ru: 'Реакция', en: 'Reaction' },
  profileDesc_drivers: { ru: 'Решения за секунды · для тех у кого цена ошибки = жизнь', en: 'Split-second decisions · when the cost of error is life' },
  profileName_seniors: { ru: '50+ Активный ум', en: '50+ Active Mind' },
  profileDesc_seniors: { ru: 'Память · скорость обработки · внимание', en: 'Memory · processing speed · attention' },
  profileName_execs: { ru: 'Предприниматели', en: 'Entrepreneurs' },
  profileDesc_execs: { ru: 'Решения под давлением · risk · WM · flexibility', en: 'Decisions under pressure · risk · WM · flexibility' },
  profileName_students: { ru: 'Студенты', en: 'Students' },
  profileDesc_students: { ru: 'Фокус · память · скорость · ЕГЭ / GMAT / GRE / IELTS', en: 'Focus · memory · speed · SAT / GMAT / GRE / IELTS' },
  profileName_women: { ru: 'Микро-релакс', en: 'Micro-relax' },
  profileDesc_women: { ru: 'Профиль для женщин: свой порядок рекомендаций игр, подборка зарядок и оформление.', en: 'A profile for women with its own game recommendations, workout selection and appearance.' },
  profileName_polyglot: { ru: 'Языки / Полиглот', en: 'Languages / Polyglot' },
  profileDesc_polyglot: { ru: 'Под языки: вербальная память · ассоциации · беглость · скрипты', en: 'For languages: verbal memory · associations · fluency · scripts' },
  switcherIntro: { ru: 'У каждого профиля свой набор тренажёров и плейлист зарядки.', en: 'Each profile has its own set of games and warm-up playlist.' },

  // Navigation
  home: { ru: 'Главная', en: 'Home' },
  statistics: { ru: 'Статистика', en: 'Statistics' },
  settings: { ru: 'Настройки', en: 'Settings' },
  directionPadShow: { ru: "Показывать кнопки направлений", en: "Show direction buttons" },
  directionPadRequired: { ru: "Здесь кнопки нужны для ответа", en: "These buttons are needed to answer" },
  directionPadSwipeLine: { ru: "Смахните по строке или столбцу, чтобы сдвинуть их", en: "Swipe on a row or column to slide it" },
  directionPadUp: { ru: "Вверх", en: "Up" },
  directionPadDown: { ru: "Вниз", en: "Down" },
  directionPadUpLeft: { ru: "Вверх-влево", en: "Up-left" },
  directionPadUpRight: { ru: "Вверх-вправо", en: "Up-right" },
  directionPadDownLeft: { ru: "Вниз-влево", en: "Down-left" },
  directionPadDownRight: { ru: "Вниз-вправо", en: "Down-right" },
  
  // Games - новые описательные названия
  schulteTable: { ru: 'Шульте: внимание', en: 'Schulte: Attention' },
  wordPairs: { ru: 'Пары слов: память', en: 'Word Pairs: Memory' },
  mnemonics: { ru: 'Мнемоника: порядок', en: 'Mnemonics: Sequence' },
  counter: { ru: 'Считалка: счёт', en: 'Counter: Math' },
  proofreading: { ru: 'Корректура: фокус', en: 'Proofread: Focus' },
  targets: { ru: 'Мишени: реакция', en: 'Targets: Reaction' },
  quickCount: { ru: 'Быстрый счёт', en: 'Quick Count' },
  
  // Game descriptions
  schulteTableDesc: { ru: 'Поиск чисел от 1 до N', en: 'Find numbers from 1 to N' },
  wordPairsDesc: { ru: 'Запоминание пар слов', en: 'Memorize word pairs' },
  mnemonicsDesc: { ru: 'Слова и числа в порядке', en: 'Words and numbers in order' },
  counterDesc: { ru: 'Составление сумм X+Y=Z', en: 'Make sums X+Y=Z' },
  proofreadingDesc: { ru: 'Поиск заданных букв', en: 'Find specific letters' },
  targetsDesc: { ru: 'Реакция на цветные объекты', en: 'React to colored objects' },
  quickCountDesc: { ru: 'Сколько точек — без пересчёта', en: 'How many dots — no counting' },
  
  // Skills - что тренируем
  skillAttention: { ru: 'Тренируем: концентрацию', en: 'Training: concentration' },
  skillMemory: { ru: 'Тренируем: память', en: 'Training: memory' },
  skillSequence: { ru: 'Тренируем: запоминание', en: 'Training: memorization' },
  skillMath: { ru: 'Тренируем: устный счёт', en: 'Training: mental math' },
  skillFocus: { ru: 'Тренируем: внимательность', en: 'Training: attentiveness' },
  skillReaction: { ru: 'Тренируем: скорость реакции', en: 'Training: reaction speed' },
  trainingLabel: { ru: 'Что тренируем', en: 'What we train' },
  
  // Game Intro - detailed descriptions
  schulteIntroDesc: {
    ru: 'Нажимайте на символы по порядку — какой искать сейчас, показано в полосе сверху. Находите символы по порядку как можно быстрее. 5 модификаций под уровень нагрузки:\n\n• 🔢 Цифры 1→25 (классика, легче всего)\n• 🔢 Цифры 25→1 (обратный — сложнее)\n• 🔤 Буквы А→Я (тот же принцип на алфавите)\n• 🔤 Буквы Я→А (обратный алфавит — сложнее)\n• 🔀 1-А-2-Б-3-В (Шульте-Горбов: переключение между двумя последовательностями параллельно)\n\nЦветной режим добавляет визуальный шум для повышенной сложности. Упражнение расширяет периферическое зрение, ускоряет сканирование информации и тренирует устойчивое внимание.',
    en: 'Tap the symbols in order — the one to find now is shown in the bar at the top. Find symbols in order as fast as possible. 5 modifications for different challenge levels:\n\n• 🔢 Numbers 1→25 (classic, easiest)\n• 🔢 Numbers 25→1 (backward — harder)\n• 🔤 Letters A→Z (same principle, alphabet)\n• 🔤 Letters Z→A (backward alphabet — harder)\n• 🔀 1-A-2-B-3-C (Schulte-Gorbov: switching between two sequences in parallel)\n\nColor mode adds visual noise for extra challenge. Expands peripheral vision, speeds up information scanning, and trains sustained attention.'
  },
  wordPairsIntroDesc: { 
    ru: 'Запомните связи между словами, а затем восстановите пары. Тренирует ассоциативную память — способность связывать информацию между собой.', 
    en: 'Memorize connections between words, then restore the pairs. Trains associative memory — the ability to link information together.' 
  },
  mnemonicsIntroDesc: { 
    ru: 'Запомните последовательность слов или чисел в правильном порядке. Развивает рабочую память — способность удерживать информацию в уме.', 
    en: 'Memorize a sequence of words or numbers in the correct order. Develops working memory — the ability to hold information in mind.' 
  },
  counterIntroDesc: { 
    ru: 'Нажимайте на числа в сетке, пока их сумма не станет равна заданной. Найдите числа, сумма которых равна заданному числу. Тренирует устный счёт и способность быстро анализировать варианты.', 
    en: 'Tap numbers in the grid until they add up to the target. Find numbers that sum to the target. Trains mental arithmetic and the ability to quickly analyze options.' 
  },
  proofreadingIntroDesc: {
    ru: 'Два задания под одной карточкой, переключаются наверху.\n«Буквы» — корректурная проба: в плотной таблице символов надо найти все заданные и не пропустить ни одного. Чем дальше, тем больше поле и тем меньше времени на клетку.\n«Слова» — филворды: слова спрятаны в сетке ломаной змейкой, их надо обвести.\nОбщее у обоих одно — удержать внимание на однообразном материале. Игра смотрит на пропуски, а не на скорость.',
    en: 'Two tasks under one card, switched at the top.\n"Letters" is the proofreading task: find every target symbol in a dense grid and miss none. The further you go, the bigger the grid and the less time per cell.\n"Words" is a word-snake: words hide in the grid along a bending path and you trace them.\nWhat the two share is holding attention on monotonous material. The game watches what you miss, not how fast you go.'
  },
  targetsIntroDesc: {
    ru: 'Внизу вспыхивают цветные фигуры. Режима два, и задача в них РАЗНАЯ — переключатель на экране настройки.\n«Поле»: мишень — когда две фигуры из трёх одного цвета. Увидел — жми; все цвета разные — не жми.\n«Джокер»: мишень — когда среди фигур попадается цвет круга из ПРЕДЫДУЩЕГО показа. Его приходится держать в уме, так что здесь проверяется не только реакция, но и память на шаг назад.\nДороже всего обходится не «не успел», а нажатие на пустое: именно такие нажатия игра и считает.',
    en: 'Coloured shapes flash at the bottom. There are TWO modes and the task differs — switch them on the settings screen.\n"Field": a target is when two of the three shapes share a colour. See it, press it; all colours different, hands off.\n"Joker": a target is when the colour of the circle from the PREVIOUS round turns up among the shapes. You have to hold it in mind, so this one tests memory one step back as well as speed.\nThe costly mistake is not being late but pressing on nothing: those presses are what the game counts.'
  },
  quickCountIntroDesc: {
    ru: 'Когда точки исчезнут, нажмите кнопку с их числом внизу. На мгновение появятся точки — оцените их количество, не пересчитывая по одной. Тренирует восприятие количества (subitizing) — отдельный от арифметики навык мгновенной оценки числа объектов.',
    en: 'When the dots disappear, tap the button with their number below. Dots flash briefly — estimate how many without counting one by one. Trains numerosity perception (subitizing) — a skill distinct from arithmetic, the instant sense of quantity.'
  },
  quickCountLookHint: { ru: 'Смотри — не считай!', en: 'Look — don’t count!' },
  quickCountAnswerHint: { ru: 'Сколько было точек?', en: 'How many dots were there?' },
  benefitQuickCount1: { ru: 'Быстро оценивать количество на глаз (очередь, товары, люди)', en: 'Quickly judge quantities by eye (queues, goods, people)' },
  benefitQuickCount2: { ru: 'Развивает мгновенное восприятие, а не подсчёт', en: 'Develops instant perception, not counting' },
  benefitQuickCount3: { ru: 'Отдельный от арифметики навык — оценка, не вычисление', en: 'A skill distinct from arithmetic — estimation, not calculation' },

  // Benefits for each game
  benefitSchulte1: { ru: 'Быстрее читать тексты и документы', en: 'Read texts and documents faster' },
  benefitSchulte2: { ru: 'Лучше замечать детали в окружении', en: 'Notice details in your environment better' },
  benefitSchulte3: { ru: 'Эффективнее искать информацию', en: 'Search for information more efficiently' },
  
  benefitWordPairs1: { ru: 'Легче запоминать имена и лица', en: 'Remember names and faces more easily' },
  benefitWordPairs2: { ru: 'Лучше учить иностранные слова', en: 'Learn foreign words more effectively' },
  benefitWordPairs3: { ru: 'Быстрее находить связи между идеями', en: 'Find connections between ideas faster' },
  
  benefitMnemonics1: { ru: 'Запоминать списки покупок без записей', en: 'Remember shopping lists without notes' },
  benefitMnemonics2: { ru: 'Удерживать в памяти номера телефонов', en: 'Keep phone numbers in memory' },
  benefitMnemonics3: { ru: 'Лучше следить за порядком действий', en: 'Track sequences of actions better' },
  
  benefitCounter1: { ru: 'Быстрее считать в уме при покупках', en: 'Calculate faster when shopping' },
  benefitCounter2: { ru: 'Легче работать с числами и бюджетом', en: 'Work with numbers and budgets easier' },
  benefitCounter3: { ru: 'Принимать решения быстрее', en: 'Make decisions faster' },
  
  benefitProofreading1: { ru: 'Находить ошибки в текстах', en: 'Find errors in texts' },
  benefitProofreading2: { ru: 'Лучше концентрироваться на задачах', en: 'Focus better on tasks' },
  benefitProofreading3: { ru: 'Меньше отвлекаться на лишнее', en: 'Get distracted less by irrelevant things' },
  
  benefitTargets1: { ru: 'Быстрее реагировать за рулём', en: 'React faster while driving' },
  benefitTargets2: { ru: 'Лучше играть в спортивные игры', en: 'Play sports games better' },
  benefitTargets3: { ru: 'Принимать мгновенные решения', en: 'Make instant decisions' },

  // ───── New cognitive games ─────
  // N-back
  nBack: { ru: 'N-back: оперативная память', en: 'N-back: Working memory' },
  nBackDesc: { ru: 'Совпадает ли позиция вспышки с той, что была N шагов назад?', en: 'Does flash position match one from N steps back?' },
  nBackIntroDesc: {
    ru: '🧠 Классический тренажёр рабочей памяти (Jaeggi et al., 2008).\n\n📋 КАК ИГРАТЬ:\n• На сетке поочерёдно вспыхивают клетки\n• Запоминай где была вспышка N шагов назад\n• Когда текущая вспышка СОВПАДАЕТ по позиции с той что была N шагов назад → жми MATCH\n• Если не совпадает — ничего не жми, жди следующую\n\n🎯 ПРИМЕР при N=2 (запоминай позиции за 2 шага):\nШаг 1: вспышка слева-вверху  → жди\nШаг 2: вспышка справа        → жди\nШаг 3: вспышка слева-внизу   → СРАВНИ с шагом 1 (слева-вверху). НЕ совпадает → не жми\nШаг 4: вспышка справа        → СРАВНИ с шагом 2 (справа). СОВПАДАЕТ! → MATCH ✓\n\n💡 СТРАТЕГИЯ для новичков:\n• Начни с N=1 (запоминать только предыдущую вспышку) пока не освоишь ритм\n• Потом N=2, потом N=3. Выше N=4 — уже спорт высоких достижений\n• Не пытайся "вспомнить все шаги" — мозг ведёт скользящее окно автоматически\n• 15-20 минут в день, 3-4 недели → заметный прирост рабочей памяти',
    en: '🧠 A classic working memory trainer (Jaeggi et al., 2008).\n\n📋 HOW TO PLAY:\n• Cells flash on the grid one at a time\n• Remember the position N steps ago\n• When current flash MATCHES the position from N steps back → press MATCH\n• If it doesn\'t match — don\'t press, wait for next\n\n🎯 EXAMPLE for N=2 (track positions 2 steps back):\nStep 1: flash top-left   → wait\nStep 2: flash right      → wait\nStep 3: flash bottom-left → COMPARE with step 1 (top-left). Doesn\'t match → don\'t press\nStep 4: flash right      → COMPARE with step 2 (right). MATCH! → press ✓\n\n💡 STRATEGY for beginners:\n• Start with N=1 (track just the previous flash) until rhythm clicks\n• Then N=2, then N=3. Above N=4 is elite-level\n• Don\'t try to "remember all steps" — your brain runs a sliding window automatically\n• 15-20 min/day for 3-4 weeks → noticeable WM gains',
  },
  nLevelLabel: { ru: 'Глубина (N)', en: 'Depth (N)' },
  match: { ru: 'СОВПАДЕНИЕ', en: 'MATCH' },
  warmup: { ru: 'Запоминаем…', en: 'Warming up…' },
  nBackHint: { ru: 'Сравните текущую вспышку с той, что была N шагов назад — если совпадает → «СОВПАДЕНИЕ»', en: 'Compare current flash with one N steps ago — if same position → MATCH' },
  benefitNback1: { ru: 'Быстрее держать в голове несколько мыслей', en: 'Hold multiple thoughts in mind faster' },
  benefitNback2: { ru: 'Лучше учиться сложным навыкам', en: 'Learn complex skills better' },
  benefitNback3: { ru: 'Точнее принимать решения под нагрузкой', en: 'Decide more accurately under load' },

  // Stroop
  stroop: { ru: 'Струп: торможение', en: 'Stroop: Inhibition' },
  stroopDesc: { ru: 'Цвет чернил, а не значение слова', en: 'Ink colour, not the word meaning' },
  stroopIntroDesc: {
    ru: 'Слово «КРАСНЫЙ» написано синим — нажмите «синий». Тренирует когнитивный контроль и торможение автоматических реакций.',
    en: 'The word "RED" is painted blue — tap "blue". Trains cognitive control and inhibition of automatic responses.',
  },
  stroopModeLabel: { ru: 'Что отвечать', en: 'Answer mode' },
  stroopByInk: { ru: 'По цвету чернил', en: 'By ink color' },
  stroopByWord: { ru: 'По значению слова', en: 'By word meaning' },
  stroopHintInk: { ru: 'Нажмите кнопку с цветом ЧЕРНИЛ', en: 'Tap the button with the INK colour' },
  stroopHintWord: { ru: 'Нажмите кнопку со ЗНАЧЕНИЕМ слова', en: 'Tap the button with the word MEANING' },
  benefitStroop1: { ru: 'Меньше отвлекаться на лишнее', en: 'Distract less from irrelevant input' },
  benefitStroop2: { ru: 'Быстрее переключать контекст', en: 'Switch contexts faster' },
  benefitStroop3: { ru: 'Сильнее самоконтроль и фокус', en: 'Stronger self-control and focus' },

  // Digit Span
  digitSpan: { ru: 'Запомни цифры', en: 'Digit Span' },
  digitSpanDesc: { ru: 'Повтори последовательность вперёд или назад', en: 'Repeat sequence forward or backward' },
  digitSpanIntroDesc: {
    ru: 'Цифры показывают одну за другой — введите их в правильном порядке (или в обратном). Классический нейропсихологический тест краткосрочной памяти.',
    en: 'Digits appear one by one — type them in order (or backward). Classic neuropsych short-term memory test.',
  },
  directionLabel: { ru: 'Порядок', en: 'Direction' },
  directionForward: { ru: 'Прямой', en: 'Forward' },
  directionBackward: { ru: 'Обратный', en: 'Backward' },
  startLengthLabel: { ru: 'Стартовая длина', en: 'Start length' },
  typeAsShown: { ru: 'Введите цифры в том же порядке', en: 'Type digits in same order' },
  typeReversed: { ru: 'Введите цифры в обратном порядке', en: 'Type digits in reverse' },
  lengthLabel: { ru: 'Длина', en: 'Length' },
  round: { ru: 'Раунд', en: 'Round' },
  check: { ru: 'Проверить', en: 'Check' },
  benefitDigit1: { ru: 'Запоминать номера телефонов на лету', en: 'Remember phone numbers on the fly' },
  benefitDigit2: { ru: 'Удерживать длинные адреса в голове', en: 'Hold long addresses in mind' },
  benefitDigit3: { ru: 'Развивать аудиальную память', en: 'Develop auditory memory' },

  // Memory Matrix
  memoryMatrix: { ru: 'Матрица памяти', en: 'Memory Matrix' },
  memoryMatrixDesc: { ru: 'Запомни и повтори светящиеся клетки', en: 'Memorise and repeat lit cells' },
  memoryMatrixIntroDesc: {
    ru: 'На пару секунд загораются клетки — потом нажмите на те же. Тренирует пространственную зрительную память.',
    en: 'Cells flash briefly — then tap the same ones. Trains visuospatial memory.',
  },
  gridSize: { ru: 'Размер сетки', en: 'Grid size' },
  matrixMemorize: { ru: 'Запомните клетки!', en: 'Memorise the cells!' },
  matrixRecall: { ru: 'Нажмите на запомненные клетки', en: 'Tap the cells you remembered' },
  matrixGood: { ru: 'Точно!', en: 'Spot on!' },
  matrixMissed: { ru: 'Промах', en: 'Missed' },
  benefitMatrix1: { ru: 'Лучше ориентироваться в пространстве', en: 'Navigate space better' },
  benefitMatrix2: { ru: 'Запоминать расположение вещей', en: 'Remember where things are' },
  benefitMatrix3: { ru: 'Развивать зрительную память', en: 'Develop visual memory' },

  // Trail Making
  trailMaking: { ru: 'Соедини цепочку', en: 'Trail Making' },
  trailMakingDesc: { ru: '1→А→2→Б→3 — переключение внимания', en: '1→A→2→B→3 — attention switching' },
  trailMakingIntroDesc: {
    ru: 'Нажимайте кружки по порядку или ведите по ним пальцем. Соединяйте цифры и буквы по порядку как можно быстрее. Версия B (с переключением «цифра-буква-цифра») — стандартный тест когнитивной гибкости.',
    en: 'Tap the circles in order or slide your finger across them. Connect numbers and letters in order as fast as possible. Version B (number-letter-number switching) is a standard test of cognitive flexibility.',
  },
  trailModeLabel: { ru: 'Версия', en: 'Version' },
  trailA: { ru: 'A: 1→2→3', en: 'A: 1→2→3' },
  trailB: { ru: 'B: 1→А→2→Б', en: 'B: 1→A→2→B' },
  countLabel: { ru: 'Узлов', en: 'Nodes' },
  nextLabel: { ru: 'Следующий', en: 'Next' },
  done: { ru: 'Готово!', en: 'Done!' },
  benefitTrail1: { ru: 'Быстрее переключаться между задачами', en: 'Switch between tasks faster' },
  benefitTrail2: { ru: 'Гибче мыслить и адаптироваться', en: 'Think flexibly and adapt' },
  benefitTrail3: { ru: 'Сохранять остроту мышления с возрастом', en: 'Keep sharp thinking with age' },

  // Skills (new)
  skillWorkingMemory: { ru: 'Тренируем: оперативную память', en: 'Training: working memory' },
  // Тот же «торможение» → «самоконтроль», что и в названии категории (catAction):
  // подпись висит на КАЖДОЙ карточке этой категории, чинить только заголовок бессмысленно.
  skillInhibition: { ru: 'Тренируем: самоконтроль', en: 'Training: self-control' },
  skillShortTermMemory: { ru: 'Тренируем: кратковременную память', en: 'Training: short-term memory' },
  skillVisualMemory: { ru: 'Тренируем: зрительную память', en: 'Training: visual memory' },
  // Заявка чата шахмат 10.09.2026: «Детский мат» считает варианты, а не помнит доску.
  skillChessCalc: { ru: 'Тренируем: расчёт вариантов', en: 'Training: calculating lines' },
  chessTypeTactics: { ru: 'Тактика · мат в 1–2 хода', en: 'Tactics · mate in 1–2' },
  chessTypeBlind: { ru: 'Вслепую · доска в голове', en: 'Blindfold · board in your head' },
  chessTypeSolitaire: { ru: 'Головоломка · только взятия', en: 'Puzzle · captures only' },
  skillSwitching: { ru: 'Тренируем: переключение внимания', en: 'Training: attention switching' },

  // ───── Round 2: 7 more games ─────
  // Tower of Hanoi
  hanoi: { ru: 'Ханойская башня', en: 'Tower of Hanoi' },
  hanoiDesc: { ru: 'Перенеси все диски на правый стержень', en: 'Move all discs to the right peg' },
  hanoiStuck: { ru: 'Застрял? Покажу следующий ход или весь разбор.', en: 'Stuck? I can show the next move or the full walkthrough.' },
  hanoiRuleBig: { ru: 'Больший диск нельзя класть на меньший.', en: 'A larger disc may never sit on a smaller one.' },
  hanoiIntroDesc: {
    ru: 'Перенесите башню из дисков с левого стержня на правый. Большой диск нельзя класть на маленький. Тренирует планирование, рекурсивное мышление и решение задач.',
    en: 'Move the tower of discs from the left peg to the right one. A larger disc may never sit on a smaller one. Trains planning, recursion and problem solving.',
  },
  discsCount: { ru: 'Дисков', en: 'Discs' },
  hanoiOptimal: { ru: 'Минимум', en: 'Optimal' },
  movesLabel: { ru: 'ходов', en: 'moves' },
  hanoiHint: { ru: 'Перетащи диск на другой стержень — или кликни: сначала источник, потом цель', en: 'Drag a disc to another peg — or tap: source first, then target' },
  benefitHanoi1: { ru: 'Лучше планировать многошаговые задачи', en: 'Better at planning multi-step tasks' },
  benefitHanoi2: { ru: 'Развить рекурсивное мышление', en: 'Develop recursive thinking' },
  benefitHanoi3: { ru: 'Видеть структуру в проблеме', en: 'See structure inside problems' },
  skillProblemSolving: { ru: 'Тренируем: решение задач', en: 'Training: problem solving' },

  // Anagrams
  anagrams: { ru: 'Анаграммы', en: 'Anagrams' },
  anagramsDesc: { ru: 'Собери слова из перемешанных букв — четыре режима', en: 'Make words from shuffled letters — four modes' },
  anagramNativeCourse: { ru: 'Анаграммы: родной язык', en: 'Anagrams: native language' },
  anagramNativeCourseDesc: { ru: 'Собирайте слова родного языка без перевода.', en: 'Build words in your native language without translations.' },
  anagramForeignCourse: { ru: 'Анаграммы: иностранный язык', en: 'Anagrams: foreign language' },
  anagramForeignCourseDesc: { ru: 'Собирайте иностранные слова из букв; перевод на родной язык всегда виден.', en: 'Build foreign words from letters; the native-language translation stays visible.' },
  /**
   * 🔴 СПРАВКА ОБЯЗАНА НАЗЫВАТЬ ВСЕ РЕЖИМЫ, А НЕ ОДИН.
   *
   * `GameHelpOverlay` в своей же шапке объявляет: «Справка = НАШЕ описание
   * (режимы/уровни, ключ introKey)». У анаграмм режимов ЧЕТЫРЕ, а и карточка,
   * и справка описывали только классику — то есть три режима из четырёх
   * существовали, но узнать о них было неоткуда, кроме случайного тыка в
   * переключатель на экране настройки.
   * Стережёт `src/__tests__/anagrams-help-names-modes.test.ts`: список режимов
   * берётся ИЗ ЭКРАНА, поэтому пятый режим покраснит пробу сам.
   */
  anagramsIntroDesc: {
    ru: 'Из одного набора перемешанных букв собираются слова. Буквы берутся из выбранной темы и языка, с уровнем растут их длина и число.\n\n🎛 Режимы — выбираются перед партией:\n• Классика — собрать одно загаданное слово\n• Все слова — найти в наборе все слова сразу: пустые клетки показывают, сколько букв в каждом\n• Кроссворд — слова вписываются в сетку и пересекаются, открытая буква подсказывает соседнее\n• Слово-квадрат — четыре слова по краям поля, у соседних общие углы\n\nТренирует словарный запас, гибкость мышления и умение видеть структуру в хаосе.',
    en: 'One pile of shuffled letters becomes words. The letters come from the theme and language you pick; they grow longer and more numerous as levels rise.\n\n🎛 Modes — chosen before the round:\n• Classic — rebuild the one hidden word\n• All words — find every word the letters hide: empty cells show how long each one is\n• Crossword — words cross in a grid, and an open letter gives away its neighbour\n• Word square — four words along the edges, sharing their corner letters\n\nTrains vocabulary, mental flexibility and the knack of seeing structure in chaos.',
  },
  /** Справка режима «classic» — см. разбор у `anagramsIntroDesc`. */
  anagramClassicIntroDesc: {
    ru: 'Загадано одно слово, его буквы перемешаны и лежат по кругу. Собери слово, нажимая буквы по порядку.\n\n🎚 Уровни: длина слова растёт с 4 букв до 9 (L1–L11), выше растёт не длина, а спешка — с L7 на слово даётся время, и оно сокращается до 15 секунд.\n\n⚠️ Засчитывается ЛЮБОЕ слово этой длины, которое складывается из тех же букв, а не только загаданное: из одного набора часто выходит несколько.\n\nПодсказка открывает очередную букву, «Перемешать» меняет порядок на круге, слов за партию десять.',
    en: 'One word is hidden, its letters shuffled around a ring. Rebuild it by tapping the letters in order.\n\n🎚 Levels: the word grows from 4 letters to 9 (L1–L11); above that it is not length that grows but haste — from L7 each word is timed, down to 15 seconds.\n\n⚠️ ANY word of that length made from the same letters counts, not just the hidden one: one set of letters usually yields several.\n\nThe hint opens the next letter, Shuffle reorders the ring, ten words per round.',
  },
  /** Справка режима «all» — см. разбор у `anagramsIntroDesc`. */
  anagramAllIntroDesc: {
    ru: 'Один набор букв — и все слова, которые из него складываются. Пустые клетки показывают, сколько букв в каждом слове.\n\n🎚 Уровни: целей от 6 до 22, и это и есть трудность — раскладка на шесть закрывается за минуту, на восемнадцать это уже сеанс. Лимита времени нет.\n\n⚠️ Слово вне списка целей не ошибка: оно идёт в бонус, если существует в словаре.\n\nПодсказка открывает одно слово, «Перемешать» меняет порядок букв.',
    en: 'One set of letters and every word it makes. Empty cells show how long each word is.\n\n🎚 Levels: from 6 to 22 targets — that is the difficulty. A six-word layout is a minute; eighteen is a sitting. No time limit.\n\n⚠️ A word outside the target list is not a mistake: it counts as a bonus if it exists in the dictionary.\n\nThe hint opens one word, Shuffle reorders the letters.',
  },
  /** Справка режима «cross» — см. разбор у `anagramsIntroDesc`. */
  anagramCrossIntroDesc: {
    ru: 'Слова из одного набора букв вписываются в сетку и пересекаются. Открытая буква — половина соседнего слова: её видно на пересечении.\n\n🎚 Уровни: слов в сетке от 6 до 10, подсказок от 5 и меньше с ростом уровня.\n\n⚠️ Порядок свободный: начинать можно с любого слова, сетка подскажет остальное пересечениями.',
    en: 'Words from one set of letters fill a grid and cross each other. An open letter is half of its neighbour — you see it at the crossing.\n\n🎚 Levels: from 6 to 10 words in the grid; hints start at 5 and shrink as levels rise.\n\n⚠️ Order is free: start from any word, the crossings will give you the rest.',
  },
  /** Справка режима «square» — см. разбор у `anagramsIntroDesc`. */
  anagramSquareIntroDesc: {
    ru: 'Четыре слова по краям квадрата, все из одного банка букв. Соседние слова делят угловую букву — поставил её в одно, она встала и во второе.\n\n🎚 Уровни: сторона квадрата 5 букв, растёт число ложных кандидатов — букв, из которых слово почти складывается.\n\n⚠️ Ответ даётся протягиванием по буквам, отдельной кнопки сдачи нет: слово засчитывается, как только собрано.',
    en: 'Four words along the edges of a square, all from one pool of letters. Neighbouring words share a corner letter — place it in one and it lands in the other.\n\n🎚 Levels: the square side stays 5 letters; what grows is the number of near-misses — letters that almost make a word.\n\n⚠️ You answer by dragging across letters; there is no submit button — a word counts as soon as it is assembled.',
  },
  lettersInWord: { ru: 'Букв в слове', en: 'Letters' },
  anagramHint: { ru: 'Ведите пальцем по буквам — или нажимайте по одной', en: 'Swipe across the letters — or tap them one by one' },
  clear: { ru: 'Сбросить', en: 'Clear' },
  benefitAnagram1: { ru: 'Активнее владеть языком', en: 'More active vocabulary' },
  benefitAnagram2: { ru: 'Лучше учить иностранные слова', en: 'Learn foreign words better' },
  benefitAnagram3: { ru: 'Гибкое словесное мышление', en: 'Flexible verbal thinking' },
  skillVerbal: { ru: 'Тренируем: вербальную гибкость', en: 'Training: verbal flexibility' },

  // Find Differences
  findDiff: { ru: 'Найди отличия', en: 'Find Differences' },
  findDiffDesc: { ru: 'Сравни две картинки и найди отличия', en: 'Spot what differs between two scenes' },
  findDiffIntroDesc: {
    ru: 'Нажимайте на отличия на нижней картинке. Найдите все отличия между двумя сценами справа и слева. Тренирует детальное внимание и зрительное сравнение.',
    en: 'Tap the differences on the lower picture. Find every difference between the two scenes. Trains detail attention and visual comparison.',
  },
  diffsCount: { ru: 'Отличий за раунд', en: 'Differences per round' },
  findHint: { ru: 'Нажимайте на отличия на нижней картинке', en: 'Tap the differences on the lower scene' },
  benefitFind1: { ru: 'Замечать важные детали', en: 'Notice important details' },
  benefitFind2: { ru: 'Лучше вычитывать тексты', en: 'Better at proofreading' },
  benefitFind3: { ru: 'Тренировать наблюдательность', en: 'Sharpen observation skills' },
  skillDetailAttention: { ru: 'Тренируем: детальное внимание', en: 'Training: detail attention' },

  // Eye Gymnastics (гимнастика для глаз)
  eyeGym: { ru: 'Гимнастика для глаз', en: 'Eye Gymnastics' },
  eyeGymDesc: { ru: 'Разминка и разгрузка глаз от экрана', en: 'Warm up and unstrain your eyes from the screen' },
  eyeGymIntroDesc: {
    ru: 'Набор упражнений: слежение за движущейся точкой, перевод фокуса вдаль и сведение взгляда. Снимает усталость глаз от экрана. Следи за точкой глазами, не двигая головой.',
    en: 'A set of exercises: follow the moving dot, shift focus into the distance and converge your gaze. Relieves screen eye-strain. Follow the dot with your eyes, without moving your head.',
  },
  skillEyeRelax: { ru: 'Снимаем: усталость глаз', en: 'Relieving: eye strain' },
  benefitEye1: { ru: 'Меньше усталости и сухости глаз от экрана', en: 'Less eye fatigue and dryness from screens' },
  benefitEye2: { ru: 'Расслабление глазных мышц после долгой работы', en: 'Relaxes eye muscles after long screen time' },
  benefitEye3: { ru: 'Привычка делать перерывы для глаз', en: 'Builds a habit of taking eye breaks' },
  // Breathing (дыхание — режим Восстановление)
  catRecovery: { ru: 'Восстановление', en: 'Recovery' },
  skillRecovery: { ru: 'Восстанавливаем: нервную систему', en: 'Restoring: nervous system' },
  breathing: { ru: 'Дыхание', en: 'Breathing' },
  breathingDesc: { ru: 'Спокойствие за несколько минут', en: 'Calm in a few minutes' },
  breathingIntroDesc: {
    ru: 'Дыхательные техники для расслабления, концентрации и восстановления. Анимированный круг ведёт ритм: круг растёт — вдох, сжимается — выдох. Вибрация подсказывает смену фазы.',
    en: 'Breathing techniques for relaxation, focus and recovery. An animated circle sets the rhythm: it grows on inhale, shrinks on exhale. Vibration cues each phase change.',
  },
  benefitBreath1: { ru: 'Снижает стресс и тревогу', en: 'Lowers stress and anxiety' },
  benefitBreath2: { ru: 'Помогает заснуть и восстановиться', en: 'Helps you fall asleep and recover' },
  benefitBreath3: { ru: 'Балансирует нервную систему', en: 'Balances the nervous system' },
  brTechniqueLabel: { ru: 'Техника', en: 'Technique' },
  brFormatLabel: { ru: 'Формат', en: 'Format' },
  brByCycles: { ru: 'По циклам', en: 'By cycles' },
  brByTime: { ru: 'По времени', en: 'By time' },
  brCyclesUnit: { ru: 'циклов', en: 'cycles' },
  brTechBox: { ru: 'Квадратное дыхание', en: 'Box breathing' },
  brTechBoxDesc: { ru: 'Концентрация и контроль стресса', en: 'Focus and stress control' },
  brTech478: { ru: 'Дыхание 4-7-8', en: '4-7-8 breathing' },
  brTech478Desc: { ru: 'Успокоение, помогает заснуть', en: 'Calming, helps you sleep' },
  brTechCoherent: { ru: 'Когерентное дыхание', en: 'Coherent breathing' },
  brTechCoherentDesc: { ru: 'Баланс ВНС, рост HRV', en: 'Autonomic balance, raises HRV' },
  brTechSigh: { ru: 'Физиологический вздох', en: 'Physiological sigh' },
  brTechSighDesc: { ru: 'Двойной вдох + длинный выдох — быстрый сброс', en: 'Double inhale + long exhale — fast reset' },
  brTechExt: { ru: 'Удлинённый выдох', en: 'Extended exhale' },
  brTechExtDesc: { ru: 'Мягкое успокоение для новичка', en: 'Gentle calming for beginners' },
  brTech424: { ru: 'Спокойный ритм', en: 'Calm rhythm' },
  brTech424Desc: { ru: 'Простой ритм для старта', en: 'Simple starter rhythm' },
  brTechWim: { ru: 'Метод Вима Хофа', en: 'Wim Hof method' },
  brTechWimDesc: { ru: 'Энергия. Только сидя или лёжа', en: 'Energy. Sitting or lying only' },
  brGetReady: { ru: 'Устройся поудобнее', en: 'Get comfortable' },
  brInhale: { ru: 'Вдох', en: 'Inhale' },
  brExhale: { ru: 'Выдох', en: 'Exhale' },
  brHold: { ru: 'Задержка', en: 'Hold' },
  brWimWarnTitle: { ru: 'Сначала безопасность', en: 'Safety first' },
  brWimWarnBody: {
    ru: 'Метод Вима Хофа — это гипервентиляция с задержкой дыхания. Выполняйте ТОЛЬКО сидя или лёжа. НЕ делайте за рулём, в воде, при беременности, эпилепсии или болезнях сердца. При головокружении остановитесь и дышите спокойно.',
    en: 'The Wim Hof method is hyperventilation with breath holds. Do it ONLY while sitting or lying down. NEVER while driving, in water, or if pregnant, epileptic, or with heart conditions. If you feel dizzy, stop and breathe normally.',
  },
  brWimAgree: { ru: 'Понимаю, начать', en: 'I understand, start' },
  brWimBreathe: { ru: 'Дышите глубоко', en: 'Breathe deeply' },
  brWimBreatheHint: { ru: 'Полный вдох — расслабленный выдох', en: 'Full inhale — relaxed exhale' },
  brWimHold: { ru: 'Задержите дыхание', en: 'Hold your breath' },
  brWimHoldHint: { ru: 'Выдохните и держите. Нажмите, когда захотите вдохнуть.', en: 'Exhale and hold. Tap when you need to breathe.' },
  brWimRecover: { ru: 'Глубокий вдох, держите', en: 'Deep breath in, hold' },
  brDoneTitle: { ru: 'Сессия завершена', en: 'Session complete' },
  brTotal: { ru: 'Всего', en: 'Total' },
  brHrvNote: {
    ru: 'Когерентное дыхание балансирует вегетативную нервную систему. При регулярной практике растёт вариабельность пульса (HRV) — маркер восстановления и стрессоустойчивости.',
    en: 'Coherent breathing balances your autonomic nervous system. With regular practice your heart rate variability (HRV) rises — a marker of recovery and stress resilience.',
  },
  // Goods Sort (сортировка товаров)
  goodsSort: { ru: 'Сортировка товаров', en: 'Goods Sort' },
  goodsSortDesc: { ru: 'Собери на полке три одинаковых товара', en: 'Group three identical goods on a shelf' },
  /**
   * ⚠️ ТЕКСТ ОБЯЗАН ОПИСЫВАТЬ ТУ ИГРУ, КОТОРАЯ ЕСТЬ. Прежняя версия
   * обещала стопки, спрятанные за передним товаром предметы и комбо ×2/×3 —
   * ничего из этого в коде нет и не было. Найдено разбором 19.08.2026.
   * Скрытые слои в плане есть; когда появятся, текст дополним — но не
   * раньше, чем они заработают.
   */
  /**
   * ⚠️ КОРОТКАЯ РЕДАКЦИЯ, И ЭТО ЗАПИСАНО НАРОЧНО. У тортов справка — абзац на
   * двенадцати языках, написанный каналом переводов. Пицца пришла из ветки
   * раздела сортировки 07.09.2026 без своего текста, а гейт `help-map` не даёт
   * завести игру в каталог без справки («менять ТОЛЬКО в меньшую сторону»).
   * Машинный подстрочник целого абзаца на десять языков — ровно то, чего делать
   * нельзя, поэтому здесь три коротких предложения: правило игры целиком, без
   * подробностей очереди и порогов. Полная редакция — за каналом переводов.
   */
  pizzaSortIntroDesc: {
    ru: 'Собери круг из шести одинаковых кусков пиццы. Кусок кладётся только на такой же или на пустую доску. Круг собрался — доска уезжает, место освобождается.',
    en: 'Gather a circle of six matching pizza slices. A slice only goes onto a matching one or onto an empty board. Complete the circle and the board leaves, freeing the spot.',
  },
  cakeSortIntroDesc: {
    ru: "Перетащи кусок торта с одной тарелки на другую — или тапни кусок, потом тарелку. Класть можно только на свой вкус или на пустое место. Собрал полный круг из шести одинаковых кусков — тарелка уходит, и место освобождается. Часть тарелок ждёт в очереди и выходит на стол сама, как только место появится: очередь конечна и видна в шапке. Отсюда и вся задача — освобождать место вовремя, а не копить смесь по всем тарелкам.",
    en: "Drag a cake slice from one plate to another — or tap the slice, then the plate. A slice only goes onto its own flavour or onto an empty spot. Complete a full circle of six matching slices and the plate leaves, freeing the spot. Some plates wait in a queue and come out by themselves as soon as a spot opens: the queue is finite and shown in the header. That is the whole task — free up space in good time instead of piling a mix onto every plate.",
  },
  goodsSortIntroDesc: {
    ru: "Перетащи товар в нишу — или тапни его, потом нишу. Три одинаковых в одной нише исчезают. Цель у каждого уровня своя и написана над шкафом: убрать всё, собрать названные товары, уложиться в ходы или освободить помеченные ниши. Дальше появляются препятствия — запертые ниши, замки по ходам, накрытые товары, примёрзший ряд. В нише помещается три, поэтому пара занимает место, пока не найдётся третий: думай, куда класть, а не только что.",
    en: "Drag a good into a niche — or tap it, then the niche. Three identical goods in one niche vanish. Each level states its own goal above the cabinet: clear everything, gather the named goods, stay within the move limit, or free the flagged niches. Later come obstacles — locked niches, timed locks, covered goods, a frozen row. A niche holds three, so a pair blocks it until the third turns up: think about where you put things, not just what.",
  },
  skillPlanningWM: { ru: 'Тренируем: планирование + зрительная память', en: 'Training: planning + visual memory' },
  benefitGoods1: { ru: 'Зрительная рабочая память: что где спрятано', en: 'Visual working memory: what is hidden where' },
  benefitGoods2: { ru: 'Планирование последовательности ходов', en: 'Planning a sequence of moves' },
  benefitGoods3: { ru: 'Концентрация и системность', en: 'Focus and systematic thinking' },
  goalLabel: { ru: "Цель", en: "Goal" },
  goalAll: { ru: "Убрать всё с полок", en: "Clear every shelf" },
  /* Мини-карта едущей витрины (§4.4). Ключ новый, чужих строк не трогаю. */
  goodsSortMapLabel: { ru: "Карта витрины: светлые точки — свободные ниши", en: "Shelf map: light dots are free slots" },
  goalPick: { ru: "Собрать тройки:", en: "Gather triples of:" },
  goalMoves: { ru: "Убрать всё. Ходов не больше:", en: "Clear all. Moves at most:" },
  goalFree: { ru: "Освободить помеченные ниши", en: "Free the marked niches" },
  goodsSortHint: { ru: "Перетащи товар в нишу — или тапни его, потом нишу. Собери 3 ОДИНАКОВЫХ в одной нише — исчезнут. Убери всё.", en: "Drag a good into a niche — or tap it, then the niche. Gather 3 IDENTICAL in one niche — they vanish. Clear everything." },
  /** Сколько полок ещё придёт из очереди. Только на уровнях схлопывания. */
  goodsQueueLeft: { ru: "Ещё придёт полок: {n}. Всё, что в них лежит, посчитано в задаче с самого начала.", en: "Shelves still to come: {n}. Everything in them is already counted in the task." },
  goodsSortDeadEnd: { ru: "Ходов больше нет: переложить некуда. Отмени несколько ходов или перемешай.", en: "No moves left: nowhere to put anything. Undo a few moves or shuffle." },
  goodsLevel: { ru: 'Уровень', en: 'Level' },
  eyeInstrWarmup: { ru: 'Веди взгляд за точкой по направлениям', en: 'Follow the dot in each direction' },
  eyeInstrSpiral: { ru: 'Точка идёт по спирали — веди её, не срезая путь', en: 'The dot spirals — follow it, do not cut corners' },
  eyeInstrWave: { ru: 'Волна: путь не прямой, не угадывай наперёд', en: 'A wave: the path is not straight, do not predict it' },
  eyeInstrPulse: { ru: 'Точка сжимается и разжимается — держи её резкой', en: 'The dot shrinks and grows — keep it sharp' },
  eyeInstrPursuit: { ru: 'Следи за точкой глазами, голову не двигай', en: 'Follow the dot with your eyes, keep your head still' },
  eyeInstrFocusFar: { ru: 'Оторвись от экрана — посмотри вдаль (в окно, ~6 м)', en: 'Look away — focus far into the distance (a window, ~6 m)' },
  eyeInstrConverge: { ru: 'Сведи взгляд на приближающейся точке', en: 'Keep both eyes on the approaching dot' },
  eyeInstrPalming: { ru: 'Закрой глаза ладонями, расслабься и моргай', en: 'Cover your eyes with your palms, relax and blink' },
  eye3min: { ru: '~3 мин', en: '~3 min' },
  eye5min: { ru: '~5 мин', en: '~5 min' },
  eye1min: { ru: '~1 мин', en: '~1 min' },
  eyeSpeedLabel: { ru: 'Скорость точки', en: 'Dot speed' },
  eyeSlow: { ru: 'Медленно', en: 'Slow' },
  eyeNorm: { ru: 'Норма', en: 'Normal' },
  eyeFast: { ru: 'Быстро', en: 'Fast' },
  eyeModeFull: { ru: 'Полный', en: 'Full' },
  eyeModePursuit: { ru: 'Слежение', en: 'Pursuit' },
  eyeModeFocus: { ru: 'Фокус вдаль', en: 'Focus far' },
  eyeModeRelax: { ru: 'Пальминг', en: 'Palming' },
  eyeModeStereo: { ru: 'Стереокартинки', en: 'Stereograms' },
  eyeStereoShortTitle: { ru: 'Стерео', en: 'Stereo' },
  eyeStereoOptional: { ru: 'Необязательная оптическая головоломка: не входит в уровни и не влияет на результат гимнастики.', en: 'Optional optical puzzle: it is not part of levels and does not affect eye-gym results.' },
  eyeStereoInstruction: { ru: 'Смотри сквозь узор — найди объёмную фигуру.', en: 'Look through the pattern — find the 3D shape.' },
  eyeStereoComfort: { ru: 'Не напрягай глаза. Если неприятно или не видно фигуру — пропусти. Это не проверка зрения и не лечение.', en: 'Do not strain your eyes. If it is uncomfortable or you cannot see a shape, skip it. This is not a vision test or treatment.' },
  eyeStereoAnswer: { ru: 'Фигура', en: 'Shape' },
  eyeStereoReveal: { ru: 'Ответ', en: 'Answer' },
  eyeStereoNext: { ru: 'Дальше', en: 'Next' },
  eyeStereoHeart: { ru: 'сердце', en: 'heart' },
  eyeDisclaimer: { ru: 'Снимает усталость глаз от экрана. Не лечит зрение и не заменяет осмотр офтальмолога.', en: 'Relieves screen eye-strain. It does not cure vision or replace an eye exam.' },
  eyePalmBlink: { ru: 'Расслабь глаза и медленно моргай', en: 'Relax your eyes and blink slowly' },
  eyeFocusSub: { ru: 'Смотри на дальний объект, не на экран', en: 'Look at a distant object, not the screen' },
  eyeDoneTitle: { ru: 'Глаза отдохнули', en: 'Eyes refreshed' },
  eyeDoneSub: { ru: 'Полезно повторять каждые 1–2 часа за экраном', en: 'Worth repeating every 1–2 hours of screen time' },
  secShort: { ru: 'с', en: 's' },
  /**
   * Отчёт 02.09.2026 по «Соедини цепочку»: «линии могут пересекаться или нет? там
   * же какие-то вроде правила». Правило есть и оно простое — пересекаться можно,
   * важен ПОРЯДОК, — но на поле его не было, а в справку за ним не идут посреди
   * партии. Показываем один раз, до первого касания.
   */
  /**
   * Вторая лестница (задача b96bfc4b): что открывается по уровню игрока.
   * Названия приёмов и строка «ближайшая дверь» — их видно ДО открытия, в этом
   * и смысл замка: впереди всегда есть куда идти, и это не стоит денег.
   */
  ladderHint: { ru: 'Подсказка в играх', en: 'In-game hints' },
  ladderUndo: { ru: 'Отмена хода', en: 'Undo a move' },
  ladderRoundStats: { ru: 'Разбор партии', en: 'Round breakdown' },
  hudPanelTitle: { ru: 'Показатели партии', en: 'Game stats' },
  ladderPetSkins: { ru: 'Наряды питомца', en: 'Pet outfits' },
  ladderEvening: { ru: 'Вечерний режим', en: 'Evening mode' },
  ladderRecords: { ru: 'Экран рекордов', en: 'Records screen' },
  ladderStreakMap: { ru: 'Карта серии', en: 'Streak map' },
  ladderNext: { ru: 'Ещё {n} — и откроется: {what}', en: '{n} more to unlock: {what}' },
  /**
   * Надпись на ЗАПЕРТОЙ служебной кнопке. Кнопка не исчезает: пропавший приём
   * читается как «в этой игре его нет», а запертый — как «будет». Замок обязан
   * быть виден, иначе это не лестница, а просто отсутствие.
   */
  ladderLockedAt: { ru: 'Откроется на уровне {n}', en: 'Unlocks at level {n}' },
  /**
   * КОРОТКАЯ форма замка — для кнопок в тесной строке.
   *
   * ⚠️ Заведена не для красоты: браузерный гейт на 360 px поймал, что полная
   * фраза на кнопке подсказки судоку вылезает за край на 27 px и обрезается.
   * Обрезание уже один раз спрятало счётчики вместо переноса (регресс 2.34.2),
   * поэтому лечение то же, что и тогда: короче слова, а не откат правки.
   * Полная фраза остаётся в подписи для скринридера — смысл не теряется.
   */
  ladderLockedShort: { ru: 'Ур. {n}', en: 'Lv {n}' },
  /**
   * Сундук — долгая цель (задача 6e564484, шаг 3). Строка называет ОСТАТОК до
   * следующей фигурки, а не общий путь: «ещё 30» зовёт доиграть, «120 из 17000»
   * отговаривает начинать.
   */
  chestToNext: { ru: 'Ещё ⭐{n} — и новая фигурка · собрано {have}/{all}', en: '⭐{n} more for a new figure · {have}/{all} collected' },
  chestFull: { ru: 'Коллекция собрана целиком', en: 'Collection complete' },
  /** Громкость (задача fe7f2020): тумблер отвечает «звучать ли», ползунок — «насколько». */
  volumeLabel: { ru: 'Громкость', en: 'Volume' },
  /** Колесо множителя после уровня (задача ac44fc2d, пункт 5). Рекламы в нём нет. */
  wheelSpin:  { ru: 'Крутить колесо', en: 'Spin the wheel' },
  wheelWon:   { ru: '×{m} — ещё {n} ⭐', en: '×{m} — {n} ⭐ more' },
  /**
   * ВИТРИНА КОЛЛЕКЦИИ (задача 6e564484, шаг 2). Сундук говорил «собрано 3 из 12»,
   * а посмотреть на эти три было негде: цель числовая, а не предметная. Двенадцать
   * имён — чтобы у пустой полки было имя того, что на ней появится: силуэт без
   * названия не тянет, он просто дырка.
   */
  collectionTitle:  { ru: 'Коллекция', en: 'Collection' },
  collectionSub:    { ru: 'Собрано {have} из {all} · ⭐{earned} за всё время', en: '{have} of {all} collected · ⭐{earned} all time' },
  collectionLocked: { ru: 'Откроется на ⭐{n}', en: 'Opens at ⭐{n}' },
  /**
   * 🔴 ОДНО ЧИСЛО, А НЕ ДВА. Стояло «откроется на ⭐{at}, не хватает {n} ⭐» —
   * в одной фразе и порог, и остаток. Игрок с 15 звёздами читал у «Фонаря»
   * «opens at ⭐1550, 1535 ⭐ to go» и понимал это как противоречие: так 1550
   * или 1535? Отчёт 972a4657 (11.09.2026, iOS 2.53.8): «не могу понять, как
   * получить предмет». Порог и так написан на самой карточке
   * (`collectionLocked`), поэтому здесь остаётся только ОСТАТОК — то, чего
   * на карточке нет. Каждое число живёт в одном месте.
   */
  /* Редактор состава профилей — раздел виден только владельцу (профиль odv999).
     Тексты через словарь, а не тернарником по языку: гейт ci-i18n-hardcode-guard. */
  btn_load_playlists: { ru: 'Загрузить состав из файла', en: 'Load playlists from file' },
  btn_reset_playlists: { ru: 'Вернуть заводской состав', en: 'Restore factory playlists' },
  playlistsNowFactory: { ru: 'Сейчас: заводской состав из сборки', en: 'Now: factory playlists from the build' },
  playlistsNowFile: { ru: 'Сейчас: файл, профилей изменено — {n}', en: 'Now: file, profiles changed — {n}' },
  playlistsLoaded: { ru: 'Состав принят: профилей — {n}', en: 'Playlists applied: {n} profile(s)' },
  playlistsDropped: { ru: 'Отброшено строк: {n}. Первая: {first}', en: 'Dropped rows: {n}. First: {first}' },
  playlistsReset: { ru: 'Вернулись к заводскому составу', en: 'Back to factory playlists' },
  playlistsPasteHint: { ru: 'Скопируйте файл состава в буфер обмена и повторите', en: 'Copy the playlist file to the clipboard and try again' },
  collectionHowToOpen: { ru: '{name}: ещё {n} ⭐ — звёзды приходят за партии', en: '{name}: {n} ⭐ to go — stars come from rounds' },
  collectionOpen:   { ru: 'Открыть коллекцию', en: 'Open collection' },
  figAcorn:        { ru: 'Жёлудь', en: 'Acorn' },
  figPebble:    { ru: 'Камешек',     en: 'Pebble' },
  figShell:     { ru: 'Ракушка',     en: 'Shell' },
  figFeather:   { ru: 'Пёрышко',     en: 'Feather' },
  figLantern:   { ru: 'Фонарик',     en: 'Lantern' },
  figKey:       { ru: 'Ключик',      en: 'Key' },
  figAnchor:       { ru: 'Якорь', en: 'Anchor' },
  figHourglass: { ru: 'Песочные часы', en: 'Hourglass' },
  figCrystal:   { ru: 'Кристалл',    en: 'Crystal' },
  figHedgehog:     { ru: 'Ёжик', en: 'Hedgehog' },
  figMoon:      { ru: 'Луна',        en: 'Moon' },
  figLighthouse:   { ru: 'Маяк', en: 'Lighthouse' },
  trailCrossOk: { ru: 'Линии могут пересекаться — важен порядок и скорость', en: 'Lines may cross — order and speed are what count' },

  // Sudoku
  sudoku: { ru: 'Судоку', en: 'Sudoku' },
  sudokuDesc: { ru: 'Цифры без повторов в строке, столбце и блоке', en: 'Digits with no repeats in each row, column and box' },
  sudokuIntroDesc: {
    ru: 'Заполните сетку так, чтобы цифры встречались ровно один раз в каждой строке, столбце и блоке. Классический логический пазл.\n\n🎚 Уровни — с ростом уровня добавляются правила-варианты:\n• L9 ⟍ диагонали: цифры уникальны и по двум диагоналям\n• L14 ♞ ход коня: равные цифры не на ходу коня\n• L18 ⊞ доп. зоны: ещё 4 квадрата 3×3 без повторов\n• L22 ≠ не подряд: соседи по стороне не отличаются на 1\n• L26 ♚ ход короля: равные не касаются даже по диагонали\n• L30 ◩ чёт/нечёт: □ клетка — чётная цифра, ○ — нечётная\n• L34 ● точки Кропки: белая точка — соседи отличаются на 1, чёрная — вдвое\n• L38 ⊐ сэндвич: число у края — сумма цифр между 1 и 9 в этом ряду\n• L42 🌡 термометры: вдоль термометра цифры растут от колбы\n• L46 ↗ стрелки: цифра в кружке — сумма цифр вдоль стрелки\n• L50 🌡+ термометр и суммы: два правила разом — цепочка растёт от колбы, а группа даёт сумму из угла\n• L54 ◆ пояс ALS: одиночек и пар уже не хватает — доска берётся почти запертыми группами\n• L62 ⧉ кривые блоки: блоки неправильной формы\n• L66 ⛓ пояс цепей: ход находится цепочкой — если здесь 5, то там не 5\n• L80 ★ доска-легенда: самая трудная в банке, одна на всю лестницу\n• L81 ✚ комбо: два правила разом — термометр с конём, сэндвич с чётностью, суммы с диагоналями\n\n👑 Killer — поле разбито на группы: цифры в группе дают сумму в её углу и не повторяются.\n\n🆓 Свободно — поле 6×6 или 9×9 без вариантов, с выбором сложности.',
    en: 'Fill the grid so digits appear exactly once in every row, column and block. The classic logic puzzle.\n\n🎚 Levels — new variant rules unlock as you climb:\n• L9 ⟍ diagonals: digits are also unique on both diagonals\n• L14 ♞ anti-knight: equal digits cannot be a knight move apart\n• L18 ⊞ hyper: 4 extra 3×3 zones with no repeats\n• L22 ≠ non-consecutive: side-neighbours cannot differ by 1\n• L26 ♚ anti-king: equal digits cannot touch even diagonally\n• L30 ◩ even/odd: □ cell = even digit, ○ = odd\n• L34 ● kropki: a white dot means neighbours differ by 1, a black one means double\n• L38 ⊐ sandwich: the number at the edge is the sum of digits between 1 and 9 in that line\n• L42 🌡 thermometers: digits increase along the thermometer, from the bulb\n• L46 ↗ arrows: the digit in the circle is the sum of digits along the arrow\n• L50 🌡+ thermo and cages: two rules at once — the chain grows from the bulb, the cage adds up to its corner\n• L54 ◆ ALS belt: singles and pairs no longer carry you — almost locked groups do\n• L62 ⧉ jigsaw: irregular blocks instead of squares\n• L66 ⛓ chains belt: the move is found along a chain — if 5 here, then not there\n• L80 ★ legend board: the hardest in the bank, one for the whole ladder\n• L81 ✚ combo: two rules at once — thermo with anti-knight, sandwich with parity, cages with diagonals\n\n👑 Killer — the grid splits into cages: digits in a cage add up to the number in its corner and never repeat.\n\n🆓 Free — a 6×6 or 9×9 board with no variants, your choice of difficulty.',
  },
  difficultyLabel: { ru: 'Сложность', en: 'Difficulty' },
  sudokuTierBeginner: { ru: 'Начинающий', en: 'Beginner' },
  sudokuTierEasy: { ru: 'Лёгкий', en: 'Easy' },
  sudokuTierMedium: { ru: 'Средний', en: 'Medium' },
  sudokuTierHard: { ru: 'Сложный', en: 'Hard' },
  sudokuTierExpert: { ru: 'Экспертный', en: 'Expert' },
  sudokuTierExtreme: { ru: 'Крайность', en: 'Extreme' },

  // Дороги сложности судоку (services/sudoku-roads): три отдельные лестницы, а не
  // скидка к одной. Число рядом с названием — уровень этой дороги, видимый ДО выбора.
  sudokuRoadLabel:  { ru: 'Дорога сложности', en: 'Difficulty road' },
  sudokuRoadEasy:   { ru: 'Полегче',  en: 'Easier' },
  sudokuRoadNormal: { ru: 'Обычная',  en: 'Standard' },
  sudokuRoadHard:   { ru: 'Пожёстче', en: 'Harder' },
  sudokuRoadHint: {
    ru: 'У каждой дороги свой счёт уровней. Взятое на тяжёлой засчитывается и на лёгких, обратно — нет. Дорогу выбирают до партии.',
    en: 'Each road keeps its own level count. Levels beaten on a harder road count on the easier ones, never the other way round. Pick the road before the game.',
  },

  // Хаб судоку: общая тропа и отдельные логические игры.
  sudokuGroup:     { ru: 'Судоку и логика', en: 'Sudoku & logic' },
  sudokuGroupDesc: { ru: 'Общая тропа и логические игры', en: 'A shared level trail and logic games' },
  sudokuPickBoard: { ru: 'Выбери игру', en: 'Choose a game' },
  /**
   * 🔴 92, А НЕ 57. Число ступеней классической лестницы посчитано разделом
   * «Судоку» 12.09.2026 (задача 7a8d80cc), решение Дениса — ставить настоящее.
   * ⚠️ Число ЗАПИСАНО РУКАМИ и потому расходится молча: лестница растёт, плитка
   * остаётся. Считать его из самой лестницы — отдельная задача 6d534161
   * («хабы: считать число вложенных игр, а не писать руками»).
   */
  sudokuTypeClassic: { ru: 'Одна сетка · 180 ступеней',   en: 'One grid · 180 steps' },
  sudokuTypeSamurai: { ru: 'Пять сеток, сцепленных углами', en: 'Five grids locked at the corners' },
  sudokuTypeFractal: { ru: 'Сетка внутри каждой клетки',  en: 'A grid inside every cell' },
  sudokuGroupFootnote: {
    ru: 'Проходи уровни по общей тропе или открой любую игру отдельно.',
    en: 'Follow the shared level trail or open any game on its own.',
  },
  sudokuGroupIntroDesc: {
    ru: 'Здесь собраны классическое судоку, его варианты и другие логические головоломки. На общей тропе уровни открываются по порядку. Если хочется конкретную игру, выбери её прямо в хабе.',
    en: 'Find classic Sudoku, its variants and other logic puzzles. On the shared trail, levels unlock in order. To play a specific game, choose it directly in the hub.',
  },
  easy: { ru: 'Легко', en: 'Easy' },
  medium: { ru: 'Средне', en: 'Medium' },
  hard: { ru: 'Сложно', en: 'Hard' },
  benefitSudoku1: { ru: 'Лучше структурировать задачи', en: 'Structure problems better' },
  benefitSudoku2: { ru: 'Тренировать дедукцию', en: 'Train deductive logic' },
  benefitSudoku3: { ru: 'Концентрация на одной задаче', en: 'Focus on a single task' },
  skillReasoning: { ru: 'Логическое мышление', en: 'Reasoning' },
  skillLogic: { ru: 'Тренируем: логику', en: 'Training: logic' },

  // Go / No-Go
  goNoGo: { ru: 'Go / No-Go: торможение', en: 'Go / No-Go: Inhibition' },
  goNoGoDesc: { ru: 'Жми на зелёный, не жми на красный', en: 'Tap on green, hold on red' },
  goNoGoIntroDesc: {
    ru: 'На зелёный стимул жмите как можно быстрее. На красный — НЕ жмите. Стандартный нейропсихологический тест на тормозящий контроль.',
    en: 'Tap as fast as you can on the green stimulus. Do NOT tap on red. A standard neuropsych test for inhibitory control.',
  },
  goNoGoGoLabel: { ru: 'жми', en: 'tap' },
  goNoGoNoGoLabel: { ru: 'не жми', en: 'hold' },
  goNoGoHint: { ru: 'Только зелёный — нажать. Красный — терпи!', en: 'Tap green. Hold on red!' },
  benefitGoNoGo1: { ru: 'Самоконтроль и удержание импульсов', en: 'Self-control and impulse holding' },
  benefitGoNoGo2: { ru: 'Быстрая, но точная реакция', en: 'Fast yet accurate reactions' },
  benefitGoNoGo3: { ru: 'Меньше ошибок «по инерции»', en: 'Fewer "autopilot" mistakes' },

  // Picture Pairs
  picturePairs: { ru: 'Парные картинки', en: 'Picture Pairs' },
  picturePairsDesc: { ru: 'Открой все одинаковые пары', en: 'Reveal every matching pair' },
  // Парные картинки: панель «уровни / свободно» и параметры уровня. Раньше эти
  // строки выбирались тернарником по языку прямо в экране — то есть все десять
  // неанглийских локалей получали английский текст.
  pairsModeLevelsHint: { ru: 'Уровни растут: выиграл — дальше, сложнее. Счёт копится.', en: 'Levels ramp: win → next, harder. Score accumulates.' },
  pairsModeFreeHint: { ru: 'Один раунд по своим настройкам.', en: 'One round, your settings.' },
  pairsLvlPairs: { ru: '{n} пар', en: '{n} pairs' },
  pairsLvlFlash: { ru: 'фото-память {s}с', en: 'flash {s}s' },
  pairsPreviewHint: { ru: '{s}с — потом карты закроются', en: '{s}s — then the cards flip back' },
  // Сравнение с идеальной памятью на том же раскладе (MindLab «Пары», задача cd9685ec).
  pairsIdealMoves: { ru: 'Ходов у идеальной памяти: {n}', en: 'Perfect memory would take {n} moves' },
  // Дуэль с ботом (MindLab Punchline, задача cd9685ec).
  pairsModeDuel: { ru: 'Дуэль', en: 'Duel' },
  pairsDuelHint: { ru: 'Ходите по очереди с ботом. Нашли пару — ходите ещё. Карты бота видны и вам.', en: 'Take turns with a bot. Find a pair — go again. You see the bot\'s cards too.' },
  pairsBotMemory: { ru: 'Память бота', en: 'Bot\'s memory' },
  pairsBotKitten: { ru: 'Котёнок', en: 'Kitten' },
  pairsBotFox: { ru: 'Лиса', en: 'Fox' },
  pairsBotRemembersN: { ru: 'держит в памяти карт: {n}', en: 'remembers the last {n} cards' },
  pairsBotRemembersAll: { ru: 'помнит всё, что видел', en: 'remembers everything it has seen' },
  pairsDuelYou: { ru: 'Вы', en: 'You' },
  pairsDuelYourTurn: { ru: 'Ваш ход', en: 'Your turn' },
  pairsDuelBotTurn: { ru: 'Ходит бот…', en: 'Bot\'s turn…' },
  pairsDuelWin: { ru: 'Победа! {you} : {bot}', en: 'You win! {you} : {bot}' },
  pairsDuelLose: { ru: 'Бот выиграл {you} : {bot}', en: 'The bot wins {you} : {bot}' },
  pairsDuelDraw: { ru: 'Ничья {you} : {bot}', en: 'Draw {you} : {bot}' },
  pairsDuelPairs: { ru: 'Пары', en: 'Pairs' },
  pairsFacePictures: { ru: 'Картинки', en: 'Pictures' },
  pairsFaceIcons: { ru: 'Пиктограммы', en: 'Icons' },
  pairsFaceDotPatterns: { ru: 'Узоры из точек', en: 'Dot patterns' },
  pairsGroupCount: { ru: 'Группы', en: 'Groups' },
  pairsTriplesCount: { ru: 'Троек', en: 'Triples' },
  pairsDuelHintTriples: { ru: 'Ходите по очереди с ботом, по три карты за ход. Нашли тройку — ходите ещё. Карты бота видны и вам.', en: 'Take turns with a bot, three cards a turn. Find a triple — go again. You see the bot\'s cards too.' },
  // «Малыши» — движок MindLab «Пары» режимом (задача cd9685ec).
  pairsModeKids: { ru: 'Малыши', en: 'Kids' },
  pairsKidsHint: { ru: 'Открывай по две карты и ищи пары. Чем меньше ходов — тем больше звёзд. Часов нет.', en: 'Open two cards at a time and find the pairs. Fewer moves — more stars. No clock.' },
  pairsKidsStep: { ru: 'Ступень {n} из {m} · пар: {p}', en: 'Step {n} of {m} · pairs: {p}' },
  pairsKidsStars: { ru: 'Звёзды: {n} из 3', en: 'Stars: {n} of 3' },
  pairsKidsUp: { ru: 'Новая ступень — пар: {p}!', en: 'Next step — pairs: {p}!' },
  pairsKidsTwins: { ru: 'Похожие пары: та же картинка на жёлтой карточке — это другая пара. Запоминай и картинку, и цвет.', en: 'Look-alike pairs: the same picture on a yellow card is a different pair. Remember the picture and the color.' },
  picturePairsIntroDesc: {
    ru: 'Открывайте по две карточки за раз и ищите пары. Чем меньше ходов — тем выше счёт. Тренирует визуальную память и сопоставление.',
    en: 'Flip two cards at a time and find matching pairs. Fewer moves = higher score. Trains visual memory and matching.',
  },
  pairsCount: { ru: 'Пар', en: 'Pairs' },
  movesShort: { ru: 'ход.', en: 'mv' },
  benefitPairs1: { ru: 'Запоминать расположение объектов', en: 'Remember where things are placed' },
  benefitPairs2: { ru: 'Тренировать зрительную память', en: 'Train visual memory' },
  benefitPairs3: { ru: 'Удерживать карты в уме', en: 'Hold cards in mind' },

  // Mahjong (маджонг-солитёр)
  mahjong: { ru: 'Маджонг', en: 'Mahjong' },
  mahjongDesc: { ru: 'Убирай парные свободные тайлы', en: 'Remove matching free tiles' },
  mahjongIntroDesc: {
    ru: 'Классический маджонг-солитёр. Тайлы выложены слоями в виде пирамиды. Тайл СВОБОДЕН, если над ним ничего нет И открыта левая ИЛИ правая сторона. Тапни два свободных тайла с одинаковым символом — пара исчезает. Занятые тайлы притушены и не реагируют. Цель — убрать ВСЕ тайлы. Зашёл в тупик — кнопка «Перемешать» переразложит оставшиеся. Уровни растут: больше тайлов и слоёв.',
    en: 'Classic mahjong solitaire. Tiles are stacked in a pyramid. A tile is FREE when nothing covers it from above AND its left OR right side is open. Tap two free tiles with the same symbol — the pair disappears. Blocked tiles are dimmed and do not respond. Goal — clear EVERY tile. Stuck? The "Shuffle" button reshuffles the remaining tiles. Levels ramp up: more tiles and more layers.',
  },
  mahjongHint: { ru: 'Тапни два СВОБОДНЫХ одинаковых тайла — пара уйдёт. Свободен = сверху пусто и открыт край.', en: 'Tap two FREE matching tiles — the pair clears. Free = nothing on top and a side is open.' },
  /**
   * СЧЁТЧИК ДОСТУПНЫХ ПАР в шапке маджонга + сообщение о вставшей доске.
   *
   * 🔴 ЗАЧЕМ. Верхний по полезности отзыв к Vita Mahjong (100 млн установок) —
   * жалоба на то, что из игры убрали окошко «сколько пар ещё можно собрать»: без
   * него человек жмёт перетасовку ВСЛЕПУЮ. У нас перетасовок одна-три на уровень,
   * то есть слепое нажатие стоит дороже, чем в образце.
   */
  mahjongPairsOpen: { ru: 'Доступно', en: 'Open' },
  mahjongNoPairs: {
    ru: 'Доступных пар нет — доска встала. Перемешай или отмени ход.',
    en: 'No pairs available — the board is stuck. Shuffle or undo a move.',
  },
  skillVisualSearch: { ru: 'Тренируем: зрительный поиск', en: 'Training: visual search' },
  benefitMahjong1: { ru: 'Зрительный поиск пар среди множества тайлов', en: 'Visual search for pairs among many tiles' },
  benefitMahjong2: { ru: 'Планирование: какие тайлы открыть раньше', en: 'Planning which tiles to free up first' },
  benefitMahjong3: { ru: 'Концентрация и внимание к деталям', en: 'Focus and attention to detail' },

  // Math Sprint
  mathSlider: { ru: 'Математическая шкала', en: 'Math Slider' },
  mathSliderDesc: { ru: 'Прикинь результат и поставь метку на числовой прямой', en: 'Estimate the result and place a marker on the number line' },
  mathSprint: { ru: 'Математический спринт', en: 'Mental Math Sprint' },
  mathSprintDesc: { ru: 'Реши максимум примеров за время', en: 'Solve as many problems as possible in time' },
  mathSliderIntroDesc: {
    ru: 'Прикиньте результат выражения и поставьте метку на числовой прямой. Точный счёт не нужен — важно попасть в правильную область шкалы. Тренирует чувство величины и приблизительный счёт, а с уровнями меняется само выражение: сложение, вычитание, умножение, дроби, проценты, скидки, пропорции.',
    en: 'Estimate the value of the expression and place a marker on the number line. Exact calculation is not the point — landing in the right region of the scale is. Builds number sense and approximation, and the expression family itself changes with the levels: addition, subtraction, multiplication, decimals, percentages, discounts, proportions.',
  },
  mathSprintIntroDesc: {
    ru: 'Набирайте ответ на клавишах внизу — верный засчитывается сразу. Решайте арифметические примеры на скорость. Каждое правильное подряд увеличивает бонус-стрик. Развивает устный счёт и быстроту мышления.',
    en: 'Type the answer on the keys below — a correct one counts at once. Solve arithmetic problems against the clock. Consecutive correct answers grow a streak bonus. Builds mental arithmetic and processing speed.',
  },
  mathHint: { ru: 'Набери ответ клавишами внизу', en: 'Type the answer on the keys below' },
  benefitMath1: { ru: 'Считать в уме без калькулятора', en: 'Calculate without a calculator' },
  benefitMath2: { ru: 'Быстрее работать с числами в работе', en: 'Crunch numbers at work faster' },
  benefitMath3: { ru: 'Уверенность с цифрами', en: 'Confidence with numbers' },
  
  // Settings
  darkTheme: { ru: 'Темная тема', en: 'Dark Theme' },
  language: { ru: 'Язык', en: 'Language' },
  russian: { ru: 'Русский', en: 'Russian' },
  english: { ru: 'Английский', en: 'English' },
  
  // Game UI
  start: { ru: 'Начать', en: 'Start' },

  // ─── Зарядка по времени суток (v1.179) ───────────────────────────────────
  // Одна кнопка вместо двух: подпись меняется по часам, по тапу открывается
  // выбор, где нужный набор уже выбран, но доступны и остальные. Границы часов
  // согласованы с Денисом: 5-12 · 12-18 · 18-00 · 00-05.
  warmupPickerTitle: { ru: 'Зарядка', en: 'Workout' },
  homeStartWorkout: { ru: 'Начать зарядку', en: 'Start workout' },
  homeOpenWorkout: { ru: 'К зарядке', en: 'Choose workout' },
  warmupPickerHint:  { ru: 'Выбрано по времени суток — можно взять любой другой', en: 'Picked by time of day — you can take any other' },
  slotMorning:      { ru: 'Утренняя', en: 'Morning' },
  slotDay:          { ru: 'Дневная', en: 'Daytime' },
  slotEvening:      { ru: 'Вечерняя', en: 'Evening' },
  workoutSlotMorning: { ru: 'Утро', en: 'Morning', de: 'Morgen', es: 'Mañana', fr: 'Matin', it: 'Mattina', pt: 'Manhã', ja: '朝', zh: '早晨', ko: '아침', ar: 'صباح', hi: 'सुबह' },
  workoutSlotDay: { ru: 'День', en: 'Day', de: 'Tag', es: 'Día', fr: 'Journée', it: 'Giorno', pt: 'Dia', ja: '昼', zh: '白天', ko: '낮', ar: 'نهار', hi: 'दिन' },
  workoutSlotEvening: { ru: 'Вечер', en: 'Evening', de: 'Abend', es: 'Tarde', fr: 'Soir', it: 'Sera', pt: 'Tarde', ja: '夕方', zh: '傍晚', ko: '저녁', ar: 'مساء', hi: 'शाम' },
  workoutSlotNight: { ru: 'Ночь', en: 'Night', de: 'Nacht', es: 'Noche', fr: 'Nuit', it: 'Notte', pt: 'Noite', ja: '夜', zh: '夜间', ko: '밤', ar: 'ليل', hi: 'रात' },
  workoutHeroMorning: { ru: 'Утренняя зарядка', en: 'Morning workout', de: 'Morgentraining', es: 'Entreno matutino', fr: 'Séance du matin', it: 'Allenamento mattutino', pt: 'Treino matinal', ja: '朝のトレーニング', zh: '早间训练', ko: '아침 훈련', ar: 'تمرين الصباح', hi: 'सुबह का अभ्यास' },
  workoutHeroDay: { ru: 'Дневная зарядка', en: 'Daytime workout', de: 'Tagtraining', es: 'Entreno diurno', fr: 'Séance de jour', it: 'Allenamento diurno', pt: 'Treino diurno', ja: '昼のトレーニング', zh: '日间训练', ko: '낮 훈련', ar: 'تمرين النهار', hi: 'दिन का अभ्यास' },
  workoutHeroEvening: { ru: 'Вечерняя зарядка', en: 'Evening workout', de: 'Abendtraining', es: 'Entreno de tarde', fr: 'Séance du soir', it: 'Allenamento serale', pt: 'Treino ao entardecer', ja: '夕方のトレーニング', zh: '傍晚训练', ko: '저녁 훈련', ar: 'تمرين المساء', hi: 'शाम का अभ्यास' },
  workoutHeroNight: { ru: 'Ночная зарядка', en: 'Night workout', de: 'Nachttraining', es: 'Entreno nocturno', fr: 'Séance de nuit', it: 'Allenamento notturno', pt: 'Treino noturno', ja: '夜のトレーニング', zh: '夜间训练', ko: '밤 훈련', ar: 'تمرين الليل', hi: 'रात का अभ्यास' },
  // 06.08: назад к «Ночной». «Не спится» читалось как отдельная сущность, а не как
  // время суток зарядки — Валя дословно: «непонятно написано не спица… в итоге когда
  // заходишь, там все зарядки». Денис: «это зарядка вечерняя, дневная или ночная».
  // Мягкость смысла осталась в описании и в пометке «не тренировка».
  slotNight:        { ru: 'Ночная', en: 'Night' },
  slotMorningDesc:  { ru: 'Разогнать голову на день', en: 'Get your head going for the day' },
  slotDayDesc:      { ru: 'Короткий перерыв в работе', en: 'A short break from work' },
  slotEveningDesc:  { ru: 'Спокойные игры и дыхание', en: 'Calm games and breathing' },
  slotNightDesc:    { ru: 'Не спится — головоломки без спешки, потом дыхание', en: 'Can’t sleep — unhurried puzzles, then breathing' },
  slotNightNote:    { ru: 'Это не тренировка: очки не начисляются и стрик не растёт', en: 'Not a workout: no points, no streak' },
  restart: { ru: 'Заново', en: 'Restart' },
  a11yResetLevel: { ru: 'Начать заново с первого уровня', en: 'Restart from level one' },
  back: { ru: 'Назад', en: 'Back' },
  time: { ru: 'Время', en: 'Time' },
  score: { ru: 'Счёт', en: 'Score' },
  level: { ru: 'Уровень', en: 'Level' },
  trailStep: { ru: 'Шаг тропы', en: 'Trail step' },
  size: { ru: 'Размер', en: 'Size' },
  mode: { ru: 'Режим', en: 'Mode' },
  colorMode: { ru: 'Цветной', en: 'Color' },
  bwMode: { ru: 'Чёрно-белый', en: 'B&W' },
  memorize: { ru: 'Запомните', en: 'Memorize' },
  recall: { ru: 'Вспомните', en: 'Recall' },
  correct: { ru: 'Правильно', en: 'Correct' },
  incorrect: { ru: 'Неправильно', en: 'Incorrect' },
  complete: { ru: 'Завершено', en: 'Complete' },
  bestTime: { ru: 'Лучшее время', en: 'Best Time' },
  totalGames: { ru: 'Всего игр', en: 'Total Games' },
  averageTime: { ru: 'Среднее время', en: 'Average Time' },
  progress: { ru: 'Прогресс', en: 'Progress' },
  words: { ru: 'слов', en: 'words' },
  numbers: { ru: 'чисел', en: 'numbers' },
  find: { ru: 'Найдите', en: 'Find' },
  field: { ru: 'Поле', en: 'Field' },
  joker: { ru: 'Джокер', en: 'Joker' },
  // v1.27.0 (Полиглот): скрипт-режимы в Корректуре/Шульте
  scriptLabel: { ru: 'Алфавит', en: 'Script' },
  scriptLatin: { ru: 'Латиница', en: 'Latin' },
  scriptCyrillic: { ru: 'Кириллица', en: 'Cyrillic' },
  scriptGreek: { ru: 'Греческий', en: 'Greek' },
  scriptDevanagari: { ru: 'Деванагари', en: 'Devanagari' },
  scriptHiragana: { ru: 'Хирагана', en: 'Hiragana' },
  scriptHanzi: { ru: 'Иероглифы', en: 'Hanzi' },
  scriptDigits: { ru: 'Цифры', en: 'Digits' },
  // v1.28.0 (Полиглот): SRS-словарь
  vocabSrs: { ru: 'Словарь SRS', en: 'Vocab SRS' },
  vocabSrsDesc: { ru: 'Учи слова: интервальные повторы', en: 'Learn words with spaced repetition' },
  vocabSrsIntroDesc: {
    ru: 'Вспомни перевод слова на экране: выбери его из вариантов или напечатай, если включена печать. Слово, в котором ошибся, вернётся сегодня же, а верное — через несколько дней.\n\nЯдро заучивания словаря — интервальные повторы (SM-2, как в Anki). Квиз: слово → 4 варианта перевода. Ошибся — карточка вернётся сегодня же; ответил — уйдёт на 1 → 3 → 7+ дней, точно перед моментом забывания. Оценка автоматическая: быстрый верный ответ двигает интервал сильнее. Свои списки — добавь слова курса в формате «слово = перевод». Прогресс по каждой языковой паре отдельный.',
    en: 'Recall the translation of the word on screen: pick it from the options, or type it if typing is on. A word you miss comes back today; one you get right comes back in a few days.\n\nThe core of vocabulary learning — spaced repetition (SM-2, Anki-style). A quiz: word → 4 translation options. Miss it and the card returns today; get it and it moves out 1 → 3 → 7+ days, right before you would forget. Grading is automatic: a fast correct answer pushes the interval further. Add your own course words as “word = translation”. Progress is tracked per language pair.',
  },
  benefitVocab1: { ru: 'Словарный запас растёт каждый день', en: 'Vocabulary grows every day' },
  benefitVocab2: { ru: 'Повторы точно перед забыванием', en: 'Reviews right before you forget' },
  benefitVocab3: { ru: 'Свои списки слов под твой курс', en: 'Your own word lists for your course' },
  skillVocabulary: { ru: 'Тренируем: словарный запас', en: 'Training: vocabulary' },
  srsNewPerSession: { ru: 'Новых за сессию', en: 'New per session' },
  srsDirection: { ru: 'Направление', en: 'Direction' },
  srsRecognize: { ru: 'Узнавание', en: 'Recognition' },
  srsRecall: { ru: 'Припоминание', en: 'Recall' },
  srsMyWords: { ru: 'Мои слова', en: 'My words' },
  srsAddWordsHint: { ru: 'По строке на пару: слово = перевод', en: 'One pair per line: word = translation' },
  srsAdded: { ru: 'Добавлено', en: 'Added' },
  srsAddBtn: { ru: 'Добавить', en: 'Add' },
  srsLearnedLabel: { ru: 'Выучено', en: 'Learned' },
  srsDueLabel: { ru: 'К повтору', en: 'Due' },
  srsOwnLabel: { ru: 'Своих', en: 'Own' },
  srsAllDone: { ru: 'На сегодня всё!', en: 'All done for today!' },
  srsListen: { ru: 'Прослушать', en: 'Listen' },
  srsPronunciationUnavailable: { ru: 'Озвучка недоступна на этом устройстве.', en: 'Pronunciation is unavailable on this device.' },
  srsNextDue: { ru: 'Следующий повтор', en: 'Next review' },
  srsNew: { ru: 'новое', en: 'new' },
  // v1.105.0 «Слепые шахматы» — держи позицию в голове (идея Дениса, подготовка к слепой игре)
  chessBlind: { ru: 'Доска в уме', en: 'Board in Mind' },
  chessBlindDesc: { ru: 'Тренажёр визуализации доски: поля, конь, память', en: 'Board visualization trainer: squares, knight, memory' },
  chessBlindIntroDesc: {
    ru: 'ДВА РЕЖИМА. Серия из трёх заданий на ОДНОЙ позиции из реальной партии: сперва сравнить два поля по цвету, потом — дойдёт ли конь с одного на другое за N ходов, потом — стояла ли на поле названная фигура. Разница во времени между заданиями показывает, чего вам стоит применить правило хода и чего — удержать позицию в голове. Доски во время вопросов нет: она живёт в голове, иначе это не замер. Второй режим — партия: позицию из реальной задачи показывают на несколько секунд, потом фигуры превращаются в одинаковые фишки и ходят вслепую. ⚠️ Это тренажёр визуализации доски, а не воспроизведение научной методики: позиции взяты из заготовленной офлайн выборки живых задач (Lichess, общественное достояние), а разница во времени — цена одного добавленного правила в этой партии на этой позиции, и ничего сверх того.',
    en: 'TWO MODES. A series of three tasks on ONE position from a real game: first compare two squares by colour, then tell whether a knight gets from one to the other in N moves, then whether a named piece stood on a square. The time difference between tasks shows what it costs you to apply the move rule, and what it costs to hold the position in your head. There is no board on screen during the questions: it lives in your head, otherwise this is not a measurement. The second mode is a game: a position from a real puzzle is shown for a few seconds, then the pieces turn into identical tokens and move blindfolded. ⚠️ This is a board visualization trainer, not a reproduction of a scientific paradigm: positions come from an offline sample of real puzzles (Lichess, public domain), and the time difference is the cost of one added rule in this game on this position, nothing beyond that.',
  },
  benefitChessBlind1: { ru: 'Координаты доски без пересчёта по клеткам', en: 'Board coordinates without counting squares' },
  benefitChessBlind2: { ru: 'Шаг к игре вслепую', en: 'A step toward blindfold play' },
  benefitChessBlind3: { ru: 'Удержание картинки в уме — в любом деле', en: 'Holding a picture in your mind — in any field' },
  // v1.104.0 (Полиглот TIER 2 — аудио): фонемы, псевдослова, слуховой охват
  skillListening: { ru: 'Тренируем: восприятие на слух', en: 'Training: listening' },
  phonemePairs: { ru: 'Фонемы: минимальные пары', en: 'Phonemes: Minimal Pairs' },
  phonemePairsDesc: { ru: 'Услышь разницу: ship или sheep?', en: 'Hear the difference: ship or sheep?' },
  /*
   * 🎓 РАЗБОР «ФОНЕМНЫХ ПАР» (30.09.2026): узнать, где пара расходится, и слушать только это место.
   * {da}/{db} — место расхождения по написанию (ru/es/pt) или по пиньиню (zh); у en/de — гласный.
   */
  teachPhIntro: { ru: 'В паре слова различаются ОДНИМ звуком. Узнайте, где они расходятся, и слушайте только это место — остальное у них общее.', en: 'The two words differ in ONE sound. Find where they split and listen only to that spot — the rest is shared.' },
  teachPhSpot: { ru: '«{a}» и «{b}» расходятся в одном месте: {da} против {db}. Послушайте оба.', en: '“{a}” and “{b}” split in one spot: {da} versus {db}. Listen to both.' },
  teachPhVowel: { ru: '«{a}» и «{b}» различаются только гласным в середине слова, а написание здесь подсказывает плохо. Послушайте оба.', en: '“{a}” and “{b}” differ only in the vowel in the middle, and the spelling is a poor guide here. Listen to both.' },
  teachPhProbe: { ru: 'Сейчас прозвучит одно из двух. Слушайте только место различия.', en: 'Now you will hear one of the two. Listen only to the spot where they differ.' },
  teachPhAnswerSpot: { ru: 'Прозвучало «{w}» — в месте различия было {dx}.', en: 'That was “{w}” — the differing spot had {dx}.' },
  teachPhAnswerVowel: { ru: 'Прозвучало «{w}» — различие было в гласном.', en: 'That was “{w}” — the difference was in the vowel.' },
  teachPhDone: { ru: 'Так и отвечайте: знаете, где пара расходится, — слушаете только это место.', en: 'Answer the same way: know where the pair splits, and listen only to that spot.' },
  pseudowordEcho: { ru: 'Эхо: псевдослова', en: 'Echo: Pseudowords' },
  pseudowordEchoDesc: { ru: 'Услышал выдуманное слово — найди его написание', en: 'Hear a made-up word — pick its spelling' },
  /*
   * 🎓 РАЗБОР «ЭХА ПСЕВДОСЛОВ» (30.09.2026): слушать по звукам и отбрасывать вариант, где место не
   * совпало. {v} — ловушка, {a} → {b} — что было в слове и что стоит в ловушке (вид — из генератора игры).
   */
  teachEchoIntro: { ru: 'Псевдослово не угадать по смыслу — его можно только услышать по звукам, слева направо. Ловушки отличаются от него одним местом.', en: 'A pseudoword cannot be guessed from meaning — you can only hear it sound by sound, left to right. The traps differ from it in one spot.' },
  teachEchoListen: { ru: 'Слушайте: держите в голове звуки по порядку, а не общее впечатление.', en: 'Listen: keep the sounds in order in your head, not the overall impression.' },
  teachEchoVowel: { ru: '«{v}» — подменена гласная: {b} вместо {a}. Отбрасываем.', en: '“{v}” — a vowel is swapped: {b} instead of {a}. Rule it out.' },
  teachEchoConsonant: { ru: '«{v}» — подменена согласная: {b} вместо {a}. Отбрасываем.', en: '“{v}” — a consonant is swapped: {b} instead of {a}. Rule it out.' },
  teachEchoSwap: { ru: '«{v}» — соседние звуки переставлены: {b} вместо {a}. Отбрасываем.', en: '“{v}” — neighbouring sounds are switched: {b} instead of {a}. Rule it out.' },
  teachEchoDouble: { ru: '«{v}» — лишний звук: {b} вместо {a}. Отбрасываем.', en: '“{v}” — an extra sound: {b} instead of {a}. Rule it out.' },
  teachEchoPick: { ru: 'Остаётся «{w}» — его и произнесли.', en: 'That leaves “{w}” — that is what was said.' },
  teachEchoDone: { ru: 'Так и отвечайте: слушайте звуки по порядку и отбрасывайте вариант, где хоть одно место не совпало.', en: 'Answer the same way: follow the sounds in order and rule out any option where even one spot does not match.' },
  listeningSpan: { ru: 'Слуховой охват', en: 'Listening Span' },
  listeningSpanDesc: { ru: 'Слова на слух — повтори порядок', en: 'Hear the words — repeat the order' },
  // v1.29.0 (Полиглот TIER 1 п.2/4/5): лексическое решение, Cloze, сортировка слов
  lexicalDecision: { ru: 'Слово или нет?', en: 'Word or Not?' },
  lexicalDecisionDesc: { ru: 'Реальное слово — или подделка?', en: 'Real word — or a fake?' },
  lexicalDecisionIntroDesc: {
    ru: 'Классический тест лексического решения: на экране строка целевого языка — настоящее слово или правдоподобная подделка (одна-две буквы заменены). Решай как можно быстрее. Скорость и точность отражают, насколько быстро слова достаются из ментального лексикона — главный показатель автоматизации языка. Для китайского «не-слово» = сочетание иероглифов, которого нет в учебном словаре.',
    en: 'The classic lexical decision task: a string in the target language appears — a real word or a plausible fake (one or two letters swapped). Decide as fast as you can. Speed and accuracy reflect how quickly words are retrieved from your mental lexicon — the key marker of language automaticity. For Chinese, a “non-word” is a character combination not present in the training dictionary.',
  },
  benefitLd1: { ru: 'Быстрый доступ к словам', en: 'Faster word retrieval' },
  benefitLd2: { ru: 'Автоматизация лексикона L2', en: 'L2 lexicon automaticity' },
  benefitLd3: { ru: 'Чутьё на орфографию языка', en: 'Feel for the spelling of the language' },
  ldHint: { ru: 'Это настоящее слово?', en: 'Is this a real word?' },
  ldWordBtn: { ru: 'Слово', en: 'Word' },
  ldNonwordBtn: { ru: 'Не слово', en: 'Not a word' },
  // 02.10.2026 (d0ad03d9): режим «По норме?» — ненормативные формы данными (src/constants/nonstandardForms.ts)
  ldModeNorm: { ru: 'По норме?', en: 'Standard or not?' },
  ldModeNormDesc: {
    ru: '«Ихний», «ложить», «вообщем» живут в речи, но не в литературной норме. Отличите их от нормы — на ошибке покажем, как правильно и почему.',
    en: '“Irregardless”, “could of”, “alot” live in speech but not in standard usage. Tell them from the standard form — after a mistake you will see the correct one and why.',
  },
  ldNormHint: { ru: 'Так по литературной норме?', en: 'Is this standard usage?' },
  ldNormBtn: { ru: 'Норма', en: 'Standard' },
  ldNotNormBtn: { ru: 'Не норма', en: 'Nonstandard' },
  ldNormIsStandard: { ru: 'Норма. Ошибочно: {form}', en: 'Standard. The error would be: {form}' },
  ldNormShouldBe: { ru: 'По норме: {norm}', en: 'Standard: {norm}' },
  ldNormTiers: { ru: 'Что попадётся: {t}', en: 'What comes up: {t}' },
  ldNormTier1: { ru: 'просторечные формы', en: 'vernacular forms' },
  ldNormTier2: { ru: 'написание и выражения', en: 'spelling and set phrases' },
  ldNormTier3: { ru: 'ударение и спутанные слова', en: 'stress and mixed-up words' },
  nsRule_possessive: { ru: 'Притяжательное местоимение не изменяется и не получает суффикса.', en: 'The possessive pronoun takes no endings or suffixes.' },
  nsRule_verbForm: { ru: 'Нелитературная форма глагола.', en: 'A nonstandard verb form.' },
  nsRule_wordForm: { ru: 'Нелитературная форма слова.', en: 'A nonstandard word form.' },
  nsRule_sound: { ru: 'В слово попало просторечное произношение: лишний, пропущенный или искажённый звук.', en: 'A vernacular pronunciation got into the word: an extra, dropped or changed sound.' },
  nsRule_wordChoice: { ru: 'В норме здесь другое слово.', en: 'Standard usage takes a different word here.' },
  nsRule_spelling: { ru: 'Ошибка в написании: так слово не пишется.', en: 'A spelling error: the word is not written this way.' },
  nsRule_separate: { ru: 'Пишется раздельно.', en: 'Written as separate words.' },
  nsRule_eggcorn: { ru: 'Выражение переделано на слух: звучит похоже, но слова другие.', en: 'A phrase reshaped by ear: it sounds alike, but the words are different.' },
  nsRule_misheard: { ru: 'Сокращение ’ve услышано как of — по норме have.', en: 'The contraction ’ve was heard as “of” — the standard form is “have”.' },
  nsRule_doubleNegative: { ru: 'Двойное отрицание: ir- и -less говорят одно и то же.', en: 'A double negative: ir- and -less both negate.' },
  nsRule_stress: { ru: 'Ударение — по орфоэпическому словарю.', en: 'Stress as given in the pronunciation dictionary.' },
  nsRule_confused: { ru: 'Спутаны слова, которые звучат одинаково.', en: 'Words that sound alike were mixed up.' },
  cloze: { ru: 'Cloze: фразы', en: 'Cloze' },
  clozeDesc: { ru: 'Какое слово пропущено во фразе?', en: 'Which word is missing?' },
  clozeIntroDesc: {
    ru: 'Фраза на целевом языке с пропуском — выбери слово, которое туда подходит. Грамматика и значение проверяются вместе: дистракторы взяты из той же смысловой категории, поэтому угадать по форме не выйдет. Тренирует извлечение слова в живом контексте — так слова реально используются в речи.',
    en: 'A sentence in the target language with a gap — pick the word that fits. Grammar and meaning are tested together: distractors come from the same semantic category, so you can’t guess by form. Trains word retrieval in real context — the way words are actually used in speech.',
  },
  benefitCloze1: { ru: 'Слова в живом контексте', en: 'Words in real context' },
  benefitCloze2: { ru: 'Грамматика без зубрёжки', en: 'Grammar without drilling' },
  benefitCloze3: { ru: 'Готовые фразы для речи', en: 'Ready-made phrases for speaking' },
  clozeHint: { ru: 'Выбери пропущенное слово', en: 'Pick the missing word' },
  semanticSort: { ru: 'Сортировка слов', en: 'Word Sort' },
  semanticBasketMode: { ru: 'Корзины', en: 'Baskets' },
  semanticSingleMode: { ru: 'По одному слову', en: 'One word at a time' },
  semanticBasketHelp: { ru: 'Перенеси слова в подходящие корзины или выбери слово и нажми на корзину. Для прохода нужно минимум 80% верных первых попыток.', en: 'Drag words into the matching baskets, or tap a word and then a basket. Pass with at least 80% correct first attempts.' },
  semanticSortDesc: { ru: 'К какой категории относится слово?', en: 'Which category does the word belong to?' },
  semanticSortIntroDesc: {
    ru: 'Слово на целевом языке — отнеси его к правильной категории (еда? животное? действие?). Категоризация без перевода = прямой доступ к значению L2, минуя родной язык. Именно так слова закрепляются «насовсем»: не «perro = собака», а perro → 🐾.',
    en: 'A word in the target language — assign it to the right category (food? animal? action?). Categorising without translating = direct access to L2 meaning, bypassing your native language. That is how words stick for good: not “perro = dog”, but perro → 🐾.',
  },
  benefitSort1: { ru: 'Значения без перевода', en: 'Meaning without translation' },
  benefitSort2: { ru: 'Прочные семантические связи', en: 'Strong semantic links' },
  benefitSort3: { ru: 'Скорость понимания L2', en: 'Faster L2 comprehension' },
  softEntryContinue: { ru: 'Дальше', en: 'Continue' },
  softEntryDemoTitle: { ru: 'Разберём один ход', en: 'One move, explained' },
  softEntryKeenRule: { ru: 'Клетки в одной рамке дают число со знаком: здесь 1 + 2 = 3.', en: 'Cells inside one cage make the shown number: here 1 + 2 = 3.' },
  softEntryPracticeCaption: { ru: 'Тренировка без зачёта: номер и звёзды не меняются.', en: 'Practice only: your level number and stars stay unchanged.' },
  softEntryShowMove: { ru: 'Показать ход', en: 'Show the move' },
  softEntrySoloRule: { ru: 'В блоке каждый знак встречается один раз. Три уже стоят — остался последний.', en: 'Each symbol appears once per block. Three are placed — one is left.' },
  softEntryTowersRule: { ru: 'Смотрим с края ряда: высокая башня закрывает те, что за ней. Число у края — сколько башен видно.', en: 'Look from the row edge: a taller tower hides the ones behind it. The clue says how many you can see.' },
  softEntryUnequalRule: { ru: 'Знак между клетками показывает, где число меньше: 1 < 2.', en: 'The sign between cells points to the smaller number: 1 < 2.' },
  softEntryPegsRule: { ru: 'Прыгни колышком через соседний в пустую лунку — средний колышек снимается.', en: 'Jump a peg over its neighbour into the empty hole — the peg in between is removed.' },
  softEntrySignpostRule: { ru: 'Стрелка из клетки показывает, куда встаёт следующее число.', en: 'The arrow from a cell shows where the next number goes.' },
  softEntryInertiaRule: { ru: 'Шар катится в выбранную сторону до самой стены и собирает алмазы по пути.', en: 'The ball rolls in the chosen direction until the wall, collecting gems on the way.' },
  softEntryMinesRule: { ru: 'Число — сколько мин вокруг клетки. У этой „1“ закрыта только одна — там мина.', en: 'The number says how many mines touch the cell. This “1” has only one hidden neighbour — the mine is there.' },
  softEntryMosaicRule: { ru: 'Число — сколько закрашенных клеток вокруг него, считая саму клетку.', en: 'The number counts the filled cells around it, including the cell itself.' },
  softEntryPatternRule: { ru: 'Число у ряда — сколько клеток подряд закрасить в этом ряду.', en: 'The clue by a row says how many cells in a row to fill there.' },
  softEntryRangeRule: { ru: 'Число — размер своей белой области: у „2“ ровно две белые клетки.', en: 'The number is the size of its white area: a “2” owns exactly two white cells.' },
  softEntryMagnetsRule: { ru: 'Магнит — пара полюсов: у каждого „+“ рядом свой „−“.', en: 'A magnet is a pair of poles: every “+” has its “−” next to it.' },
  softEntryPalisadeRule: { ru: 'Каждая область — ровно заданное число клеток: здесь по две.', en: 'Every region holds exactly the given number of cells: two here.' },
  softEntryLightUpRule: { ru: 'Лампа светит вдоль ряда и столбца, а число на стене — сколько ламп её касается.', en: 'A bulb lights its row and column; the number on a wall says how many bulbs touch it.' },
  softEntryTentsRule: { ru: 'У каждого дерева своя палатка рядом, а палатки не касаются друг друга.', en: 'Every tree has its own tent next to it, and tents never touch.' },
  softEntryRectanglesRule: { ru: 'Каждый прямоугольник держит одно число — свою площадь: у „4“ четыре клетки.', en: 'Every rectangle holds one number — its area: a “4” spans four cells.' },
  softEntryGuessRule: { ru: 'Закрашенная точка — цвет на своём месте, пустая — цвет есть, но не там.', en: 'A filled dot means a colour in the right place; a hollow one means a right colour in the wrong place.' },
  softEntryDominosaRule: { ru: 'Каждая пара чисел — одна костяшка: обведи соседей и не повторяй пару.', en: 'Every pair of numbers is one domino: mark the neighbours and never repeat a pair.' },
  softEntryMapRule: { ru: 'Области с общей границей красятся в разные цвета: рядом с первым — второй.', en: 'Regions sharing a border take different colours: next to the first comes the second.' },
  softEntryFloodRule: { ru: 'Выбранный цвет заливает всё, что уже держит угол: так поле растёт.', en: 'The colour you pick floods everything the corner already holds — that is how the field grows.' },
  softEntrySameGameRule: { ru: 'Группа из двух и больше одинаковых клеток снимается одним касанием.', en: 'A group of two or more matching cells is removed with one tap.' },
  sortHint: { ru: 'К какой категории относится слово?', en: 'Pick the category this word belongs to' },
  sortRounds: { ru: 'Раундов', en: 'Rounds' },
  sortCats: { ru: 'Категорий на раунд', en: 'Categories per round' },
  // Категории словаря (TRANSLATION_VOCAB.cat)
  catVocab_concepts: { ru: 'Понятия', en: 'Concepts' },
  catVocab_numbers: { ru: 'Числа', en: 'Numbers' },
  catVocab_people: { ru: 'Люди и семья', en: 'People & family' },
  catVocab_body: { ru: 'Тело', en: 'Body' },
  catVocab_food: { ru: 'Еда и напитки', en: 'Food & drink' },
  catVocab_animals: { ru: 'Животные', en: 'Animals' },
  catVocab_nature: { ru: 'Природа', en: 'Nature' },
  catVocab_colors: { ru: 'Цвета', en: 'Colors' },
  catVocab_home: { ru: 'Дом и вещи', en: 'Home & things' },
  catVocab_places: { ru: 'Места', en: 'Places' },
  catVocab_time: { ru: 'Время', en: 'Time' },
  catVocab_verbs: { ru: 'Действия', en: 'Actions' },
  catVocab_adjectives: { ru: 'Признаки', en: 'Qualities' },
  catVocab_basics: { ru: 'Базовые слова', en: 'Basic words' },
  cognitiveGames: { ru: 'Когнитивные игры', en: 'Cognitive Games' },
  trainYourBrain: { ru: 'Тренируйте мозг', en: 'Train Your Brain' },

  // Web-demo (публичный /play/ = только демо; полная версия — в приложении)
  demoTitle: { ru: '60+ тренажёров для памяти, внимания и логики', en: '60+ workouts for memory, attention and logic' },
  demoSubtitle: { ru: 'Это демо. Полная версия — в приложении: все игры, уровни и статистика.', en: 'This is a demo. Get the app for all games, levels and stats.' },
  demoDownloadCta: { ru: 'Скачать приложение', en: 'Download the app' },
  demoResultCta: { ru: 'Скачать приложение — все 60+ игр и уровни', en: 'Get the app — all 60+ games & levels' },
  selectGame: { ru: 'Выберите игру', en: 'Select a Game' },
  gameResult: { ru: 'Результат игры', en: 'Game Result' },
  yourTime: { ru: 'Ваше время', en: 'Your Time' },
  yourScore: { ru: 'Ваш счёт', en: 'Your Score' },
  goHome: { ru: 'На главную', en: 'Go Home' },
  /** «Чёт-нечет» — первая головоломка на движке Тэтхэма (Unruly). */
  puzzlesUnruly: { ru: 'Чёт-нечет', en: 'Odd or Even' },
  /* 🔴 ПРАВИЛА ПИШУТСЯ НА ВОПРОС «КУДА НАЖИМАТЬ», А НЕ «В ЧЁМ ЦЕЛЬ».
     Жалоба 16.09.2026 (задача 2b774e8b): четыре РАЗНЫЕ головоломки брошены за 90 секунд
     подряд с текстом «Как играть? Где справка?» — при том что кнопка «Правила» видна на
     всех четырёх кадрах. За ней лежал один текст на сорок две игры.
     Образец для владельцев режимов: сперва правило доски, потом ЧЕМ делается ход и что
     делает долгое нажатие ИМЕННО ЗДЕСЬ, в конце — общий хвост про меню паузы.
     Ключ режима: `<nameKey>IntroDesc`, раскладка режимов по разделам — STRUCTURE.md. */
  puzzlesUnrulyIntroDesc: { ru: 'Доска заполняется чёрными и белыми клетками по трём правилам: в каждой строке и в каждом столбце чёрных ровно столько же, сколько белых; трёх одинаковых подряд не бывает ни по горизонтали, ни по вертикали; двух одинаковых строк или столбцов тоже. Начинают с расставленных клеток — они не меняются. Тычок перебирает пусто → чёрное → белое; включи ⇄ под полем — и тычки пойдут в обратную сторону.', en: 'Fill the grid with black and white cells under three rules: every row and every column holds as many black cells as white; no three of a kind ever sit in a row, across or down; and no two rows or columns are identical. The cells you start with are fixed. A tap cycles empty → black → white; switch on ⇄ under the board and taps cycle the other way.' },
  puzzlesSlantIntroDesc: { ru: 'В каждой клетке надо провести одну диагональ — либо «/», либо «\\». Числа стоят в узлах сетки и говорят, сколько концов диагоналей сходится ИМЕННО в этом узле: 0 — ни одной, 4 — все четыре. И главное ограничение: линии не должны образовать ни одной замкнутой петли, даже большой. Нажатие по клетке меняет наклон, кнопка «Второе действие» — меняет в обратную сторону.', en: 'Draw exactly one diagonal in every cell — either “/” or “\\”. The numbers sit on grid corners and say how many diagonal ends meet AT THAT corner: 0 means none, 4 means all four. The key restriction: the lines must never form a closed loop, however large. A tap flips the slash, the “Second action” button flips it the other way.' },
  puzzlesBlackBoxIntroDesc: { ru: 'В закрытом ящике спрятаны шары, и найти их надо, не заглядывая внутрь. Нажатие на стрелку по краю пускает луч: он летит прямо, но рядом с шаром отклоняется, а попав в шар — гаснет. По тому, из какой точки луч вышел, вернулся назад или не вышел вовсе, положение шаров вычисляется однозначно. Нажатие по клетке внутри ящика ставит догадку «здесь шар», кнопка «Второе действие» помечает клетку как пустую, чтобы не путаться. Когда все шары расставлены, ящик открывается и показывает, где они были.', en: 'Balls are hidden inside a closed box and you must find them without looking in. Tapping an arrow on the edge fires a beam: it travels straight, deflects when it passes beside a ball, and is absorbed when it hits one. From where the beam comes out, returns, or fails to appear at all, the positions follow with certainty. Tapping a cell inside places a guess “a ball is here”, the “Second action” button marks the cell as empty so you don’t lose track. Place every ball and the box opens to show where they really were.' },
  puzzlesGuessIntroDesc: { ru: 'Загадан ряд цветов, и его надо угадать за несколько попыток. Собираешь свой ряд и подтверждаешь; в ответ выставляются метки: сколько цветов стоят на СВОИХ местах и сколько угаданы, но стоят не там. Какой метке какой цвет соответствует — не говорят, поэтому каждая попытка это вывод из прошлых, а не перебор. Цвет ставится протяжкой из лотка слева в ячейку ряда или цифрой под полем — по порядку слева направо. Лишнюю фишку утащи с поля. Полный ряд засчитывается нажатием на метки справа от него. Кнопка «Оставить»: включи её и нажми на фишку — в следующей попытке она будет стоять сама.', en: 'A row of colours is hidden and you have a limited number of tries to name it. Build your row and submit; the answer comes back as markers: how many colours sit in the RIGHT place, and how many are in the code but placed elsewhere. Which marker belongs to which peg is never revealed, so every try is a deduction from the previous ones rather than a sweep. Drag a colour from the tray on the left into a slot of your row, or press a number under the board — colours fill the row from left to right. Drag a peg off the board to remove it. When the row is full, tap the markers to its right to submit it. The Keep button: switch it on and tap a peg — it will already be in place on your next try.' },
  /**
   * 🔴 ЧТО ДВИЖОК СЧИТАЕТ САМ — подписи для слота «ход партии» в шапке. Замер
   * 10.09.2026: строку состояния дают 14 движков из 40, и у двенадцати она меняется
   * по ходу игры. Показывать его текст как есть нельзя — он английский, — поэтому из
   * строки достаются числа, а подпись берётся отсюда (`tatham-bridge/status.ts`).
   */
  /**
   * Подрыв у «Сапёра» и «Инерции». Формулировка не «проиграл»: по замыслу автора это
   * ход, который отменяют и играют дальше (`mines.c:5606`, `inertia.c:2191`).
   */
  // «Стереть» в словаре уже есть ключом `a11yErase` — ряд цифр берёт его, своего не заводим.
  /**
   * Ходов больше нет («Снос групп», «Заливка»). Не «проиграл»: партия доиграна до
   * конца, просто без победы, и отменять тут нечего — можно только начать заново.
   */
  /**
   * Тем четырём, где одиночный тычок не делает ничего (замер: 0 откликов из 1704
   * суммарно), а работает только протяжка.
   */
  puzzleDragHint: { ru: '↔ Здесь тянут пальцем, а не касаются', en: '↔ Drag here instead of tapping' },
  puzzleHudLevel: { ru: 'Ступень', en: 'Step' },
  puzzlePalisadeBoardHud: { ar: '{w}×{h}، كل منطقة {size} خلايا', de: '{w}×{h}, Bereiche mit je {size} Feldern', en: '{w}×{h}, regions of {size} cells', es: '{w}×{h}, regiones de {size} celdas', fr: '{w}×{h}, zones de {size} cases', hi: '{w}×{h}, हर क्षेत्र में {size} खाने', it: '{w}×{h}, regioni da {size} celle', ja: '{w}×{h}、各領域は{size}マス', ko: '{w}×{h}, 영역당 {size}칸', pt: '{w}×{h}, regiões de {size} células', ru: '{w}×{h}, области по {size} клеток', zh: '{w}×{h}，每个区域 {size} 格' },
  puzzleHudBoard: { ru: 'Доска', en: 'Board' },
  puzzleNextLevel: { ru: 'Следующая ступень', en: 'Next step' },
  puzzleRoundLost: { ru: "Попытка не пройдена. Начните новую или отмените ход для разбора.", en: "Attempt not passed. Start again or undo a move to review." },
  puzzleSameGameLeft: { ru: 'Осталось плиток: {left} · цель: не больше {goal}', en: 'Tiles left: {left} · goal: {goal} or fewer' },
  puzzleSameGameStuck: { ru: 'Ходов больше нет: осталось {left}, а нужно не больше {goal}.', en: 'No moves left: {left} tiles remain, the goal is {goal} or fewer.' },
  puzzleFloodLimit: { ru: "Не удалось уложиться в лимит: {moves} / {limit} ходов. Попробуйте ещё раз.", en: "Move limit reached: {moves} / {limit} moves. Try again." },
  puzzleLossReview: { ru: "Разбор после поражения — без нового зачёта. Для прохождения начните новую попытку.", en: "Review after a loss — no new credit. Start a fresh attempt to progress." },
  puzzleTapHint: { ru: 'Тычок отмечает клетку', en: 'A tap marks a cell' },
  puzzleErrUnknownMode: { ru: 'режим {mode} движку неизвестен', en: 'the engine does not know the mode {mode}' },
  puzzleErrNoGame: { ru: 'движок не знает игру {game}', en: 'the engine does not know the game {game}' },
  puzzleErrEngineLoad: { ru: 'движок не загрузился: {error}', en: 'the engine failed to load: {error}' },
  puzzleErrBuild: { ru: 'партия не собралась: {params}', en: 'the game could not be set up: {params}' },
  puzzleNoMoves: { ru: 'Ходов больше нет. Можно начать заново', en: 'No moves left. Start over if you like' },

  puzzleBlownUp: { ru: 'Подорвался. Отмени ход — и играй дальше', en: 'You blew up. Undo the move and carry on' },

  /**
   * «Сокобан»: бочку только толкают. Попав в угол двух стен, она не сдвинется уже
   * никогда — и человек об этом узнаёт, только упёршись. Отчёт 59b99133 (17.09.2026):
   * «если я загнал фигуру так, что не могу вытолкнуть бочку, — партия проиграна или
   * есть способ вытолкать её по диагонали?». По диагонали не ходят: только отмена.
   */
  puzzleBarrelStuck: { ru: 'Бочка застряла в углу. Отмени ход или начни заново', en: 'The barrel is stuck in a corner. Undo the move or start over' },

  /**
   * РАЗБОР ПО ШАГАМ (пилот на «Чёт-нечет», 17.09.2026): решатель ходит как человек и
   * объясняет каждый ход правилом. Приёмы и замер — в шапке `tatham-bridge/unruly-teach.ts`.
   */
  teachTitle: { ru: 'Разбор по шагам', en: 'Step-by-step walkthrough' },
  teachButton: { ru: 'Разбор', en: 'Walkthrough' },
  screenFullscreen: { ru: 'Полный экран', en: 'Full screen' },
  screenStandard: { ru: 'Обычный экран', en: 'Standard screen' },
  teachStepOf: { ru: 'Шаг {i} из {n}', en: 'Step {i} of {n}' },
  /*
   * 🎓 РАЗБОР ИГР НА РЕАКЦИЮ (24.09.2026). У них нет доски и нет пути к решению: там, где
   * головоломке показывают ход, реакции показывают ПРАВИЛО на конкретном стимуле. Поэтому
   * карточка разбора несёт сам стимул и подпись «что здесь верно» — шаг за шагом.
   */
  teachDemoAnswer: { ru: 'Верно: {a}', en: 'Correct: {a}' },
  /* Ответ в играх «жми / держись» — один на всё семейство (go/no-go, стоп-сигнал, CPT, торможение). */
  demoPress: { ru: 'нажать', en: 'press' },
  demoHold: { ru: 'не нажимать', en: 'hold' },
  cptPrevLetter: { ru: 'перед этим была {letter}', en: 'preceded by {letter}' },
  /*
   * 🎓 РАЗБОР СУДОКУ: ИМЕНА ПРИЁМОВ. Показать решение построчно — дело пяти строк и ничему
   * не учит. Каждый шаг называет приём, которым цифра берётся; где ни один не сработал —
   * разбор честно говорит только ход, без выдуманного объяснения.
   */
  teachSudokuNaked: { ru: 'В этой клетке возможна только {d}: остальные цифры уже стоят в её строке, столбце или квадрате.', en: 'Only {d} fits this cell: every other digit already appears in its row, column or box.' },
  teachSudokuHiddenRow: { ru: 'В строке {n} цифре {d} осталось одно место — сюда.', en: 'In row {n} the digit {d} has only one place left — here.' },
  teachSudokuHiddenCol: { ru: 'В столбце {n} цифре {d} осталось одно место — сюда.', en: 'In column {n} the digit {d} has only one place left — here.' },
  teachSudokuHiddenBox: { ru: 'В этом квадрате цифре {d} осталось одно место — сюда.', en: 'In this box the digit {d} has only one place left — here.' },
  sudokuHelpers: { ru: "Помощники", en: "Helpers" },
  sudokuHelpersDesc: { ru: "Счётчик цифр, чистка пометок, подсказка с объяснением", en: "Digit counter, note clean-up, hints that explain" },
  sudokuLeftShort: { ru: "ещё {n}", en: "{n} left" },
  sudokuMarksCleared: { ru: "Убрано пометок: {n}", en: "Notes removed: {n}" },
  sudokuNoteInRow: { ru: "{d} уже есть в этой строке", en: "{d} is already in this row" },
  sudokuNoteInCol: { ru: "{d} уже есть в этом столбце", en: "{d} is already in this column" },
  sudokuNoteInBox: { ru: "{d} уже есть в этом блоке", en: "{d} is already in this block" },
  sudokuHintTitleBox: { ru: "Одно место в квадрате", en: "One place in the box" },
  sudokuHintTitleRow: { ru: "Одно место в строке", en: "One place in the row" },
  sudokuHintTitleCol: { ru: "Одно место в столбце", en: "One place in the column" },
  sudokuHintTitleCell: { ru: "Подходит одна цифра", en: "Only one digit fits" },
  sudokuHintCross: { ru: "В клетках с × мешают другие {d}.", en: "Other {d}s rule out the cells marked ×." },
  sudokuHintPlace: { ru: "Поставить {d}", en: "Place {d}" },
  teachSudokuPlain: { ru: 'Здесь стоит {d}. Простым приёмом эта клетка не берётся — дальше нужен перебор.', en: 'This cell is {d}. No simple technique gets it — from here it takes case analysis.' },
  /*
   * 🎓 РАЗБОР ИГР НА РЕШЕНИЕ ПОД НЕОПРЕДЕЛЁННОСТЬЮ. У них НЕТ верного ответа на отдельной
   * пробе: выигрывает стратегия, а не ход. Поэтому карточка здесь несёт только правило —
   * подписать «верно: качать» значило бы соврать, человек сделает так и проиграет на
   * следующем шаре.
   */
  teachWcstHypothesis: { ru: 'Правило скрыто, и угадать его с одной карточки нельзя. Держите ОДНУ гипотезу — например «сортирую по цвету» — и проверяйте её следующим ходом.', en: 'The rule is hidden and cannot be guessed from one card. Hold ONE hypothesis — say “I am sorting by colour” — and test it with your next move.' },
  teachWcstSwitch: { ru: 'Ошибка здесь — не случайность, а сигнал: признак сменился. Меняйте его по кругу — цвет, форма, число, — а не наугад.', en: 'An error here is not noise but a signal: the feature has changed. Cycle through them — colour, shape, number — instead of guessing.' },
  teachWcstHold: { ru: 'Одна удача ещё не подтверждает гипотезу: карточка могла подойти сразу по двум признакам. Держите правило, пока оно даёт верные ходы.', en: 'One success does not confirm the hypothesis: the card may have matched two features at once. Keep the rule while it keeps working.' },
  teachBartPlan: { ru: 'Каждое накачивание добавляет очки, но лопнувший шар обнуляет раунд целиком. Решайте ДО раунда, на скольких качках заберёте, — и держите это число.', en: 'Every pump adds points, but a burst wipes the whole round. Decide BEFORE the round how many pumps you will take, and stick to that number.' },
  teachBartScout: { ru: 'Где лопается шар, известно только по опыту: первые шары — разведка, а не заработок. Средняя точка взрыва растёт с уровнем, поэтому число пересматривают, а не угадывают.', en: 'Where a balloon bursts is learned only by trying: the first balloons are scouting, not earning. The mean burst point grows with the level, so revise your number instead of guessing it.' },
  teachIowaTotal: { ru: 'Считайте не выигрыш, а ИТОГ по колоде за последние ходы. Колода, которая крупно радует и ещё крупнее штрафует, — невыгодная, даже если только что дала много.', en: 'Track the NET result per deck over recent draws, not the wins. A deck with big rewards and bigger penalties is a losing deck, even right after a big win.' },
  teachIowaSwitch: { ru: 'Проверьте каждую колоду по нескольку раз, прежде чем выбрать. Штрафы приходят редко, и по двум ходам выгодная колода неотличима от разорительной.', en: 'Sample every deck several times before settling. Penalties are rare, and two draws cannot tell a good deck from a ruinous one.' },
  teachPrlNoise: { ru: 'Одна неудача — ещё не смена правила: даже верный цвет иногда не даёт очков. Переключайтесь после двух-трёх неудач подряд, а не после первой.', en: 'One failure is not a rule change: even the right colour sometimes pays nothing. Switch after two or three failures in a row, not after the first.' },
  teachRmetEyes: { ru: 'Смотрите на ГЛАЗА — веки, брови, направление взгляда, — а не на «лицо вообще». Варианты близки по смыслу нарочно, поэтому сравнивайте их между собой, а не с первым впечатлением.', en: 'Look at the EYES — lids, brows, direction of gaze — not at “the face” in general. The options are deliberately close in meaning, so compare them with each other rather than with your first impression.' },
  /*
   * 🎓 РАЗБОР «ПРОЧТИ ЭМОЦИЮ» (веб, 30.09.2026): признаки глаз → сравнение с соседними словами →
   * выбор. Слова и признаки подставляет экран из пунктов самой игры (ITEMS: hint, correct).
   */
  teachRmetCues: { ru: 'Сначала глаза, слова потом. Что видно здесь: {hint}.', en: 'Eyes first, words later. What you can see here: {hint}.' },
  teachRmetCompare: { ru: '«{word}» выглядел бы так: {cues}. Сравните с этими глазами.', en: '“{word}” would look like this: {cues}. Compare it with these eyes.' },
  teachRmetPick: { ru: 'К признакам «{hint}» ближе всего «{word}» — это и ответ.', en: 'The cues “{hint}” fit “{word}” best — that is the answer.' },
  teachRmetDone: { ru: 'Так и отвечайте: признаки глаз → сравнение с соседними словами → выбор того, что ближе к признакам.', en: 'Answer the same way: read the eye cues → compare with the neighbouring words → pick the one closest to the cues.' },
  /*
   * 🎓 РАЗБОР ИГР НА ОБЪЁМ, СЧЁТ И ПОИСК. Верный ответ человек и так видит по итогу раунда —
   * учить надо ПРИЁМУ, которым объём берётся: группировка, траектория, период, опорная примета.
   */
  teachSpanChunks: { ru: 'Память держит не девять цифр, а четыре КУСКА. Разбивайте ряд на группы по три-четыре — «729 · 418» — и проговаривайте их ритмом, как номер телефона.', en: 'Memory holds four CHUNKS, not nine digits. Break the row into groups of three or four — “729 · 418” — and say them in a rhythm, like a phone number.' },
  teachSpanBackward: { ru: 'Обратный порядок не запоминают отдельно: запоминайте ряд как обычно, а разворачивайте уже при ответе — по тем же группам, с конца.', en: 'Do not memorise the reversed order separately: learn the row as usual and reverse it when answering, group by group from the end.' },
  teachSpatialSpanPath: { ru: 'Клетки — не набор точек, а ЛИНИЯ. Соедините их мысленно в ломаную: траектория из пяти узлов держится лучше пяти отдельных мест.', en: 'The cells are not a set of points but a LINE. Join them into a path: a five-node trajectory holds better than five separate places.' },
  teachMatrixShape: { ru: 'Запоминайте ФИГУРУ, которую образуют клетки — букву, угол, линию, — а не каждую клетку отдельно. Одна фигура вместо семи адресов.', en: 'Memorise the SHAPE the cells form — a letter, a corner, a line — instead of each cell. One shape instead of seven addresses.' },
  teachCorsiPath: { ru: 'Запоминайте не блоки по одному, а ПУТЬ, который рисуют вспышки: ведите по ним воображаемую линию. Пять вспышек становятся одним маршрутом — ломаной, буквой, зигзагом.', en: 'Memorise not the blocks one by one but the PATH the flashes trace: run an imaginary line through them. Five flashes become one route — a zigzag, a letter, a hook.' },
  teachCorsiBackward: { ru: 'В обратном режиме не разворачивайте на лету по одной точке. Сначала сложите маршрут вперёд, как его показали, — а при ответе пройдите его с конца.', en: 'In reverse mode do not flip it point by point on the fly. First build the route forwards, as it was shown, then walk it from the end when you answer.' },
  teachCorsiEyes: { ru: 'Ведите взгляд за каждой вспышкой и не отводите его до конца показа. Пропущенная вспышка рвёт весь маршрут — дальше уже угадывание.', en: 'Follow every flash with your eyes and do not look away until the display ends. One missed flash breaks the whole route — after that it is guessing.' },
  teachNbackMatch: { ru: 'Совпадение — когда загорелась та же клетка, что N шагов назад. На 1-back сравнивайте с предыдущей: та же клетка — жмите.', en: 'A match is the same square that lit up N steps back. In 1-back compare with the previous one: same square — press.' },
  teachNbackDepth: { ru: 'На 2-back держите в голове две последние клетки и сдвигайте их, как ленту: новую сравнивайте с той, что была две назад.', en: 'In 2-back keep the last two squares in mind and shift them like a tape: compare each new one with the square two steps back.' },
  teachNbackLure: { ru: 'Ловушка: клетка повторила предыдущую, а не ту, что N назад. Похоже на совпадение, но это не оно — не жмите.', en: 'A trap: the square repeats the previous one, not the one N back. It looks like a match, but it is not — do not press.' },
  teachPicturePairsPlaces: { ru: 'Пока карты открыты, привязывайте картинки к местам: углы, края, середина. Потом открывайте не наугад, а туда, где видели пару.', en: 'While the cards are face up, tie each picture to a place: corners, edges, middle. Then open where you saw its twin, not at random.' },
  teachPicturePairsGroup: { ru: 'С тройками и четвёрками держите в памяти ВСЕ места одной картинки: группа снимается, только когда открыты все её карты подряд.', en: 'With triples and quads, keep EVERY place of one picture in mind: a group clears only when all its cards are opened in a row.' },
  teachPicturePairsSwap: { ru: 'С 22-го уровня после ошибки закрытые карты меняются местами, и пара подсвечивается. Перенесите картинку в памяти туда, куда уехала её карта.', en: 'From level 22, after a mistake face-down cards swap places and the pair lights up. Move the picture in your memory to where its card went.' },
  teachPicturePairsTwins: { ru: 'Похожие пары: одна картинка на обычной и на жёлтой карточке — две разные пары. Держи в памяти и картинку, и цвет карточки.', en: 'Look-alike pairs: one picture on a plain card and on a yellow card makes two different pairs. Keep both the picture and the card color in mind.' },
  teachOspanOrder: { ru: 'Пример-помеха нарочно мешает повторять буквы. Досчитайте его ДО КОНЦА и только потом верните буквы: метание между задачами стирает обе.', en: 'The equation is there to block rehearsal. Finish it COMPLETELY, then bring the letters back: darting between the two erases both.' },
  teachSchulteCenter: { ru: 'Держите взгляд в ЦЕНТРЕ таблицы и ищите периферией. Бегая глазами по клеткам, вы читаете таблицу, а тренируется при этом не охват, а скорость чтения.', en: 'Hold your gaze at the CENTRE and search with peripheral vision. Darting from cell to cell is reading the table — that trains reading speed, not span.' },
  teachTrackerGroup: { ru: 'Не перескакивайте с объекта на объект — держите их ГРУППОЙ, как вершины одной фигуры. Четыре траектории не удержать, а один меняющийся четырёхугольник — можно.', en: 'Do not jump from target to target — hold them as ONE SHAPE, the vertices of a single polygon. Four trajectories cannot be held; one changing quadrilateral can.' },
  teachCountGroups: { ru: 'До четырёх точек человек видит числом, без счёта. Разбивайте кучку на группы по три-четыре и складывайте группы — это и есть «без пересчёта».', en: 'Up to four dots are seen as a number, without counting. Split the cluster into groups of three or four and add the groups — that is what “without counting” means.' },
  teachMathRound: { ru: 'Округляйте и поправляйте: 7×48 — это 7×50 минус 7×2. В столбик считать некогда, а поправка почти всегда однозначная.', en: 'Round, then correct: 7×48 is 7×50 minus 7×2. There is no time for long multiplication, and the correction is almost always a single step.' },
  teachBondsTen: { ru: 'Держите в голове дополнения до десяти — 3+7, 4+6, 2+8. Большинство пар собирается через них, а не перебором всех чисел.', en: 'Keep the complements to ten in mind — 3+7, 4+6, 2+8. Most pairs come together through them rather than through scanning every number.' },
  teachPatternPeriod: { ru: 'Сначала проверьте ПОВТОР: не идёт ли кусок по кругу. Если нет — смотрите на РАЗНОСТИ соседних чисел, и только потом на разность разностей.', en: 'First check for REPETITION: does a block come round again? If not, look at the DIFFERENCES between neighbours, and only then at the differences of those.' },
  teachRotationAnchor: { ru: 'Не вращайте фигуру целиком — выберите ОДНУ примету (хвост, выступ, угол) и следите, куда она уходит при повороте. Сравнивать одну точку быстрее, чем весь силуэт.', en: 'Do not rotate the whole figure — pick ONE landmark (a tail, a notch, a corner) and watch where it goes. Comparing one point is faster than a whole outline.' },
  teachSliderAnchor: { ru: 'Ставьте метку не от края, а от ОПОР: середина шкалы, четверти, десятые. Прикидка «чуть правее трети» точнее, чем попытка отмерить абсолютное расстояние.', en: 'Place the mark from ANCHORS, not from the edge: the midpoint, the quarters, the tenths. “Just past a third” is more accurate than trying to measure an absolute distance.' },
  /* 🎓 РАЗБОР МАДЖОНГА: правило свободы и порядок разбора завала. */
  teachMahjongFree: { ru: 'Плитка свободна, если сверху её ничто не накрывает И свободен хотя бы один бок — левый или правый. Ни цвет, ни слой сами по себе ни при чём.', en: 'A tile is free when nothing covers it from above AND at least one side — left or right — is clear. Neither colour nor layer matters by itself.' },
  teachMahjongPair: { ru: 'Вот пара, которую можно снять сейчас. Снимайте сперва ВЕРХНИЕ плитки: каждая из них держит нижние, и, убрав её, вы открываете сразу несколько ходов.', en: 'Here is a pair you can take right now. Take the UPPER tiles first: each of them holds the ones below, and removing it opens several moves at once.' },
  teachMahjongCount: { ru: 'Когда одинаковых свободных плиток четыре, снимайте любую пару. Когда две — сперва посмотрите, не откроет ли другая пара больше: снятая не вернётся.', en: 'With four identical free tiles, take any pair. With only two, first check whether another pair opens more: what you remove does not come back.' },
  /* 🎓 РАЗБОР СОРТИРОВКИ ТОВАРОВ: три одинаковых, ёмкость ниши и порядок разбора. */
  teachGoodsTriple: { ru: 'Исчезают ТРИ одинаковых товара в одной нише — не два и не пара из разных ниш. Каждый ход — это перенос товара в нишу, где он будет третьим.', en: 'THREE identical goods in one niche disappear — not two, and not a pair from different niches. Every move brings a good to a niche where it will be the third.' },
  teachGoodsCap: { ru: 'С восемнадцатого уровня ниши разной ёмкости: есть на два и на четыре. В нишу на два третий товар не влезет, а в нише на четыре тройка собирается и остаётся место — смотрите на ёмкость, а не на вид ниши.', en: 'From level eighteen the niches differ in size: some hold two, some hold four. A third good will not fit a two-slot niche, while a four-slot one keeps a free space after a triple — read the capacity, not the look.' },
  /* ⚠️ ЗАЧЕМ ХОД, А НЕ ЧТО ЗА ХОД. Разбор товаров показывает путь решателя, и
     каждый шаг обязан называть ПРИЧИНУ: «переложи отсюда сюда» человек и сам
     видит на доске, а зачем — нет. Четыре причины покрывают все ходы решателя,
     и выбираются они замером доски до и после хода, а не по порядку в пути. */
  teachGoodsWhyTriple: { ru: 'Третий такой же — тройка исчезает, и ниша освобождается.', en: 'A third of the same kind — the triple clears and the niche frees up.' },
  teachGoodsWhyStack: { ru: 'Кладём к своему виду: товар ждёт третьего, а не занимает чужое место.', en: 'Place it with its own kind: the good waits for a third instead of taking someone else\u2019s room.' },
  teachGoodsWhyFree: { ru: 'Ниша опустела целиком — это и есть место под следующую тройку.', en: 'The niche is now completely empty — that is the room for the next triple.' },
  teachGoodsWhyRoom: { ru: 'Снимаем верхний, чтобы добраться до нужного товара под ним.', en: 'Take the top good off to reach the one you need underneath.' },
  teachGoodsNoPath: { ru: 'Здесь решение показать нечем — разберём правило.', en: 'No solution to show here — let us go through the rule instead.' },
  teachGoodsFree: { ru: 'Освобождайте нишу ЦЕЛИКОМ. Полупустые ниши забивают поле: ходов формально много, а собрать тройку негде.', en: 'Clear a niche COMPLETELY. Half-empty niches choke the board: there are moves aplenty, yet nowhere to build a triple.' },
  /*
   * 🎓 ЧЕРТА ЛИЦА ДЛЯ РАЗБОРА «ЛИЦ И ИМЁН». Черта берётся из САМОГО портрета и притом та,
   * что ОТЛИЧАЕТ его от соседних лиц раунда: сказать «у неё тёмные волосы», когда тёмные у
   * троих, — значит дать зацепку, которая на опросе не сработает.
   */
  teachFacesNoFeature: { ru: 'отличить по одной черте тут нечем — держитесь за имя и факт', en: 'no single feature sets this one apart — hold on to the name and the fact' },
  faceFeatureGlasses: { ru: 'единственный в очках', en: 'the only one wearing glasses' },
  faceFeatureNoGlasses: { ru: 'единственный без очков', en: 'the only one without glasses' },
  faceShapeRound: { ru: 'круглое лицо', en: 'a round face' },
  faceShapeOval: { ru: 'овальное лицо', en: 'an oval face' },
  faceShapeLong: { ru: 'вытянутое лицо', en: 'a long face' },
  faceShapeAngular: { ru: 'угловатое лицо', en: 'an angular face' },
  faceHairCrop: { ru: 'короткая стрижка', en: 'a short crop' },
  faceHairParted: { ru: 'волосы на пробор', en: 'hair with a parting' },
  faceHairWave: { ru: 'волнистые волосы', en: 'wavy hair' },
  faceHairCurve: { ru: 'волосы с изгибом набок', en: 'hair swept to one side' },
  teachRow: { ru: 'Строка {n}', en: 'Row {n}' },
  teachCol: { ru: 'Столбец {n}', en: 'Column {n}' },
  /*
   * 🎓 РАЗБОР «ДВОРЦА ПАМЯТИ». Объясняется не интерфейс, а ПРИЁМ: связка «место → образ» и
   * проход по маршруту. Тексты идут на настоящем материале уровня — названия мест и
   * предметов подставляет экран из словаря самой игры.
   */
  /*
   * 🎓 РАЗБОР «ПАР СЛОВ». Приём: одна картинка, где ОБА слова действуют вместе, и проверка
   * задом наперёд. Слова подставляет экран из самой партии.
   */
  /*
   * 🎓 РАЗБОР «ЛИЦ И ИМЁН». Приём: цеплять имя за ОДНУ черту лица, факт держать вторым
   * крючком. Черту подставляет экран из настоящего портрета, факт — из словаря игры.
   */
  /*
   * 🎓 РАЗБОР «МНЕМОНИКИ». Два приёма на два режима: цепочка сцен для слов и
   * буквенно-цифровой код для чисел. Слова опор подставляет экран из словаря 00–99.
   */
  teachMnemoIntroWords: { ru: 'Ряд из {n} слов держится не счётом «первое, второе», а ЦЕПОЧКОЙ сцен: каждое следующее слово что-то делает с предыдущим.', en: 'A row of {n} words holds together not by counting “first, second” but by a CHAIN of scenes: each next word does something to the previous one.' },
  teachMnemoIntroNumbers: { ru: 'Цифры голой памятью не держатся. Приём: число превращается в СЛОВО по согласным, а слова уже связываются в цепочку. Разберём первые {n} — остальные тем же приёмом.', en: 'Bare digits do not stick. The technique: turn each number into a WORD by its consonants, then chain the words. Let us work through the first {n}; the rest go the same way.' },
  teachMnemoIntroNumbersNoPegs: { ru: 'Цифры голой памятью не держатся: связывайте их в сцены по две-три, а не повторяйте подряд. Таблицы опор для этого языка пока нет.', en: 'Bare digits do not stick: bind them into scenes two or three at a time instead of repeating the row. There is no peg table for this language yet.' },
  teachMnemoPegFirst: { ru: '{n} — это «{word}» ({why}). Согласные и дают слово: гласные свободны, поэтому подставляются любые.', en: '{n} is “{word}” ({why}). The consonants make the word: vowels are free, so any of them fit.' },
  teachMnemoPeg: { ru: '{n} — «{word}» ({why}).', en: '{n} — “{word}” ({why}).' },
  teachMnemoChain: { ru: 'Свяжите «{a}» и «{b}» в одну сцену: пусть первое действует со вторым. Так порядок держится сам.', en: 'Bind “{a}” and “{b}” into one scene: let the first act on the second. The order then holds by itself.' },
  teachMnemoWordFirst: { ru: 'Первое слово — «{b}». Представьте его как предмет в конкретном месте, а не как надпись.', en: 'The first word is “{b}”. Picture it as an object in a concrete place, not as text.' },
  teachMnemoChainWords: { ru: '«{a}» → «{b}»: одна сцена, где первое делает что-то со вторым. Чем нелепее, тем крепче.', en: '“{a}” → “{b}”: one scene where the first does something to the second. The more absurd, the stronger.' },
  teachMnemoOrder: { ru: 'Отвечать надо ПО ПОРЯДКУ, поэтому цепочка и нужна: вспоминаете первую сцену, она тянет вторую. Всего в ряду {n}.', en: 'You answer IN ORDER, which is why the chain matters: recall the first scene and it pulls the second. The row has {n}.' },
  teachMnemoDone: { ru: 'Так и играйте: превратили в образы, связали в цепочку, прошли её по порядку.', en: 'Play it the same way: turn them into images, chain them, then walk the chain in order.' },
  teachFacesIntro: { ru: 'Лицо запоминается не целиком, а одной ЧЕРТОЙ, которая отличает его от соседних. Сейчас разберём несколько из этих {n}.', en: 'A face is remembered by one distinctive FEATURE, not as a whole. Let us work through a few of these {n}.' },
  teachFacesFeatureFirst: { ru: '{name}. Черта: {feature}. Свяжите имя именно с ней, а не с «лицом вообще»: на опросе вы будете искать эту черту. Факт — второй крючок: {fact}.', en: '{name}. The feature: {feature}. Tie the name to it, not to “the face” in general: at the test you will look for this feature. The fact is a second hook: {fact}.' },
  teachFacesFeature: { ru: '{name}. Черта: {feature}. Снова одна зацепка и имя на ней. Факт вторым крючком: {fact}.', en: '{name}. The feature: {feature}. One hook again, with the name on it. The fact as a second hook: {fact}.' },
  teachFacesInterference: { ru: 'Между показом и вопросами будет счёт — {n} примера. Это не лишняя арифметика: счёт мешает повторять имена про себя, и поэтому меряется память, а не проговаривание.', en: 'Between the showing and the questions there is arithmetic — {n} sums. It is not filler: counting blocks silent rehearsal, so what is measured is memory, not repetition.' },
  teachFacesRecognition: { ru: 'Сначала спросят лицо среди похожих. Ищите свою черту — «{feature}» — а не «то самое лицо»: похожие сделаны нарочно.', en: 'First you pick the face among look-alikes. Look for your feature — “{feature}” — not for “that face”: the look-alikes are deliberate.' },
  teachFacesName: { ru: 'Потом имя. Если имя лежало на черте, оно придёт вместе с ней: {name}.', en: 'Then the name. If the name sat on the feature, it comes with it: {name}.' },
  teachFacesNameAndFact: { ru: 'Потом имя, а на высоких уровнях и факт. Если оба лежали на черте, придут оба: {name} — {fact}.', en: 'Then the name, and at higher levels the fact too. If both sat on the feature, both come back: {name} — {fact}.' },
  teachFacesDone: { ru: 'Так и играйте: одна черта на лицо, имя и факт — на ней.', en: 'Play it the same way: one feature per face, with the name and the fact resting on it.' },
  teachPairsIntro: { ru: 'Пара слов держится не повторением, а ОДНОЙ картинкой, где оба слова действуют вместе. Сейчас разберём несколько пар из этих {n}.', en: 'A word pair sticks through ONE picture where both words act together, not through repetition. Let us work through a few of these {n} pairs.' },
  teachPairsLinkFirst: { ru: '{a} и {b}. Представьте их в одной сцене: не рядом, а во взаимодействии — так, чтобы одно делало что-то со вторым.', en: '{a} and {b}. Put them in one scene: not side by side but interacting — one doing something to the other.' },
  teachPairsLink: { ru: '{a} и {b}. Снова одна сцена, и пусть она будет нелепой: нелепое держится, обычное стирается.', en: '{a} and {b}. One scene again, and let it be absurd: the absurd sticks, the ordinary fades.' },
  teachPairsCheck: { ru: 'Проверка задом наперёд: видите «{b}» — всплывает ли «{a}»? Если нет, картинка была вялой: сделайте её ярче, а не повторяйте слова.', en: 'Check it backwards: seeing “{b}”, does “{a}” come up? If not, the picture was weak — make it brighter instead of repeating the words.' },
  teachPairsMatch: { ru: 'Потом слова перемешаются, и надо будет соединить пары. Соединяйте не по памяти на список, а по картинке: она вернёт второе слово.', en: 'Then the words are shuffled and you match the pairs. Match by the picture, not by the list: the picture brings the second word back.' },
  teachPairsDone: { ru: 'Так и играйте: на каждую пару — одна яркая сцена, и проверка задом наперёд.', en: 'Play it the same way: one vivid scene per pair, then check it backwards.' },
  teachPalaceIntro: { ru: 'Приём «дворец памяти»: {n} мест знакомого маршрута, и на каждое кладётся один предмет. Вспоминать потом будете не список, а дорогу.', en: 'The memory palace: {n} places along a familiar route, one object on each. Later you recall the walk, not the list.' },
  teachPalaceLinkFirst: { ru: 'Место 1 — {place}. Кладём сюда: {item}. Свяжите их ОДНОЙ картинкой и сделайте её странной: обычное забывается, нелепое держится.', en: 'Place 1 — {place}. Put {item} here. Tie them with ONE picture and make it odd: the ordinary fades, the absurd sticks.' },
  teachPalaceLink: { ru: 'Место {n} — {place}. Сюда: {item}. Снова одна картинка, и предмет прямо НА этом месте, а не рядом с ним.', en: 'Place {n} — {place}. Here: {item}. Again one picture, with the object right ON the place, not beside it.' },
  teachPalaceWalk: { ru: 'Теперь пройдём маршрут. Порядок мест и есть порядок предметов — идите по дороге, а не по списку.', en: 'Now walk the route. The order of places is the order of objects — follow the road, not a list.' },
  teachPalaceRecall: { ru: '{place} — что здесь? {item}. Если картинка была яркой, ответ приходит сам.', en: '{place} — what is here? {item}. If the picture was vivid, the answer comes on its own.' },
  teachPalaceBack: { ru: 'Обратный ход — та же дорога с конца: {place} — {item}. Приём работает в обе стороны, поэтому игра и спрашивает так.', en: 'Backwards is the same road from the end: {place} — {item}. The technique works both ways, which is why the game asks for it.' },
  teachPalaceDone: { ru: 'Так и играйте: разложите предметы по местам, потом пройдите маршрут вперёд и назад.', en: 'Play it the same way: place the objects, then walk the route forward and back.' },
  teachUnrulyPair: { ru: '{line}: две одинаковые клетки стоят рядом. Трёх одинаковых подряд не бывает, поэтому клетки по краям — другого цвета.', en: '{line}: two matching cells sit side by side. Three in a row is not allowed, so the cells at both ends take the other colour.' },
  teachAnagramLook: { ru: 'Сначала осмотри буквы. Самая редкая здесь — «{piece}»: в банке этой длины она есть у {n} слов из {total}. С неё и начинай искать: редкая буква сужает перебор сильнее любой другой.', en: 'Look at the letters first. The rarest one here is “{piece}”: only {n} of the {total} words this length contain it. Start from it — a rare letter narrows the search more than any other.' },
  teachAnagramStart: { ru: 'Ставим начало — «{piece}». Так начинаются {n} слов из {total} этой длины: знакомое начало узнаётся быстрее, чем слово целиком.', en: 'Place the beginning — “{piece}”. {n} of the {total} words this length start like that: a familiar opening is recognised faster than a whole word.' },
  teachAnagramMiddle: { ru: 'Середину добавляем парами — «{piece}». Две буквы разом держать в уме легче, чем перебирать по одной.', en: 'Add the middle two letters at a time — “{piece}”. Holding a pair in mind is easier than trying letters one by one.' },
  teachAnagramEnd: { ru: 'Остаётся окончание — «{piece}». Им кончаются {n} слов из {total}: у окончаний вариантов мало, и потому они проверяются последними — но подтверждают слово надёжнее всего.', en: 'The ending is left — “{piece}”. {n} of the {total} words end like that: endings come in few varieties, so you check them last — and they confirm the word best.' },
  teachAllWordsLook: { ru: 'Слов на колесе — {total}. У {n} из них начало общее с другим словом: такие ищутся семьями. Самая большая семья начинается на «{piece}».', en: 'There are {total} words on the wheel. {n} of them share their start with another word: find those as families. The biggest family starts with “{piece}”.' },
  teachAllWordsFamily: { ru: 'Семья «{piece}»: начало оставляем, меняем хвост — «{word}». Слов в этой семье: {n}.', en: 'The “{piece}” family: keep the start, change the ending — “{word}”. Words in this family: {n}.' },
  teachAllWordsSingle: { ru: 'У «{word}» родни по началу нет — такое слово ищем отдельно, по его буквам.', en: '“{word}” has no relatives by its start — look for it on its own, letter by letter.' },
  teachAllWordsLookEnd: { ru: 'Слов на колесе — {total}. Общих начал у них нет, зато у {n} окончание общее с другим словом: такие ищутся семьями с конца. Самая большая семья кончается на «…{piece}».', en: 'There are {total} words on the wheel. None share a start, but {n} share an ending with another word: look for them in families from the end. The biggest family ends in “…{piece}”.' },
  teachAllWordsFamilyEnd: { ru: 'Семья «…{piece}»: конец оставляем, меняем начало — «{word}». Слов в этой семье: {n}.', en: 'The “…{piece}” family: keep the ending, change the start — “{word}”. Words in this family: {n}.' },
  teachAllWordsSingleEnd: { ru: 'У «{word}» родни нет ни по началу, ни по концу — такое слово ищем отдельно, по его буквам.', en: '“{word}” has no relatives by its start or its ending — look for it on its own, letter by letter.' },
  teachRingLook: { ru: 'Из банка складывается {total} пятибуквенных слов, а сторон всего четыре. Каждый угол — общая буква двух слов: найдёшь одно слово — оно подскажет соседей.', en: 'The bank makes {total} five-letter words, but there are only four sides. Each corner is a letter shared by two words: find one word and it hints at its neighbours.' },
  teachRingFirst: { ru: 'Начни с редкой первой буквы: на «{piece}» из этих слов начинается всего {n}. Это «{word}».', en: 'Start with a rare first letter: only {n} of these words begin with “{piece}”. It is “{word}”.' },
  teachRingCorner: { ru: 'Углы уже стоят: {piece}. Под этот шаблон подходит {n} слов из банка — «{word}».', en: 'The corners are already set: {piece}. {n} bank words fit this pattern — “{word}”.' },
  teachCrossLook: { ru: 'В сетке {total} слов, и они пересекаются: каждое найденное слово открывает буквы соседей. Поэтому порядок важнее скорости.', en: 'The grid holds {total} words, and they cross: every word you find opens letters in its neighbours. So the order matters more than speed.' },
  teachCrossFirst: { ru: 'Начни со слова, которое пересекает больше всех, — «{word}»: у него {n} пересечений, и оно откроет по букве в {n} словах.', en: 'Start with the word that crosses the most — “{word}”: it has {n} crossings and opens a letter in {n} words.' },
  teachCrossNext: { ru: 'Здесь уже открыто {n} из {total} букв: {piece}. Чем больше открыто, тем меньше вариантов — «{word}».', en: '{n} of {total} letters are already open here: {piece}. The more is open, the fewer options — “{word}”.' },
  teachUnrulyGap: { ru: '{line}: между двумя одинаковыми клетками одна пустая. Того же цвета она быть не может — вышло бы три подряд. Значит, она другого цвета.', en: '{line}: one empty cell sits between two matching cells. It cannot match them — that would make three in a row — so it takes the other colour.' },
  teachUnrulyCount: { ru: '{line}: клетки одного цвета уже заняли половину линии. Больше таких быть не может, поэтому остальные — другого цвета.', en: '{line}: one colour already fills half of the line. There can be no more of it, so the remaining cells take the other colour.' },
  teachUnrulyLineOne: { ru: '{line}: переберём, как дописать линию по правилам — поровну цветов и без трёх подряд. Способ всего один.', en: '{line}: let us try every way to finish the line by the rules — equal colours and no three in a row. There is only one way.' },
  teachUnrulyLineMany: { ru: '{line}: переберём, как дописать линию по правилам — поровну цветов и без трёх подряд. Способов {k}, и во всех выделенные клетки получают один и тот же цвет.', en: '{line}: let us try every way to finish the line by the rules — equal colours and no three in a row. There are {k} ways, and in every one the highlighted cells get the same colour.' },
  teachSlantFull: { ru: 'Узел «{n}» уже набрал своё число диагоналей. Остальные клетки вокруг него получают диагональ мимо этого узла.', en: 'The “{n}” corner already has its number of diagonals. Every other cell around it gets a diagonal that misses this corner.' },
  teachSlantNeed: { ru: 'Узлу «{n}» нужно ещё {k}, и пустых клеток вокруг него тоже {k}. Значит, во всех них диагональ идёт в этот узел.', en: 'The “{n}” corner still needs {k}, and exactly {k} empty cells surround it. So each of them gets a diagonal into this corner.' },
  teachSlantLoop: { ru: 'Диагональ «{a}» в этой клетке замкнула бы выделенную цепочку в петлю, а петель не бывает. Значит, здесь «{b}».', en: 'A “{a}” diagonal in this cell would close the highlighted chain into a loop, and loops are not allowed. So this cell is “{b}”.' },
  teachSlantTryClue: { ru: 'Проверка: если поставить здесь «{a}», дальше по правилам узел «{n}» не сможет набрать своё число. Значит, здесь «{b}».', en: 'Check: put “{a}” here and, following the rules, the “{n}” corner can no longer reach its number. So this cell is “{b}”.' },
  teachSlantTryLoop: { ru: 'Проверка: если поставить здесь «{a}», дальше по правилам диагонали замкнутся в петлю. Значит, здесь «{b}».', en: 'Check: put “{a}” here and, following the rules, the diagonals close into a loop. So this cell is “{b}”.' },
  teachGuessFirst: { ru: 'Первая попытка — {code}: цвета парами (номера — как в палитре сверху вниз). Ответ сразу скажет, сколько из этих цветов есть в коде и стоят ли они на своих местах.', en: 'First guess — {code}: colours in pairs (numbers follow the palette from top to bottom). The answer at once tells how many of these colours are in the code and whether they sit in the right places.' },
  teachGuessNext: { ru: 'Ответ на попытку {n}: ● {b} — цвет на своём месте, ○ {w} — цвет есть, но в другом месте. Кодов, согласных со всеми ответами: {k}. Ставим {code}: после любого ответа их останется не больше {m}.', en: 'Answer to guess {n}: ● {b} — a colour in its right place, ○ {w} — a colour that is in the code but elsewhere. Codes that fit every answer: {k}. We play {code}: whatever the answer, at most {m} will remain.' },
  teachGuessOnly: { ru: 'Ответ на попытку {n}: ● {b}, ○ {w}. Со всеми ответами согласен только один код — {code}. Ставим его.', en: 'Answer to guess {n}: ● {b}, ○ {w}. Only one code fits every answer — {code}. We play it.' },
  teachBoxFirst: { ru: 'Шары спрятаны — узнать о них можно только лучом. Стреляем отсюда: на этом входе возможные раскладки отвечают по-разному, значит выстрел скажет больше всего.', en: 'The balls are hidden — only a ray can tell you about them. We fire from here: the possible layouts answer differently at this entry, so this shot tells the most.' },
  teachBoxNext: { ru: 'Прошлый луч {answer}. Раскладок, согласных со всеми выстрелами: {k}. Стреляем отсюда: здесь они дают {r} разных ответов — выстрел их разделит.', en: 'The last ray {answer}. Layouts that fit every shot: {k}. We fire from here: they give {r} different answers at this entry — the shot will split them.' },
  teachBoxNextMany: { ru: 'Прошлый луч {answer}. Согласных раскладок пока не меньше {k}. Стреляем отсюда: здесь они расходятся сильнее всего — {r} разных ответов.', en: 'The last ray {answer}. At least {k} layouts still fit. We fire from here: they disagree most at this entry — {r} different answers.' },
  teachBoxPlace: { ru: 'Прошлый луч {answer}. Теперь все раскладки, согласные с выстрелами, отвечают одинаково на любой луч — отмечаем шары ({b}) и проверяем.', en: 'The last ray {answer}. Now every layout that fits the shots answers the same for any ray — we mark the balls ({b}) and check.' },
  teachBoxHit: { ru: 'поглощён — шар стоит прямо на его пути', en: 'was absorbed — a ball sits right in its path' },
  teachBoxReflect: { ru: 'вернулся к входу — шар по диагонали у самого входа, шары с обеих сторон пути или повороты привели луч обратно', en: 'came back to its entry — a ball sits diagonally next to the entry, balls sit on both sides of the path, or its turns led it back' },
  teachBoxThrough: { ru: 'прошёл насквозь, не повернув, — на его прямой и по бокам шаров нет', en: 'went straight through without turning — no balls on its line or beside it' },
  teachBoxTurn: { ru: 'вышел в другом месте — каждый поворот значит шар по диагонали впереди', en: 'came out somewhere else — every turn means a ball diagonally ahead' },
  teachErrors: { ru: 'Сначала уберём ошибки: выделенные клетки не сходятся с решением.', en: 'First, let us clear the mistakes: the highlighted cells do not match the solution.' },
  teachDone: { ru: 'Доска решена. Следующую попробуйте сами — теми же приёмами.', en: 'Solved. Try the next board on your own with the same tricks.' },
  teachNotCounted: { ru: 'Партия с разбором не засчитывается в уровень.', en: 'A round with a walkthrough does not count toward your level.' },
  teachNewBoard: { ru: 'Новая доска', en: 'New board' },
  sudokuPracticeBadge: { ru: 'Учебная', en: 'Practice', de: 'Übung', es: 'Práctica', fr: 'Entraînement', it: 'Pratica', pt: 'Prática', ar: 'تدريب', hi: 'अभ्यास', ja: '練習', zh: '练习', ko: '연습' },
  sudokuTryIndependently: { ru: "Попробовать самостоятельно", en: "Try independently", de: "Selbst versuchen", es: "Intentar sin ayuda", fr: "Essayer sans aide", it: "Prova senza aiuto", pt: "Tentar sem ajuda", ar: "جرّب دون مساعدة", hi: "स्वयं प्रयास करें", ja: "自力で挑戦", zh: "独立尝试", ko: "혼자 도전" },
  sudokuPracticeOnly: { ru: "Учебная попытка — уровень и рейтинг не повышаются.", en: "Practice attempt — no level or rating increase.", de: "Übungsversuch — keine Erhöhung von Level oder Wertung.", es: "Intento de práctica — no sube el nivel ni la puntuación.", fr: "Essai d’entraînement — le niveau et le classement ne montent pas.", it: "Tentativo di pratica — nessun aumento di livello o valutazione.", pt: "Tentativa de prática — sem aumento de nível ou classificação.", ar: "محاولة تدريب — لا يرتفع المستوى أو التقييم.", hi: "अभ्यास प्रयास — स्तर या रेटिंग नहीं बढ़ती।", ja: "練習の試行 — レベルと評価は上がりません。", zh: "练习尝试 — 不提升等级或评分。", ko: "연습 시도 — 레벨과 평점은 올라가지 않습니다." },
  sudokuLessonUnavailable: { ru: "Для отдельного разбора сейчас нет другой доски этой сложности.", en: "No other board at this difficulty is available for a separate lesson.", de: "Für eine eigene Lektion ist kein anderes Brett dieser Schwierigkeit verfügbar.", es: "No hay otro tablero de esta dificultad para una lección separada.", fr: "Aucune autre grille de cette difficulté n’est disponible pour une leçon séparée.", it: "Non è disponibile un’altra griglia di questa difficoltà per una lezione separata.", pt: "Não há outro tabuleiro desta dificuldade para uma lição separada.", ar: "لا توجد لوحة أخرى بهذه الصعوبة لدرس منفصل.", hi: "अलग पाठ के लिए इस कठिनाई का कोई दूसरा बोर्ड उपलब्ध नहीं है।", ja: "別のレッスン用に同じ難易度の別の盤面がありません。", zh: "目前没有同等难度的其他棋盘用于单独教学。", ko: "별도 수업에 사용할 같은 난이도의 다른 판이 없습니다." },
  sudokuPracticeExample: { ru: "Отдельный учебный пример", en: "Separate practice example", de: "Separates Übungsbeispiel", es: "Ejemplo de práctica separado", fr: "Exemple d’entraînement séparé", it: "Esempio di pratica separato", pt: "Exemplo de prática separado", ar: "مثال تدريبي منفصل", hi: "अलग अभ्यास उदाहरण", ja: "別の練習例", zh: "独立练习示例", ko: "별도의 연습 예제" },
  teachPlay: { ru: 'Смотреть', en: 'Play' },
  teachPause: { ru: 'Пауза', en: 'Pause' },
  puzzleErrorShown: { ru: 'Красным отмечено, где нарушено правило', en: 'Red marks where a rule is broken' },
  puzzleWhereError: { ru: 'Где ошибка?', en: 'Where\'s the mistake?' },
  puzzleWrongLines: { ru: 'Лишние линии обведены красным: {n}', en: 'Extra lines circled in red: {n}' },
  puzzleNoWrongLines: { ru: 'Лишних нет — дорисуйте, где нет заливки', en: 'No extra lines — add them where there\'s no fill' },
  puzzleHudMarked: { ru: 'Отмечено', en: 'Marked' },
  puzzleHudActive: { ru: 'Соединено', en: 'Connected' },
  /**
   * ⚠️ НЕ «Лимит ходов»: этой парой уже зовётся счётчик «Сортировки товаров»
   * (`lr_goods_sort_movelimit_title`), и гейт дублей словаря прав — одинаковый текст
   * под двумя ключами расходится при первой же правке. У «Заливки» величина другая
   * по смыслу: сколько ходов ПОТРАЧЕНО из отпущенных.
   */
  puzzleHudMovesUsed: { ru: 'Потрачено', en: 'Used' },
  puzzleHudCluesLeft: { ru: 'Подсказки', en: 'Clues' },
  puzzleHudGems: { ru: 'Кристаллы', en: 'Gems' },
  // «Счёт» в словаре уже есть ключом `score` — разбор берёт его, своего не заводим.
  puzzleHudRegion: { ru: 'Область', en: 'Region' },
  puzzlesMines: { ru: 'Сапёр', en: 'Minesweeper' },
  puzzlesMinesDesc: { ru: 'Числа говорят, сколько мин рядом; доска решается без угадывания. Тап — открыть клетку, второе действие — флажок на мине', en: 'The numbers say how many mines are adjacent; the board is solvable without guessing. Tap to open a cell; the second action flags a mine' },
  puzzlesMinesIntroDesc: { ru: 'Под закрытыми клетками спрятаны мины — открой все клетки без мин. Число в открытой клетке — сколько мин в восьми соседних клетках, включая угловые. Пустая открытая клетка значит «рядом мин нет»: её соседи откроются сами. Пример: у открытой 1 осталась закрытой только одна соседняя клетка — мина в ней. Нажатие открывает клетку. Кнопка «Флажок» ставит флажок «здесь мина» — такую клетку случайно не откроешь. Нажатие по числу, вокруг которого флажков уже столько же, открывает остальных соседей. Доска решается без угадывания; флажки для победы не обязательны.', en: 'Mines hide under the closed cells — open every cell that has no mine. A number in an open cell says how many mines are among its eight neighbours, corners included. An open cell with no number means “no mines around”, and its neighbours open by themselves. Example: an open 1 with only one closed neighbour left — the mine is there. Tap to open a cell. The “Flag” button puts a flag for “mine here”, and a flagged cell can\'t be opened by accident. Tapping a number that already has that many flags around it opens the rest of its neighbours. The board is always solvable without guessing; flags are not required to win.' },
  puzzlesMosaic: { ru: 'Мозаика', en: 'Mosaic' },
  puzzlesMosaicDesc: { ru: 'Число — сколько чёрных в квадрате 3×3 вокруг клетки, считая её. Тап — чёрная, «Пусто» — белая; засчитается, когда решены все', en: 'A number counts the black cells in the 3×3 square around it, itself included. Tap for black, “Empty” for white; it counts once all are decided' },
  puzzlesMosaicIntroDesc: { ru: 'Каждую клетку надо сделать чёрной или белой. Число — сколько чёрных клеток в квадрате 3×3 с центром в этой клетке, считая её саму. У края квадрат меньше: в углу это 4 клетки, у стороны — 6. Пример: 9 — все девять чёрные, 0 — все белые, 4 в углу — все четыре чёрные. Нажатие по клетке красит её в чёрный, следующие нажатия — в белый и обратно в пусто. Кнопка «Пусто» начинает с белого. Решено, только когда вокруг каждого числа решены все клетки: белые тоже надо отметить.', en: 'Every cell must end up black or white. A number says how many black cells are in the 3×3 square centred on that cell, the cell itself included. At the edge the square is smaller: 4 cells in a corner, 6 along a side. Example: 9 means all nine are black, 0 means all white, a 4 in a corner means all four are black. Tap a cell to make it black; further taps make it white and then empty again. The “Empty” button starts with white. It is solved only when every cell around every number is decided — whites must be marked too.' },
  puzzlesRange: { ru: 'Обзор', en: 'Line of Sight' },
  puzzlesRangeDesc: { ru: 'Число — сколько клеток видно из неё по строке и столбцу. Тап — закрасить клетку чёрным, второе действие — точка «здесь пусто»', en: 'A number says how many cells are visible from it along its row and column. Tap to black out a cell; the second action puts a dot for “empty”' },
  puzzlesRangeIntroDesc: { ru: 'Некоторые клетки надо закрасить чёрным. Число — сколько белых клеток видно из этой клетки по прямой вверх, вниз, влево и вправо до чёрной клетки или края поля, считая её саму. Клетка с числом всегда белая. Чёрные клетки не касаются друг друга стороной, а все белые клетки связаны в одну область. Пример: 2 в углу — кроме себя видна ровно одна клетка, значит, с одной стороны сразу чёрная, а с другой — одна белая и за ней чёрная. Нажатие красит клетку в чёрный; кнопка «Точка» ставит точку «точно белая». Точки для решения не обязательны.', en: 'Paint some cells black. A number says how many white cells can be seen from that cell in straight lines up, down, left and right until a black cell or the board edge, the cell itself included. A numbered cell is always white. Black cells never touch side by side, and all white cells join up into one area. Example: a 2 in a corner sees itself and exactly one more cell — so on one side the next cell is black, and on the other side there is one white and then a black. Tap to paint a cell black; the “Dot” button puts a dot for “surely white”. Dots are not required to solve.' },
  puzzlesUndead: { ru: 'Нежить', en: 'Undead' },
  puzzlesUndeadDesc: { ru: 'Призраки, вампиры и зомби — по счёту в отражениях. Нажми клетку, потом чудовище снизу; второе действие ставит пометку', en: 'Ghosts, vampires and zombies to match the counts in the mirrors. Tap a cell, then a monster below; the second action leaves a pencil mark' },
  puzzlesSolo: { ru: 'Судоку Тэтхэма', en: 'Tatham’s Sudoku' },
  // Имя второго действия — порежимно, таблица ИМЯ_ВТОРОГО в tatham-bridge/names.ts.
  puzzleSecondKeep: { ru: 'Оставить', en: 'Keep' },
  puzzlesSoloDesc: { ru: 'Цифры 1–9 по разу в строке, столбце и блоке. Нажми клетку, потом цифру снизу; второе действие ставит пометку', en: 'Digits 1–9 once per row, column and block. Tap a cell, then a digit below; the second action leaves a pencil mark' },
  puzzlesTowers: { ru: 'Небоскрёбы Тэтхэма', en: 'Tatham’s Towers' },
  puzzlesTowersDesc: { ru: 'Число снаружи — сколько башен видно с этой стороны. Нажми клетку, потом цифру снизу; второе действие ставит пометку', en: 'A number outside says how many towers are visible from there. Tap a cell, then a digit below; the second action leaves a pencil mark' },
  puzzlesUnequal: { ru: 'Неравенства Тэтхэма', en: 'Tatham’s Unequal' },
  puzzlesUnequalDesc: { ru: 'Знаки «больше» и «меньше» между клетками задают порядок. Нажми клетку, потом цифру снизу; второе действие ставит пометку', en: 'Greater-than signs between cells fix the order. Tap a cell, then a digit below; the second action leaves a pencil mark' },
  puzzlesRectangles: { ru: 'Прямоугольники', en: 'Rectangles' },
  puzzlesRectanglesDesc: { ru: 'Разрезать поле на прямоугольники: число внутри — его площадь. Рамку тянут пальцем от угла к углу; одиночный тап берёт одну клетку', en: 'Cut the grid into rectangles; the number inside is its area. Drag from corner to corner to draw a rectangle — a single tap takes one cell' },
  puzzlesRectanglesIntroDesc: { ru: 'Поле надо разрезать на прямоугольники. В каждом прямоугольнике ровно одно число, и оно равно его площади — числу клеток; квадрат тоже прямоугольник. Пример: 6 может быть полоской 1×6 или прямоугольником 2×3, стоя или лёжа, — выбирай тот, что не заденет другие числа. Проведи пальцем от угла до угла — появится рамка; одиночное нажатие берёт одну клетку. С кнопкой «Стереть» протяжка стирает линии внутри, не трогая рамку. Верный прямоугольник закрашивается; решено, когда закрашено всё поле.', en: 'Cut the board into rectangles. Each rectangle contains exactly one number, and that number is its area — how many cells it covers; a square counts as a rectangle. Example: a 6 can be a 1×6 strip or a 2×3 block, standing or lying — pick the one that doesn\'t cover another number. Drag from corner to corner to draw a frame; a single tap takes one cell. With the “Erase” button, a drag wipes the lines inside without touching the frame. A correct rectangle gets shaded; the puzzle is solved when the whole board is shaded.' },
  puzzlesPalisade: { ru: 'Частокол', en: 'Palisade' },
  puzzlesPalisadeDesc: { ru: 'Разрезать поле на области одного размера; число — сколько сторон клетки стали границей, край поля тоже. Тап по линии — граница', en: 'Cut the grid into regions of one size; a number says how many of the cell\'s sides are borders, the board edge included. Tap a line for a border' },
  puzzlesPalisadeIntroDesc: { ru: 'Поле надо разрезать границами на области одного размера. Размер зависит от поля: на 5×5 — по 5 клеток, на 8×6 — по 6, на 10×8 — по 8, на 15×12 — по 10. Число в клетке — сколько из четырёх её сторон стали границей; край поля тоже считается границей. Пример: в угловой клетке 2 — две её стороны уже край поля, значит, к соседям границ нет и оба соседа в её области. 0 — клетка со всех сторон внутри своей области. Нажатие по линии между клетками ставит границу, повторное убирает; кнопка «Пометка» ставит метку «границы нет». Решено, когда все области нужного размера, числа сходятся и лишних границ внутри областей нет.', en: 'Cut the board with borders into regions that all have the same size. The size depends on the board: on 5×5 each region has 5 cells, on 8×6 — 6, on 10×8 — 8, on 15×12 — 10. A number in a cell says how many of its four sides are borders; the edge of the board counts as a border too. Example: a corner cell with 2 — two of its sides are already the board edge, so it has no borders towards its neighbours and both belong to its region. A 0 means the cell sits inside its region on all four sides. Tap the line between two cells to place a border, tap again to remove it; the “Mark” button marks “no border here”. Solved when every region has the right size, every number fits, and there are no extra borders inside regions.' },
  puzzlesBridges: { ru: 'Мосты', en: 'Bridges' },
  puzzlesBridgesDesc: { ru: 'Соединить острова: число — сколько мостов сходится, двойной за два. Тяни от острова к острову. Не пересекаются, связаны все.', en: 'Join the islands: the number counts bridges, a double counts two. Drag island to island. Bridges never cross; all must connect.' },
  puzzlesUntangle: { ru: 'Распутать', en: 'Untangle' },
  puzzlesUntangleDesc: { ru: 'Тяни узел пальцем и растаскивай их, пока ни одна линия не пересечёт другую', en: 'Drag a node with your finger and pull them apart until no two lines cross' },
  puzzlesNet: { ru: 'Трубы', en: 'Pipes' },
  puzzlesNetDesc: { ru: 'Нажимай кусок — он поворачивается. Включи «Повернуть обратно» — повернётся в другую сторону. Собери всю сеть', en: 'Tap a piece to turn it. Switch on “Turn back” to turn it the other way. Join the whole network' },
  puzzlesNetslide: { ru: 'Трубы со сдвигом', en: 'Sliding Pipes' },
  puzzlesNetslideDesc: { ru: 'Нажимай стрелку с краю — весь ряд едет по кругу. Куски не поворачиваются, только ездят', en: 'Tap an arrow at the edge and the whole row slides around. Pieces never turn, they only travel' },
  puzzlesTwiddle: { ru: 'Поворот квадрата', en: 'Twiddle' },
  puzzlesTwiddleDesc: { ru: 'Нажимай внутри квадрата из клеток — он повернётся целиком. Расставь числа по порядку', en: 'Tap inside a square of cells and it turns as one block. Put the numbers back in order' },
  puzzlesSixteen: { ru: 'Шестнадцать', en: 'Sixteen' },
  puzzlesSlide: { ru: 'Клоцки', en: 'Klotski' },
  puzzlesSlideDesc: { ru: 'Тяни блок пальцем в свободное место — выведи главный блок наружу', en: 'Drag a block into the free space — get the main block out' },
  puzzlesSokoban: { ru: 'Сокобан', en: 'Sokoban' },
  puzzlesSokobanDesc: { ru: 'Ходи стрелками и толкай бочки на метки. Загонишь бочку в угол — не вытащишь', en: 'Walk with the arrows and push barrels onto the marks. A cornered barrel is stuck for good' },
  puzzlesSixteenDesc: { ru: 'Нажимай стрелку с краю — строка или столбец уезжает по кругу. Расставь числа по порядку', en: 'Tap an arrow at the edge: that row or column wraps around. Put the numbers in order' },
  puzzlesFlip: { ru: 'Переворот', en: 'Flip' },
  puzzlesFlipDesc: { ru: 'Нажимай клетки: каждое нажатие переворачивает её и соседей. Погаси всё поле', en: 'Tap cells: each tap flips it and its neighbours. Turn the whole board off' },
  puzzlesCube: { ru: 'Куб по полю', en: 'Rolling Cube' },
  /**
   * ⚠️ «Куб» — не всегда куб: лестница этой игры это ЧЕТЫРЕ РАЗНЫХ ТЕЛА
   * (`c4x4` куб, `t1x2` тетраэдр, `o2x2` октаэдр, `i3x3` икосаэдр), а не рост
   * сложности одного. Прежний текст был верен для одной ступени из четырёх.
   */
  puzzlesCubeDesc: { ru: 'Води стрелками — многогранник перекатывается через ребро и подбирает метки гранями', en: 'Steer with the arrows: the solid rolls over an edge and picks up markers with its faces' },
  puzzlesBlackBox: { ru: 'Чёрный ящик', en: 'Black Box' },
  puzzlesBlackBoxDesc: { ru: 'Найти спрятанные шары по тому, где луч вышел из ящика', en: 'Find the hidden balls from where each beam leaves the box' },
  puzzlesGuess: { ru: 'Угадай код', en: 'Crack the Code' },
  puzzlesGuessDesc: { ru: 'Подобрать скрытую комбинацию цветов по подсказкам о попаданиях', en: 'Deduce the hidden colour code from hit-and-place clues' },
  puzzlesFlood: { ru: 'Заливка', en: 'Flood' },
  puzzlesFloodDesc: { ru: 'Залить всё поле одним цветом за отведённое число ходов. Тапни клетку того цвета, в который красить.', en: 'Flood the whole board with a single colour inside the move limit. Tap a square of the colour you want.' },
  puzzlesSameGame: { ru: 'Снос групп', en: 'Same Game' },
  puzzlesSameGameDesc: { ru: 'Снимай группы одного цвета. Тапни группу, потом ещё раз. Оставь не больше плиток, чем указано под полем: меньше остаток — больше звёзд.', en: 'Clear groups of one colour: the bigger the group, the bigger the score. Tap a group, then tap again to clear it. Goal: leave no more tiles than shown below the board. The fewer left, the more stars.' },
  puzzlesPegs: { ru: 'Колышки', en: 'Solitaire Pegs' },
  puzzlesPegsDesc: { ru: 'Перепрыгивать колышком через соседа, пока не останется один. Тяни колышек через соседа в пустую лунку.', en: 'Jump a peg over its neighbour until a single peg is left. Drag a peg over its neighbour into the empty hole.' },
  puzzlesInertia: { ru: 'Инерция', en: 'Inertia' },
  puzzlesInertiaDesc: { ru: 'Скользить стрелками до упора, собрать самоцветы и не влететь в мину. Ходи стрелками, в том числе по диагонали.', en: 'Slide with the arrows until you hit something: gather the gems, dodge the mines. Move with the arrows, diagonals too.' },
  puzzlesKeenDesc: { ru: 'В каждой группе арифметика сходится к числу в её углу. Нажми клетку, потом цифру снизу; второе действие ставит пометку', en: 'In each cage, the arithmetic must equal the number in its corner. Tap a cell, then a digit below; the second action leaves a pencil mark' },
  puzzlesBridgesIntroDesc: { ru: 'Соедини все острова мостами. Число на острове — сколько мостов к нему подходит. Мосты идут только прямо, вверх, вниз или вбок, и не пересекаются. Между двумя островами — не больше двух мостов. В конце с любого острова можно дойти до любого другого. Тяни от острова к соседнему: один раз — мост, ещё раз — двойной.', en: 'Connect all the islands with bridges. The number on an island says how many bridges reach it. Bridges run only straight, up, down or sideways, and never cross. There are at most two between a pair of islands. In the end you can walk from any island to any other. Drag from an island to its neighbour: once for a bridge, again for a double.' },
  puzzlesFillingIntroDesc: { ru: 'Заполни поле цифрами. Соседние по стороне клетки с одинаковой цифрой — одна область, и клеток в ней ровно столько, какая в ней цифра: у четвёрок область из 4 клеток, единица стоит одна. Нажми клетку, потом цифру под полем.', en: 'Fill the board with digits. Cells that share a side and a digit form one region, and it has exactly as many cells as its digit says: a region of fours has 4 cells, a one stands alone. Tap a cell, then a digit below the board.' },
  puzzlesFloodIntroDesc: { ru: 'Сделай всё поле одного цвета, пока не кончились ходы. Твоё пятно начинается в левом верхнем углу. Нажми клетку нужного цвета — пятно перекрасится и присоединит соседние клетки этого цвета. Кончились ходы — проигрыш.', en: 'Make the whole board one colour before you run out of moves. Your patch starts in the top left corner. Tap a cell of the colour you want: the patch takes that colour and joins the neighbouring cells of the same colour. Out of moves means you lose.' },
  puzzlesInertiaIntroDesc: { ru: 'Собери все самоцветы и не попади на мину. Шар катится по прямой, пока не упрётся в стену или не попадёт на клетку-остановку; самоцветы собирает на ходу. Мина на пути — проигрыш. Направление выбирай стрелками, можно и по диагонали.', en: 'Collect all the gems and stay off the mines. The ball rolls straight until it hits a wall or lands on a stop cell; it picks up gems on the way. Rolling onto a mine loses the game. Choose a direction with the arrows, diagonals included.' },
  puzzlesKeenIntroDesc: { ru: 'В каждой строке и каждом столбце стоят цифры от 1 до размера поля, без повторов. Поле разбито на группы. Цифры группы вместе с действием дают число из её угла: «6×» — произведение равно 6, «2−» — разность равна 2. Нажми клетку, потом цифру под полем. Кнопка «Карандаш» включает пометки — цифры, в которых ещё не уверен.', en: 'Every row and every column holds the numbers from 1 to the board size, with no repeats. The board is split into groups. The digits of a group, combined with its operation, give the number in its corner: “6×” means the product is 6, “2−” means the difference is 2. Tap a cell, then a digit below the board. The “Pencil” button turns on pencil marks for digits you are not sure of yet.' },
  puzzlesLoopyIntroDesc: { ru: 'Нарисуй одну замкнутую линию по сторонам клеток. Число в клетке — сколько её сторон занимает линия; у клетки без числа — сколько угодно. Линия не ветвится, не пересекает себя и нигде не обрывается. Пример: вокруг 0 линий нет. Нажми между двумя точками — появится отрезок. Кнопка «Нет линии» отмечает, где линии точно нет.', en: 'Draw one closed line along the sides of the cells. A number says how many sides of its cell the line uses; a cell without a number can have any. The line never branches, crosses itself or breaks off. Example: there are no lines around a 0. Tap between two dots to draw a piece. The “No line” button marks where there is surely no line.' },
  puzzlesPearlIntroDesc: { ru: 'Проведи одну замкнутую линию через все кружки. В чёрном кружке линия поворачивает, а в клетках до и после него идёт прямо. Через белый она проходит прямо, но хотя бы в одной соседней клетке поворачивает. Заходить во все клетки не нужно. Веди пальцем от клетки к клетке или нажми на границу между ними.', en: 'Draw one closed line through all the circles. In a black circle the line turns, and it runs straight through the cells just before and after it. It goes straight through a white circle but turns in at least one of the cells next to it. You need not visit every cell. Drag from cell to cell, or tap the border between them.' },
  puzzlesSignpostIntroDesc: { ru: 'Построй один путь через все клетки, от первой до последней. Из каждой клетки можно идти только туда, куда смотрит её стрелка, — на любое расстояние. Числа — номера шагов, часть уже дана. Тяни от клетки к следующей: они соединятся.', en: 'Build one path through every cell, from the first to the last. From each cell you may move only where its arrow points, any distance. The numbers are step numbers, and some are given. Drag from a cell to the next one to link them.' },
  puzzlesSinglesIntroDesc: { ru: 'Вычеркни лишние числа. В строке и в столбце среди оставшихся не должно быть одинаковых. Вычеркнутые клетки не касаются друг друга стороной, а оставшиеся связаны в одно целое. Пример: в строке 3 3 5 одну из троек надо вычеркнуть. Нажми клетку — она вычеркнута, ещё раз — возвращена. Кнопка «Оставить» обводит число, которое точно остаётся.', en: 'Cross out the extra numbers. Among those left, no number may repeat in a row or a column. Crossed-out cells never share a side, and the remaining cells stay connected in one piece. Example: in the row 3 3 5, one of the threes must go. Tap a cell to cross it out, tap again to bring it back. The “Keep” button circles a number that surely stays.' },
  puzzlesSoloIntroDesc: { ru: 'Заполни пустые клетки цифрами так, чтобы в каждой строке, каждом столбце и каждом блоке цифры не повторялись. Нажми клетку, потом цифру под полем. Кнопка «Карандаш» включает пометки — цифры, в которых ещё не уверен.', en: 'Fill the empty cells so that no digit repeats in any row, column or block. Tap a cell, then a digit below the board. The “Pencil” button turns on pencil marks for digits you are not sure of yet.' },
  puzzlesTowersIntroDesc: { ru: 'Цифра в клетке — высота башни. Число у края — сколько башен видно с этой стороны: высокая закрывает все низкие за ней. В каждой строке и каждом столбце стоят цифры от 1 до размера поля, без повторов. Нажми клетку, потом цифру под полем. Кнопка «Карандаш» включает пометки — цифры, в которых ещё не уверен.', en: 'The digit in a cell is the height of a tower. A number at the edge says how many towers you can see from there: a tall one hides every shorter one behind it. Every row and every column holds the numbers from 1 to the board size, with no repeats. Tap a cell, then a digit below the board. The “Pencil” button turns on pencil marks for digits you are not sure of yet.' },
  puzzlesTracksIntroDesc: { ru: 'Проложи одну железную дорогу от одного въезда на поле до другого. Число у края — сколько клеток с рельсами в этой строке или столбце. Путь не ветвится и не пересекает себя; рельсы, стоящие с начала, — его часть. Веди пальцем от клетки к клетке. Кнопка «Нет рельсов» отмечает, где рельсов нет.', en: 'Lay one railway from one entrance of the board to the other. A number at the edge says how many cells in that row or column have track. The line never branches or crosses itself; the pieces shown at the start belong to it. Drag from cell to cell. The “No track” button marks where there is no track.' },
  puzzlesUndeadIntroDesc: { ru: 'Рассади по пустым клеткам призраков, вампиров и зомби; сколько кого, написано над полем. Число у края — сколько чудовищ видно, если смотреть оттуда; взгляд отражается от зеркал. Вампира видно только напрямую, призрака — только в зеркале, зомби — всегда. Нажми клетку, потом чудовище под полем. Кнопка «Карандаш» включает пометки.', en: 'Place ghosts, vampires and zombies in the empty cells; how many of each is shown above the board. A number at the edge says how many monsters you see looking in from there; your view bounces off mirrors. Vampires are seen only directly, ghosts only in a mirror, zombies always. Tap a cell, then a monster below the board. The “Pencil” button turns on pencil marks.' },
  puzzlesUnequalIntroDesc: { ru: 'В каждой строке и каждом столбце стоят цифры от 1 до размера поля, без повторов. Знак между клетками сравнивает их: остриё смотрит на меньшую цифру. Нажми клетку, потом цифру под полем. Кнопка «Карандаш» включает пометки — цифры, в которых ещё не уверен.', en: 'Every row and every column holds the numbers from 1 to the board size, with no repeats. A sign between two cells compares them: the point faces the smaller digit. Tap a cell, then a digit below the board. The “Pencil” button turns on pencil marks for digits you are not sure of yet.' },
  puzzlesPegsIntroDesc: { ru: 'Оставь на поле один колышек. Ход — перепрыгнуть через соседний колышек в пустую лунку сразу за ним; тот, через который прыгнули, снимается. Прыгают вверх, вниз и вбок. Тяни колышек через соседа в пустую лунку. Если прыгать больше некуда, а колышков несколько, отмени ход или начни заново.', en: 'Leave a single peg on the board. A move is a jump over a neighbouring peg into the empty hole right behind it; the peg you jumped over is removed. Jumps go up, down and sideways. Drag a peg over its neighbour into the empty hole. If no jumps are left and several pegs remain, undo a move or start over.' },
  puzzlesSameGameIntroDesc: { ru: 'Убери с поля как можно больше плиток. Снимаются только группы: две и больше одноцветных плиток, соседних по стороне. Нажми группу — она выделится, нажми ещё раз — исчезнет, а плитки сверху упадут вниз. Одиночную плитку снять нельзя. Под полем указано, сколько плиток можно оставить; чем меньше останется, тем больше звёзд.', en: 'Clear as many tiles as you can. Only groups can be removed: two or more tiles of one colour that share a side. Tap a group to select it, tap again to remove it, and the tiles above fall down. A single tile cannot be removed. The number below the board says how many tiles you may leave; the fewer left, the more stars.' },
  puzzlesSinglesDesc: { ru: 'Числа уже расставлены: вычеркни повторы, не разорвав поле. Нажми клетку, чтобы вычеркнуть; второе действие обводит нужную', en: 'The numbers are already there: cross out repeats without splitting the grid. Tap a cell to cross it out; the second action circles one to keep' },
  puzzlesTentsDesc: { ru: 'Поставить палатку у каждого дерева, соблюдая счёт по краям. Тап — палатка, второе действие — трава', en: 'Put a tent by each tree, matching the counts on the edges. Tap for a tent; the second action marks grass' },
  puzzlesTentsIntroDesc: { ru: 'У каждого дерева должна стоять своя палатка — вплотную сверху, снизу, слева или справа; палаток ровно столько, сколько деревьев. Палатки не касаются друг друга даже углом. Числа у края поля — сколько палаток в этой строке или столбце. Пример: у строки 0 палаток нет, её можно целиком отметить травой. Нажатие по пустой клетке ставит палатку; кнопка «Трава» отмечает «здесь палатки нет»; нажатие по занятой клетке очищает её. Трава для решения не обязательна.', en: 'Every tree needs its own tent right next to it — above, below, left or right — and there are exactly as many tents as trees. Tents never touch each other, not even diagonally. The numbers at the edge say how many tents are in that row or column. Example: a row marked 0 has no tents, so you can cover all of it with grass. Tap an empty cell to pitch a tent; the “Grass” button marks “no tent here”; tapping a filled cell clears it. Grass is not required to solve.' },
  puzzlesMagnetsDesc: { ru: 'Сверху и слева — сколько «+» в ряду, снизу и справа — «−». Тап — магнит; «Пусто» — пустое домино, его тоже ставят', en: 'Edge numbers: top and left count the “+” in that line, bottom and right the “−”. Tap for a magnet; “Empty” lays blank dominoes — they count too' },
  puzzlesMagnetsIntroDesc: { ru: 'Поле разбито на домино — видны только их контуры. Каждое домино — либо магнит с полюсами «+» и «−», либо пустое. Числа вокруг поля считают полюса в своём ряду: сверху и слева — сколько «+», снизу и справа — сколько «−»; где числа нет, ряд свободен. Одинаковые полюса не касаются стороной, пустые половинки могут стоять где угодно. Пример: у строки слева 2, справа 1 — в ней два «+», один «−», а остальные клетки пустые. Нажатие по домино кладёт магнит «+» на эту половинку, второе нажатие переворачивает его, третье убирает. Кнопка «Пусто» под полем ставит пустое домино. Решено, только когда решено каждое домино: пустые тоже надо поставить.', en: 'The board is split into dominoes — you only see their outlines. Each domino is either a magnet with a “+” end and a “−” end, or blank. The numbers around the board count poles in their line: top and left say how many “+”, bottom and right how many “−”; a line with no number is free. Equal poles never touch side by side; blank halves can sit anywhere. Example: a row with 2 on the left and 1 on the right holds two “+” and one “−”, and all its other cells are blank. Tap a domino to lay a magnet with “+” on that half; tap again to flip it, a third time to clear it. The “Empty” button below the board lays a blank domino. It is solved only when every domino is decided — blank ones must be placed too.' },
  puzzlesPearlDesc: { ru: 'Замкнутая петля: белый кружок требует прямой, чёрный — поворота. Тапни между клетками — проведёшь черту.', en: 'A closed loop: white circles need a straight, black ones a turn. Tap between cells to draw a line.' },
  puzzlesSlantDesc: { ru: 'Провести диагональ в каждой клетке и не замкнуть ни одной петли', en: 'Draw a diagonal in every cell and close no loop' },
  puzzlesMapDesc: { ru: 'Соседние области — разного цвета. Цвет тянут пальцем от закрашенной области к пустой; «Карандаш» — пометка-догадка', en: 'Colour the regions so that neighbours differ. Drag from a coloured region to an empty one to carry the colour; the second action leaves a pencil mark' },
  puzzlesMapIntroDesc: { ru: 'Каждую область карты надо закрасить одним из четырёх цветов так, чтобы соседи с общей границей были разного цвета; касание только углом соседством не считается. Уже закрашенные области менять нельзя — с них и берут цвет. Проведи пальцем от закрашенной области к пустой — цвет перенесётся; протяжка от пустой области стирает цвет. С кнопкой «Карандаш» цвет ложится штриховкой — это заметка «может быть этот цвет», в одной области можно оставить несколько. Пример: у области три соседа уже трёх разных цветов — ей остаётся только четвёртый.', en: 'Colour every region of the map with one of four colours so that neighbours sharing a border get different colours; touching only at a corner doesn\'t count. Regions coloured from the start can\'t be changed — that\'s where you pick colours up. Drag from a coloured region into an empty one to carry the colour over; dragging from an empty region clears a colour. With the “Pencil” button the colour goes on as hatching — a note meaning “might be this colour”, and one region can hold several. Example: a region whose three neighbours already use three different colours can only take the fourth.' },
  puzzlesSignpostDesc: { ru: 'Соединить числа по порядку, каждый шаг — вдоль стрелки. Тяни от клетки к следующей.', en: 'Link the numbers in order, each step along an arrow. Drag from one cell to the next.' },
  puzzlesFillingDesc: { ru: 'В каждой клетке — размер её связной области. Нажми клетку, потом цифру снизу', en: 'Each cell holds the size of its own connected region. Tap a cell, then a digit below' },
  puzzlesDominosaDesc: { ru: 'Найти, где лежит каждая домино полного набора. Тап по линии между числами — домино; «Нет домино» — здесь её нет', en: 'Rebuild how a full set of dominoes lies on the grid. Tap the line between two numbers to join them; the second action marks that no domino is there' },
  puzzlesDominosaIntroDesc: { ru: 'На поле лежал полный набор домино: каждая пара чисел от 0 до наибольшего встречается ровно один раз. Домино убрали, остались только числа — восстанови, где лежала каждая. Нажатие по линии между двумя соседними числами кладёт домино, повторное убирает. Кнопка «Нет домино» рисует черту «эти два числа — не одна домино». Кнопки с числами под полем подсвечивают все клетки с этим числом, сразу до двух чисел. Пример: домино 0-0 одно на весь набор — если два нуля стоят рядом только в одном месте, оно лежит там.', en: 'A full set of dominoes once lay on the board: every pair of numbers from 0 up to the largest appears exactly once. The dominoes were removed and only the numbers stayed — work out where each one lay. Tap the line between two neighbouring numbers to lay a domino there; tap again to remove it. The “No domino” button draws a bar meaning “these two numbers are not one domino”. The number buttons below the board highlight every cell with that number, up to two numbers at once. Example: there is only one 0-0 domino in the set — if two zeros sit side by side in just one place, it lies there.' },
  puzzlesTracksDesc: { ru: 'Достроить рельсы от края до края по счёту в строках и столбцах. Тяни от клетки к клетке: форму задаёт путь, поворачивать ничего не надо.', en: 'Complete the track edge to edge, matching row and column counts. Drag square to square: the path sets the shape, nothing needs rotating.' },
  puzzlesPatternDesc: { ru: 'Числа у строк и столбцов — длины чёрных отрезков по порядку. Тап — чёрная, «Крестик» — белая; нужны все клетки', en: 'Row and column numbers are the lengths of black runs, in order. Tap for black, “Cross” for white; it counts once every cell is decided' },
  puzzlesPatternIntroDesc: { ru: 'Каждую клетку надо сделать чёрной или белой. Числа слева от строки — длины чёрных отрезков в ней по порядку слева направо, числа над столбцом — сверху вниз. Между отрезками — хотя бы одна белая клетка. Пример: у строки «3 1» — три чёрные подряд, дальше хотя бы одна белая, потом одна чёрная; у строки «0» все клетки белые. Нажатие делает клетку чёрной, протяжка по строке или столбцу красит подряд. Кнопка «Крестик» делает клетку белой. Решено, только когда решены все клетки: серых не осталось, белые тоже отмечены.', en: 'Every cell must end up black or white. The numbers left of a row are the lengths of its black runs, in order from left to right; the numbers above a column go from top to bottom. Runs are separated by at least one white cell. Example: a row marked “3 1” has three blacks in a row, then at least one white, then one black; a row marked “0” is all white. Tap to make a cell black; drag along a row or column to fill a run. The “Cross” button makes a cell white. It is solved only when every cell is decided: no grey left, whites marked too.' },
  puzzlesGalaxiesDesc: { ru: 'Разрезать поле на области: одна точка в центре симметрии каждой. Тап по линии — стенка; верная область перекрашивается', en: 'Cut the grid into regions, each symmetric about its one dot. Tap a line for a wall; a correct region changes colour' },
  puzzlesGalaxiesIntroDesc: { ru: 'Поле надо разрезать стенками на области. В каждой области ровно одна точка, и область симметрична вокруг неё: поверни её на пол-оборота вокруг точки — совпадёт сама с собой. Точка стоит в центре клетки, на стенке между клетками или в углу. Каждая клетка входит в какую-то область, лишних стенок внутри области нет. Пример: вокруг точки на стенке между двумя клетками годится область ровно из этих двух клеток. Верная область сразу перекрашивается: с белой точкой — в белый, с чёрной — в тёмный. Серая клетка ещё не в верной области, и пока серые есть, головоломка не решена. Нажатие по линии между клетками ставит или убирает стенку. Кнопка «Пометка» рисует стрелки-заметки для себя, для решения они не нужны.', en: 'Cut the board with walls into regions. Each region holds exactly one dot and is symmetric around it: turn it half a turn about the dot and it lands on itself. A dot sits in the middle of a cell, on the wall between two cells, or on a corner. Every cell belongs to some region, and there are no extra walls inside a region. Example: around a dot on the wall between two cells, a region of just those two cells works. A correct region changes colour at once — white for a white dot, dark for a black dot. A grey cell is not yet in a correct region, and while any grey remains the puzzle is not solved. Tap the line between cells to place or remove a wall. The “Mark” button draws reminder arrows for yourself; you don\'t need them to solve.' },
  puzzlesFifteenDesc: { ru: 'Нажимай плитку рядом с пустой клеткой или води стрелками — собери порядок', en: 'Tap a tile next to the gap, or use the arrows — restore the order' },
  puzzlesLightUpDesc: { ru: 'Осветить всё поле фонарями. Тап — поставить фонарь, второе действие — метка «сюда фонарь не ставить»', en: 'Light the whole grid with lamps. Tap to place a lamp; the second action marks a cell as “no lamp”' },
  puzzlesLightUpIntroDesc: { ru: 'Надо осветить все белые клетки. Фонарь светит на свою клетку и по прямой во все четыре стороны до чёрной клетки. Два фонаря не должны освещать друг друга. Число на чёрной клетке — сколько фонарей стоит вплотную к ней сверху, снизу, слева и справа; рядом с чёрной клеткой без числа фонарей может быть сколько угодно. Пример: 0 — рядом ни одного фонаря, 4 — фонари со всех четырёх сторон. Нажатие ставит или убирает фонарь; кнопка «Не ставить» ставит метку «здесь фонаря нет». Освещённое желтеет, ошибки краснеют: решено, когда всё жёлтое и красного нет.', en: 'Light up every white cell. A lamp lights its own cell and shines in straight lines in all four directions until a black cell. No two lamps may shine on each other. A number on a black cell says how many lamps sit right next to it — above, below, left and right; a black cell without a number can have any number of lamps beside it. Example: 0 means no lamp beside it, 4 means lamps on all four sides. Tap to place or remove a lamp; the “No lamp” button marks “no lamp here”. Lit cells turn yellow and mistakes turn red: it is solved when everything is yellow and nothing is red.' },
  puzzlesLoopyDesc: { ru: 'Собрать одну замкнутую петлю по числам в клетках. Тапни между двумя точками — проведёшь черту.', en: 'Build one closed loop guided by the numbers. Tap between two dots to draw a line.' },
  /**
   * ⚠️ ЗДЕСЬ БЫЛО ВРАНЬЁ, И ОНО ЖИЛО В ДВЕНАДЦАТИ ЯЗЫКАХ: «Поровну кружков и точек».
   * Замер 11.09.2026 по всем семи ступеням: кругов на доске НОЛЬ, в `unruly.c` нет
   * ни одного `draw_circle` — движок рисует чёрные и белые КВАДРАТЫ. Человек читал
   * задание и искал на доске то, чего там нет.
   */
  puzzlesUnrulyDesc: { ru: 'Поровну чёрных и белых клеток, трёх одинаковых подряд не бывает', en: 'Equal black and white cells, never three of a kind in a row' },
  /* Головоломки Тэтхэма: имена режимов. Движок один, экран один, правила его. */
  puzzlesKeen: { ru: 'Клетки с арифметикой', en: 'Arithmetic Cages' },
  puzzlesSingles: { ru: 'Лишние числа', en: 'Extra Numbers' },
  puzzlesTents: { ru: 'Палатки у деревьев', en: 'Tents by the Trees' },
  puzzlesMagnets: { ru: 'Магниты', en: 'Magnets' },
  puzzlesPearl: { ru: 'Жемчужная петля', en: 'Pearl Loop' },
  puzzlesSlant: { ru: 'Косые черты', en: 'Slashes' },
  puzzlesMap: { ru: 'Раскраска карты', en: 'Map Colouring' },
  puzzlesSignpost: { ru: 'Указатели', en: 'Signposts' },
  puzzlesFilling: { ru: 'Заполнение областей', en: 'Filling Regions' },
  puzzlesDominosa: { ru: 'Домино', en: 'Dominoes' },
  puzzlesTracks: { ru: 'Рельсы', en: 'Train Tracks' },
  puzzlesPattern: { ru: 'Японский кроссворд', en: 'Nonogram' },
  puzzlesGalaxies: { ru: 'Галактики', en: 'Galaxies' },
  puzzlesFifteen: { ru: 'Пятнашки', en: 'Fifteen' },
  puzzlesLightUp: { ru: 'Фонари', en: 'Light Up' },
  puzzlesLoopy: { ru: 'Замкнутая петля', en: 'Closed Loop' },
  puzzlesUnrulyRule: {
    ru: 'В каждой строке и каждом столбце поровну кружков и точек. Трёх одинаковых подряд не бывает. Нажимай клетку, чтобы перебрать: пусто → ○ → ●',
    en: 'Every row and column holds as many circles as dots. Three of a kind in a row never happens. Tap a cell to cycle: empty → ○ → ●',
  },
  /**
   * ПУСТАЯ РАЗВИЛКА. Экран развилки — меню; когда за ним профилю не открыто ни
   * одного упражнения, он рисовал заголовок, подпись «Выбери упражнение» и НИЧЕГО
   * под ней. Замер 09.09.2026 на собранном вебе: так вели себя 6 развилок из 17 у
   * профиля «Бесплатный» и 4 из 17 у «Детей». Снаружи это «не запускается, ошибка».
   */
  hubEmptyTitle: { ru: 'В этом профиле здесь пока пусто', en: 'Nothing here in this profile yet' },
  hubEmptyDesc: {
    ru: 'Упражнения этой развилки не входят в выбранный профиль. Их можно открыть, сменив профиль в настройках.',
    en: 'The exercises behind this entry are not part of the selected profile. Switch profiles in settings to open them.',
  },
  hubEmptyAction: { ru: 'Ко всем играм', en: 'All games' },
  /** Профиль ещё читается — список пуст не потому, что закрыт. */
  hubLoading: { ru: 'Загружаем…', en: 'Loading…' },
  shareResult: { ru: 'Поделиться', en: 'Share' },
  shareCopied: { ru: 'Результат скопирован ✓', en: 'Result copied ✓' },
  configureGame: { ru: 'Настройка игры', en: 'Configure Game' },
  errors: { ru: 'Ошибки', en: 'Errors' },
  seconds: { ru: 'сек', en: 'sec' },

  // Categories
  // 4 categories (v1.2.0 Lumosity-style)
  areaBalanceTitle: { ru: 'Баланс тренировок', en: 'Training balance' },
  areaBalanceHint: { ru: 'Доля ваших тренировок по областям. Это не оценка способностей — мы не меряем их и не обещаем: это то, что вы на самом деле качаете, а что обходите стороной.', en: 'How your training is split across areas. Not a rating of ability — we do not measure that and do not claim to: this is what you actually train and what you skip.' },
  areaBalanceWeak: { ru: 'Реже всего вы тренируете: {area}', en: 'You train this the least: {area}' },
  areaBalanceEmpty: { ru: 'Сыграйте несколько партий — и здесь появится картина.', en: 'Play a few rounds and the picture will appear here.' },
  areaTrendUp: { ru: 'результат вырос на {n}% — 2 недели к двум предыдущим', en: 'score up {n}% — last 2 weeks vs the 2 before' },
  areaTrendDown: { ru: 'результат снизился на {n}% — 2 недели к двум предыдущим', en: 'score down {n}% — last 2 weeks vs the 2 before' },
  catMemory:    { ru: 'Память',                          en: 'Memory' },
  catAttention: { ru: 'Внимание',                        en: 'Attention' },
  catLogic:     { ru: 'Логика и принятие решений',       en: 'Logic & Decisions' },
  // ЗАЧЕМ «самоконтроль» вместо «торможение» (репорт тестировщика: «Торможение?
  // не совсем понятно что это»): «торможение» — калька с inhibition, вне
  // психологии читается как автомобильное. Суть категории (ингибиторный
  // контроль = затормозить готовую реакцию) сохранена: «самоконтроль» — бытовое
  // название ровно этого. Вариант «Скорость и реакция» отброшен — он теряет
  // смысл подавления и превращает категорию в «просто быстро».
  catAction:    { ru: 'Скорость и самоконтроль',         en: 'Speed & Self-Control' },
  catIntuition: { ru: 'Интуиция и риск',                 en: 'Intuition & Risk' },
  // Legacy keys (kept for back-compat with anything that still references them)

  // Round-3 games — names
  pattern:    { ru: 'Паттерны: мышление',         en: 'Patterns: Reasoning' },
  choiceRt:   { ru: 'Выбор-реакция: скорость',    en: 'Choice RT: Speed' },
  numberBonds:{ ru: 'Числовые пары: счёт',        en: 'Number Bonds: Math' },
  setGame:    { ru: 'SET: тройки признаков',      en: 'SET: Triples' },
  stopSignal: { ru: 'Стоп-сигнал: торможение',    en: 'Stop-Signal: Inhibition' },

  // Round-3 — descriptions
  patternDesc:    { ru: 'Продолжите числовую последовательность', en: 'Continue the number sequence' },
  choiceRtDesc:   { ru: 'Жмите по направлению стрелки',           en: 'Tap in the arrow direction' },
  numberBondsDesc:{ ru: 'Найдите числа с заданной суммой',        en: 'Find numbers that sum to target' },
  setGameDesc:    { ru: 'Найдите тройку по 4 признакам',           en: 'Find a triple by 4 attributes' },
  stopSignalDesc: { ru: 'Жмите Go, но останавливайтесь по сигналу', en: 'Press Go, but stop on signal' },

  // Round-3 — intro descriptions
  patternIntroDesc: {
    ru: 'Нажмите на число внизу, которое продолжает последовательность. Перед вами 4 числа — они подчинены скрытому правилу (арифметическая прогрессия, удвоение, квадраты, Фибоначчи и т.д.). Найдите следующее число. Тренирует абстрактное мышление, выявление закономерностей и математическую интуицию.',
    en: 'Tap the number below that continues the sequence. You see 4 numbers — they follow a hidden rule (arithmetic, doubling, squares, Fibonacci, etc.). Find the next number. Trains abstract thinking, pattern detection and mathematical intuition.'
  },
  choiceRtIntroDesc: {
    ru: 'На экране появится стрелка ←, → , ↑ или ↓. Нажмите кнопку соответствующего направления как можно быстрее. Тренирует скорость выбора и точность моторных реакций.',
    en: 'An arrow ←, →, ↑ or ↓ appears. Tap the matching direction button as fast as you can. Trains choice speed and motor accuracy.'
  },
  // Справка описывала ЦЕЛЬ, но не механику: сколько кружков брать, как снять
  // ошибочный выбор, надо ли что-то нажимать в конце и что за счётчик сверху —
  // ничего этого не было. Репорт Вали с этого экрана: «слишком сложно».
  // Игра нормальная, непонятны были правила. Числа сверены с levelParams.
  numberBondsIntroDesc: {
    ru: 'Сверху — целевое число. Нажимайте кружки, чтобы набрать из них ровно эту сумму: на первых уровнях хватает двух-трёх, дальше слагаемых больше. Нажали лишний — тапните по нему ещё раз, он снимется; «Сбросить» очищает всё. Набрали — жмите «Проверить». На каждую задачу есть время, счётчик идёт сверху: не уложились или ошиблись с суммой — это ошибка, на уровень их допускается две. Тренирует устный счёт и поиск комбинаций.',
    en: 'The target number is at the top. Tap chips to make exactly that sum: two or three are enough at first, more later on. Tapped a wrong one — tap it again to remove it; “Reset” clears everything. Once the sum is right, press “Check”. Each puzzle is timed — the counter runs at the top: running out or getting the sum wrong counts as an error, and two are allowed per level. Trains mental arithmetic and combination search.'
  },
  setGameIntroDesc: {
    ru: 'Нажмите на три карточки, образующие SET. Каждая карточка имеет 4 признака: цвет, форма, штриховка, количество. Найдите тройку, где каждый признак либо одинаков на всех трёх, либо разный на всех трёх. Тренирует визуальную логику.',
    en: 'Tap the three cards that form a SET. Each card has 4 attributes: color, shape, shading, count. Find a triple where every attribute is either identical across all three or all different. Trains visual logic.'
  },
  stopSignalIntroDesc: {
    ru: 'Жмите Go при появлении зелёного сигнала. Но если после Go появится красный — резко остановитесь и не нажимайте. Усложнённая версия Go/No-Go: тренирует префронтальный контроль и подавление уже начатого действия.',
    en: 'Press Go on the green signal. But if a red signal follows — stop and do not press. A harder Go/No-Go: trains prefrontal control and suppression of already-initiated actions.'
  },

  // Round-3 — benefits
  benefitPattern1:    { ru: 'Распознавание паттернов', en: 'Pattern recognition' },
  benefitPattern2:    { ru: 'Абстрактное мышление',   en: 'Abstract thinking' },
  benefitPattern3:    { ru: 'Математическая интуиция', en: 'Math intuition' },
  benefitChoiceRt1:   { ru: 'Скорость реакции',       en: 'Reaction speed' },
  benefitChoiceRt2:   { ru: 'Точность выбора',         en: 'Choice accuracy' },
  benefitChoiceRt3:   { ru: 'Моторный контроль',       en: 'Motor control' },
  benefitNumberBonds1:{ ru: 'Устный счёт',             en: 'Mental arithmetic' },
  benefitNumberBonds2:{ ru: 'Гибкость мышления',       en: 'Flexible thinking' },
  benefitNumberBonds3:{ ru: 'Поиск комбинаций',        en: 'Combinatorial search' },
  benefitSet1:        { ru: 'Визуальная логика',       en: 'Visual logic' },
  benefitSet2:        { ru: 'Параллельный анализ',     en: 'Parallel analysis' },
  benefitSet3:        { ru: 'Внимание к признакам',    en: 'Attribute attention' },
  benefitStopSignal1: { ru: 'Префронтальный контроль', en: 'Prefrontal control' },
  benefitStopSignal2: { ru: 'Подавление действия',     en: 'Action suppression' },
  benefitStopSignal3: { ru: 'Импульсный контроль',     en: 'Impulse control' },

  // Shared labels
  trialsLabel: { ru: 'Количество попыток', en: 'Number of trials' },
  patternHint: { ru: 'Какое число продолжает последовательность?', en: 'Which number continues the sequence?' },
  numberBondsHint: { ru: 'Сумма должна быть равна', en: 'Sum must equal' },
  setHint: { ru: 'Выберите три карточки, образующие SET', en: 'Pick three cards that form a SET' },
  stopHint: { ru: 'Зелёный — Go. Появился красный — стоп!', en: 'Green = Go. Red appears = STOP!' },
  goBtn: { ru: 'GO', en: 'GO' },
  reaction: { ru: 'Реакция', en: 'Reaction' },
  meanReaction: { ru: 'Средняя реакция', en: 'Mean RT' },
  hits: { ru: 'Попадания', en: 'Hits' },
  misses: { ru: 'Промахи', en: 'Misses' },

  // Round-4 games — names
  mentalRotation: { ru: 'Ментальная ротация',  en: 'Mental Rotation' },
  readingSpan:    { ru: 'Reading Span: память',en: 'Reading Span: Memory' },
  switchingTask:  { ru: 'Переключение задач',  en: 'Task Switching' },
  visualSearch:   { ru: 'Визуальный поиск',    en: 'Visual Search' },
  sdmt:           { ru: 'SDMT: символ→цифра',  en: 'SDMT: Symbol→Digit' },

  // Round-4 — descriptions
  mentalRotationDesc: { ru: 'Найдите повёрнутую копию фигуры',     en: 'Find the rotated copy of a shape' },
  spatialLab: { ru: 'Пространственная лаборатория', en: 'Spatial Lab' },
  spatialLabDesc: { ru: 'Трубы и поворот чисел — два упражнения на мысленное вращение', en: 'Pipes and number twist — two exercises in mental rotation' },
  spatialLabIntroDesc: { ru: 'Четыре головоломки на одном экране. «Сеть труб»: нажми трубу, чтобы выбрать её, и поворачивай кнопками «Влево» и «Вправо» под полем, пока вода не дойдёт до каждого конца. Двойное нажатие по трубе или клетке тоже поворачивает — по часовой. «Поворот чисел»: нажми клетку — выберется блок 2×2 с этой клеткой; те же кнопки вращают его целиком, расставь числа по порядку. «Сдвиг чисел» и «Сеть со сдвигом»: нажми клетку — выделятся её строка и столбец; стрелки ← → сдвигают строку, ↑ ↓ — столбец, по кругу. Уровень личный, партия сохраняется на устройстве.', en: 'Four puzzles on one screen. “Pipe Network”: tap a pipe to select it and turn it with the “Left” and “Right” buttons below the board until water reaches every end. A double tap on a pipe or cell turns it clockwise too. “Number Twist”: tap a cell to select a 2×2 block with that cell; the same buttons turn the whole block — put the numbers in order. “Number Slide” and “Sliding Network”: tap a cell to select its row and column; the ← → arrows slide the row and ↑ ↓ the column, round and round. Your own level; the game is saved on the device.' },
  /**
   * Правила каждого упражнения лаборатории ОТДЕЛЬНО — цель и управление ровно так, как их
   * умеет нативный экран на 30.09.2026 (кнопки под полем, двойное нажатие у сети и поворота
   * чисел, стрелки у сдвигов). Задача 848da95d: общий `spatialLabIntroDesc` описывает все
   * четыре сразу, а человек открывает правила ИЗНУТРИ одного упражнения.
   */
  spatialLabRulesNet: { ru: 'Нажми трубу, чтобы выбрать её, и поворачивай кнопками под полем или двойным нажатием по трубе — по часовой. Цель: вода от источника доходит до каждой трубы, и нигде не остаётся открытого конца.', en: 'Tap a pipe to select it, then turn it with the buttons below the board or by double-tapping the pipe — clockwise. Goal: water from the source reaches every pipe, with no open end anywhere.' },
  spatialLabRulesTwiddle: { ru: 'Нажми клетку — выберется блок 2×2 с ней. Кнопки под полем или двойное нажатие поворачивают блок целиком. Расставь числа по порядку; сами числа при повороте остаются прямыми.', en: 'Tap a cell to select the 2×2 block with it. The buttons below the board or a double tap turn the whole block. Put the numbers in order; the numbers themselves stay upright as the block turns.' },
  spatialLabRulesSixteen: { ru: 'Нажми клетку — выделятся её строка и столбец. Стрелки ← и → сдвигают строку, ↑ и ↓ — столбец, по кругу на одну клетку. Расставь числа по порядку.', en: 'Tap a cell to highlight its row and column. The ← and → arrows slide the row, ↑ and ↓ slide the column, round and round by one cell. Put the numbers in order.' },
  spatialLabRulesNetslide: { ru: 'Трубы здесь не поворачиваются, а ездят целыми строками и столбцами: нажми клетку и сдвигай стрелками ← → и ↑ ↓. Источник едет вместе со своей строкой. Цель: вода доходит до каждой трубы без открытых концов.', en: 'Here the pipes don’t turn — they ride along with whole rows and columns: tap a cell and slide it with the ← → and ↑ ↓ arrows. The source moves with its row. Goal: water reaches every pipe with no open ends.' },
  teachNavigatorRoute: { ru: 'Проговаривай маршрут стрелками: «вверх, вправо, вправо, вниз» — цепочку держать легче, чем картинку. Повернули карту — поверни и стрелки вместе с ней.', en: 'Say the route as arrows — “up, right, right, down”: a chain is easier to hold than a picture. If the map is rotated, rotate the arrows with it.' },
  teachNavigatorTurns: { ru: 'Поворот считают от направления движения, а не от экрана: мысленно встань лицом по ходу. Шёл вверх и свернул вправо по экрану — это «Направо»; шёл вниз и свернул вправо по экрану — уже «Налево».', en: 'A turn is counted from the direction of travel, not from the screen: picture yourself facing forward. Going up and turning right on screen is “Right”; going down and turning right on screen is already “Left”.' },
  teachNavigatorHome: { ru: 'Веди общий счёт сдвига: сколько клеток всего ушёл вправо-влево и вверх-вниз. Дом — в обратную сторону от этой суммы: ушёл на 2 вправо и на 1 вверх — дом внизу слева, это «Юго-запад».', en: 'Keep a running total of the shift: how many cells you went right or left and up or down in all. Home lies opposite that sum: 2 right and 1 up means home is down and to the left — “South-west”.' },
  teachTrailA: { ru: 'Ищи следующее число заранее: пока ведёшь линию к «3», глазами уже найди «4». Поиск идёт вместе с движением — так и выигрывается время.', en: 'Look for the next number ahead of time: while you draw the line to “3”, your eyes already find “4”. Searching while moving is where the time is won.' },
  teachTrailB: { ru: 'Держи в голове пару, а не два отдельных счёта: «1 — А, 2 — Б, 3 — В». Проговаривай её — тогда переход от числа к букве не сбивает с места.', en: 'Hold the pair in mind, not two separate counts: “1 — A, 2 — B, 3 — C”. Say it aloud — then switching from number to letter won’t throw you off.' },
  spatialNet: { ru: 'Сеть труб', en: 'Pipe Network' },
  spatialTwiddle: { ru: 'Поворот чисел', en: 'Number Twist' },
  spatialSixteen: { ru: 'Сдвиг чисел', en: 'Number Slide' },
  spatialNetslide: { ru: 'Сеть со сдвигом', en: 'Sliding Network' },
  spatialNetDesc: { ru: 'Поверни трубы так, чтобы вода дошла до каждого конца', en: 'Rotate the pipes so water reaches every end' },
  spatialTwiddleDesc: { ru: 'Вращай блок 2×2 и расставь числа по порядку', en: 'Rotate a 2×2 block and put the numbers in order' },
  // Развилка названа по флагману, но не слово в слово (гейт dictionary-duplicates: ru+en не должны совпадать с mentalRotation).
  spatialGroup: { ru: 'Пространство', en: 'Space' },
  spatialGroupDesc: { ru: 'Повернуть в уме, растолкать, проложить путь', en: 'Turn it in your head, push it through, plot a path' },
  spatialGroupNumbers: { ru: 'Числа на поле', en: 'Numbers on the Board' },
  spatialGroupLoops: { ru: 'Петли', en: 'Loops' },
  spatialGroupExit: { ru: 'Освобождение выхода', en: 'Clear the Exit' },
  spatialGroupFootnote: { ru: 'Общее у всех: ход надо просчитать в голове заранее — на поле почти каждый ход выглядит законным и заводит в тупик.', en: 'What they share: the move has to be worked out in your head first — on the board almost any move looks legal and leads nowhere.' },
  spatialGroupIntroDesc: { ru: 'Девять упражнений про пространство: повернуть в уме, растолкать блоки, проложить путь. «Ментальная ротация» — найди повёрнутую копию фигуры из кубиков. «Поворот чисел» — вращай блок 2×2, чтобы расставить числа по порядку. «Сеть труб» — поворачивай трубы, чтобы вода дошла до каждого конца.', en: 'Nine exercises about space: turn things in your mind, push blocks through, plot a path. “Mental Rotation” — find the rotated copy of a cube shape. “Number Twist” — rotate a 2×2 block to put the numbers in order. “Pipe Network” — turn the pipes so water reaches every end.' },
  readingSpanDesc:    { ru: 'Оцените смысл каждого предложения и запомните его последнее слово', en: 'Judge each sentence’s meaning and remember its last word' },
  switchingTaskDesc:  { ru: 'Чередуйте правила числа/буквы',        en: 'Alternate number/letter rules' },
  visualSearchDesc:   { ru: 'Найди все заданные фигуры среди похожих', en: 'Find all the target shapes among similar ones' },
  sdmtDesc:           { ru: 'Кодируйте символы цифрами по таблице', en: 'Encode symbols by lookup table' },

  // Round-4 — intro descriptions
  mentalRotationIntroDesc: {
    ru: 'Сверху — эталон, снизу — варианты ответа. В основном задании «Поворот» выбери ту же фигуру, только повёрнутую: остальные варианты — её зеркальное отражение или другая фигура. С уровнем добавляются новые задания: «Проекция», «Развёртка», «Точка зрения», «Одинаковая фигура», «Сборка», «Память», «Три вида», «Срез», «Недостающая часть» и «Сечение»; вопрос каждого написан над эталоном. Тренирует пространственное мышление и мысленное вращение. Перед началом партии можно выбрать один вид заданий и отработать только его.',
    en: 'The reference is at the top, the answer options below. In the main task, “Rotation”, pick the same shape, just turned: the other options are its mirror image or a different shape. As you level up, new tasks join in: “Projection”, “Cube net”, “Viewpoint”, “Same figure”, “Assembly”, “Memory”, “Three views”, “Slice”, “Missing piece” and “Cross-section”; each one’s question is written above the reference. Trains spatial reasoning and mental rotation. Before a round you can pick one task kind and practise just that.'
  },
  readingSpanIntroDesc: {
    ru: 'Читайте предложения по очереди. Для каждого: оцените, есть ли в нём смысл (✓ или ✗), И запомните последнее слово. После N предложений впишите все последние слова в правильном порядке. Это классический тест рабочей памяти Дэйнмана-Карпентера (RWMC).',
    en: 'Read sentences one at a time. For each: judge whether it makes sense (✓ or ✗) AND remember the last word. After N sentences, type all the last words in order. This is the classic Daneman-Carpenter Reading Working Memory test.'
  },
  switchingTaskIntroDesc: {
    ru: 'Видишь пару вроде «3A». Плашка сверху говорит, что именно оценивать: цифру — чётная или нечётная, либо букву — гласная или согласная. Задание меняется без предупреждения, следи за плашкой. Сразу после смены ответ всегда выходит медленнее, чем при повторе того же задания, — эта задержка и есть то, что здесь меряют.',
    en: 'You see a pair like "3A". The cue on top says what to judge: the digit — odd or even, or the letter — vowel or consonant. The task changes without warning, so watch the cue. Right after a change the answer always comes out slower than when the task repeats — and that delay is what is being measured here.'
  },
  visualSearchIntroDesc: {
    ru: 'Нажимай на фигуры в поле, которые совпадают с образцом. Поле заполнено похожими фигурами под разными углами. Найди все заданные — образец показан рядом. Искомая фигура меняется каждый раунд, а с уровнями объектов и целей становится больше. Классическая парадигма селективного внимания.',
    en: 'Tap the shapes in the field that match the sample. The field is filled with similar shapes at various angles. Find all the target shapes — the reference is shown alongside. The target changes every round, and as levels rise there are more objects and targets. A classic selective-attention paradigm.'
  },
  sdmtIntroDesc: {
    ru: 'В таблице: 9 символов ↔ 9 цифр (привязка случайная для каждой игры). Появляется символ — нажмите соответствующую цифру. За отведённое время делайте максимум правильных ответов. Чувствительный показатель скорости обработки информации. Это та же игра, что в утренней «Зарядке»: там она — замер скорости на 60 секунд, здесь — тренировка.',
    en: 'A table maps 9 symbols ↔ 9 digits (random per game). A symbol appears — press the matching digit. Make as many correct answers as possible in the time limit. A sensitive measure of processing speed. This is the same game as in the morning “Workout”: there it is a 60-second speed check, here it is practice.'
  },

  // Round-4 — benefits
  benefitMr1: { ru: 'Пространственное мышление', en: 'Spatial reasoning' },
  benefitMr2: { ru: 'Ментальная ротация',         en: 'Mental rotation' },
  benefitMr3: { ru: 'Визуально-аналитическая работа', en: 'Visuo-analytic work' },
  benefitRs1: { ru: 'Рабочая память',             en: 'Working memory' },
  benefitRs2: { ru: 'Параллельное удержание',     en: 'Parallel maintenance' },
  benefitRs3: { ru: 'Подавление помех',           en: 'Interference control' },
  benefitSw1: { ru: 'Переключение между правилами', en: 'Rule switching' },
  benefitSw2: { ru: 'Когнитивная гибкость',       en: 'Cognitive flexibility' },
  benefitSw3: { ru: 'Снижение switch cost',       en: 'Lower switch cost' },
  benefitVs1: { ru: 'Селективное внимание',       en: 'Selective attention' },
  benefitVs2: { ru: 'Сканирование сцены',          en: 'Scene scanning' },
  benefitVs3: { ru: 'Быстрая фильтрация',          en: 'Fast filtering' },
  benefitSdmt1: { ru: 'Скорость обработки',        en: 'Processing speed' },
  benefitSdmt2: { ru: 'Кодирование информации',    en: 'Information coding' },
  benefitSdmt3: { ru: 'Зрительно-моторная связь',  en: 'Visuo-motor coupling' },

  // New skills
  skillSpatial:         { ru: 'Тренируем: пространственное мышление', en: 'Training: spatial reasoning' },
  skillProcessingSpeed: { ru: 'Тренируем: скорость обработки',         en: 'Training: processing speed' },

  // Shared labels for round-4
  setSize:        { ru: 'Размер набора',           en: 'Set size' },
  duration:       { ru: 'Длительность',            en: 'Duration' },
  rememberLast:   { ru: 'Запомните',               en: 'Remember' },
  makesSense:     { ru: 'Со смыслом',              en: 'Makes sense' },
  nonsense:       { ru: 'Бессмыслица',             en: 'Nonsense' },
  recallNow:      { ru: 'Вспомните слова',         en: 'Recall words' },
  recallHint:     { ru: 'Введите последние слова через пробел в правильном порядке', en: 'Type the last words separated by spaces in the correct order' },
  recallPlaceholder: { ru: 'слово слово слово ...', en: 'word word word ...' },
  rspanTapHint:   { ru: 'Нажимайте последние слова в том порядке, в каком шли предложения', en: 'Tap the last words in the order the sentences were shown' },
  teachRspanJudge: { ru: 'Прочитайте предложение и решите, есть ли в нём смысл. Последнее слово запомните — его спросят в конце.', en: 'Read the sentence and decide whether it makes sense. Remember its last word: you will be asked for it at the end.' },
  teachRspanNonsense: { ru: 'Бессмыслица — тоже ответ: жмите «Бессмыслица», но последнее слово всё равно запомните.', en: 'Nonsense is an answer too: tap Nonsense, but still remember the last word.' },
  teachRspanRecall: { ru: 'После набора наберите последние слова в том же порядке, через пробел.', en: 'After the set, type the last words in the same order, separated by spaces.' },
  readingSpanJudge:  { ru: 'Это предложение имеет смысл?', en: 'Does this sentence make sense?' },
  visualSearchHint:  { ru: 'Найди и нажми букву Т (повёрнута случайно):', en: 'Find and tap the letter T (randomly rotated):' },
  mentalRotationHint:{ ru: 'Какой из вариантов — это та же фигура (просто повёрнутая)?', en: 'Which option is the same shape (just rotated)?' },
  taskNumber:     { ru: 'ЦИФРА', en: 'DIGIT' },
  vowel:          { ru: 'гласн.', en: 'vowel' },
  consonant:      { ru: 'согл.',  en: 'consonant' },

  // Round-5 games — names
  towerLondon: { ru: 'Башня Лондона',     en: 'Tower of London' },
  corsi:       { ru: 'Кубики Корси',       en: 'Corsi Blocks' },
  wcst:        { ru: 'WCST: правила',      en: 'WCST: Rules' },
  flanker:     { ru: 'Фланкер: стрелки',   en: 'Flanker: Arrows' },
  ospan:       { ru: 'OSpan: счёт+память', en: 'OSpan: Math+Memory' },
  simon:       { ru: 'Simon: цвет vs позиция', en: 'Simon: Color vs Position' },
  simonRule:   { ru: 'Правило',            en: 'Rule' },
  simonLeftBtn:  { ru: 'Левая',            en: 'Left' },
  simonRightBtn: { ru: 'Правая',           en: 'Right' },

  // Round-5 — descriptions
  towerLondonDesc: { ru: 'Переставьте шары за минимум ходов',         en: 'Rearrange balls in minimum moves' },
  corsiDesc:       { ru: 'Повторите последовательность блоков',       en: 'Repeat the block sequence' },
  wcstDesc:        { ru: 'Найдите скрытое правило сортировки',        en: 'Find the hidden sorting rule' },
  flankerDesc:     { ru: 'Реагируйте на центральную стрелку',         en: 'React to the central arrow' },
  ospanDesc:       { ru: 'Решайте уравнения и помните буквы',         en: 'Solve equations, remember letters' },
  simonDesc:       { ru: 'Цвет говорит куда жать, позиция сбивает',   en: 'Color tells which button; position distracts' },

  // Round-5 — intro descriptions
  towerLondonIntroDesc: {
    ru: 'Сверху — целевое расположение шаров. Снизу — текущее. Перемещайте шары между стержнями (тапнуть стержень-источник, потом стержень-цель). Стержни вмещают разное число шаров. Цель — за МИНИМУМ ходов. Тренирует планирование и торможение преждевременных действий.',
    en: 'Top: goal arrangement. Bottom: current arrangement. Move balls between pegs (tap source peg, then target peg). Pegs have different capacities. Solve in MINIMUM moves. Trains planning and inhibition of premature action.'
  },
  corsiIntroDesc: {
    ru: 'На поле — 9 блоков. Они загораются по очереди — запомните порядок. Затем повторите его, нажимая блоки в той же (или обратной) последовательности. Длина растёт пока не ошибётесь дважды. Классический тест зрительно-пространственной рабочей памяти.',
    en: 'A board with 9 blocks. They light up in sequence — memorize the order. Then reproduce it (or in reverse). Length grows until you fail twice. Classic visuospatial working memory test.'
  },
  wcstIntroDesc: {
    ru: 'Внизу — карточка. Сверху — 4 эталона. Сортируйте по СКРЫТОМУ правилу: цвет, форма или количество. Правило узнаётся только по обратной связи ✓/✗. Правило незаметно меняется после серии верных подряд — текущий порог виден в счётчике 🔥 наверху (сколько подряд из скольких нужно). ⚠️ Первый выбор после смены угадать нельзя — ошибка здесь это НОРМА: именно так ты и находишь новое правило. Классический Wisconsin Card Sort.',
    en: 'Bottom: a card. Top: 4 reference cards. Sort by a HIDDEN rule: colour, shape, or count. The rule is learned only from ✓/✗ feedback. After a run of correct answers the rule silently changes. ⚠️ The first pick after a change can\'t be guessed — an error here is NORMAL: that\'s exactly how you find the new rule. The classic Wisconsin Card Sort.'
  },
  flankerIntroDesc: {
    ru: 'В центре — стрелка ← или →. По бокам — отвлекающие фланкеры (в том же или противоположном направлении). Реагируйте только на ЦЕНТР, игнорируя бока. Измеряет способность подавлять автоматические реакции (Eriksen Flanker, 1974).',
    en: 'Center: an arrow ← or →. Sides: distractor flankers (same or opposite direction). Respond only to the CENTER, ignoring the sides. Measures ability to suppress automatic responses (Eriksen Flanker, 1974).'
  },
  ospanIntroDesc: {
    ru: 'Отвечайте «Правильно» или «Неправильно» на уравнение и запоминайте букву; в конце наберите буквы по порядку и нажмите «Проверить». Чередуйте: уравнение «верно?» → запомнить букву → уравнение → буква → ... После N итераций впишите буквы в ПРАВИЛЬНОМ ПОРЯДКЕ. Двойная нагрузка: счёт + хранение. Operation Span — золотой стандарт измерения рабочей памяти под нагрузкой.',
    en: 'Answer “Correct” or “Incorrect” to each equation and remember the letter; at the end type the letters in order and press “Check”. Alternate: equation "is it correct?" → remember a letter → equation → letter → ... After N iterations type the letters IN ORDER. Dual load: arithmetic + storage. Operation Span — the gold standard for working memory under load.'
  },
  simonIntroDesc: {
    ru: 'Цветной квадрат появляется слева или справа от центра. Жми по ЦВЕТУ, а не по месту: синий — левая кнопка, красный — правая. Когда цвет и сторона совпали, всё легко. А когда квадрат справа, а жать надо влево, рука тянется не туда — и ответ выходит медленнее. На этой разнице и проверяют, умеешь ли ты держать правило против привычки. Классическая проба Саймона.',
    en: 'A coloured square appears to the left or the right of centre. Press by COLOUR, not by place: blue is the left button, red is the right one. When colour and side agree, it is easy. When the square is on the right but the answer is on the left, your hand goes the wrong way and the answer comes out slower. That difference is the test: can you hold a rule against a habit. The classic Simon task.'
  },

  // Round-5 — benefits
  benefitTol1:   { ru: 'Планирование действий',     en: 'Action planning' },
  benefitTol2:   { ru: 'Прогнозирование',            en: 'Forecasting' },
  benefitTol3:   { ru: 'Торможение импульса',        en: 'Impulse inhibition' },
  benefitCorsi1: { ru: 'Зрительная память',          en: 'Visual memory' },
  benefitCorsi2: { ru: 'Пространственный span',      en: 'Spatial span' },
  benefitCorsi3: { ru: 'Удержание последовательности', en: 'Sequence holding' },
  benefitWcst1:  { ru: 'Когнитивная гибкость',        en: 'Cognitive flexibility' },
  benefitWcst2:  { ru: 'Поиск правил',                en: 'Rule discovery' },
  benefitWcst3:  { ru: 'Перестройка стратегии',       en: 'Strategy shifting' },
  benefitFl1:    { ru: 'Селективное внимание',        en: 'Selective attention' },
  benefitFl2:    { ru: 'Подавление помех',             en: 'Distractor suppression' },
  benefitFl3:    { ru: 'Конфликт-резолюция',           en: 'Conflict resolution' },
  benefitSi1:    { ru: 'Торможение импульса',          en: 'Impulse inhibition' },
  benefitSi2:    { ru: 'Пространственный конфликт',    en: 'Spatial conflict' },
  benefitSi3:    { ru: 'Скорость + точность',          en: 'Speed + accuracy' },
  benefitOs1:    { ru: 'Рабочая память',               en: 'Working memory' },
  benefitOs2:    { ru: 'Многозадачность',              en: 'Multitasking' },
  benefitOs3:    { ru: 'Защита от помех',              en: 'Interference protection' },

  // New skill keys
  skillPlanning: { ru: 'Тренируем: планирование', en: 'Training: planning' },

  // Shared labels
  forward:        { ru: 'Вперёд',           en: 'Forward' },
  backward:       { ru: 'Обратный',         en: 'Backward' },
  startLength:    { ru: 'Начальная длина',  en: 'Start length' },
  watchSequence:  { ru: 'Смотрите и запоминайте', en: 'Watch and remember' },
  reproduceForward:  { ru: 'Повторите в том же порядке',     en: 'Reproduce in same order' },
  reproduceBackward: { ru: 'Повторите в обратном порядке',  en: 'Reproduce in reverse order' },
  goalState:      { ru: 'Цель',              en: 'Goal' },
  currentState:   { ru: 'Сейчас',            en: 'Now' },
  towerHint:      { ru: 'Тапните стержень-источник, затем стержень-цель', en: 'Tap source peg, then target peg' },
  wcstHint:       { ru: 'К какому эталону подходит карточка? (правило скрыто)', en: 'Which reference card matches? (rule is hidden)' },
  ospanEqHint:    { ru: 'Это уравнение верно?',   en: 'Is this equation correct?' },
  ospanRememberLetter: { ru: 'Запомните букву',     en: 'Remember the letter' },
  ospanRecallHint:{ ru: 'Нажимайте буквы по порядку — пробелы не нужны', en: 'Tap the letters in order — no spaces needed' },
  ospanRecallTitle: { ru: 'Вспомните буквы', en: 'Recall the letters' },

  // Round-6 — names
  posner:          { ru: 'Познер: внимание',           en: 'Posner Cuing: Attention' },
  ant:             { ru: 'ANT: 3 сети внимания',        en: 'ANT: Attention Networks' },
  bart:            { ru: 'BART: риск-баллон',           en: 'BART: Risk Balloon' },
  iowa:            { ru: 'Iowa: 4 колоды',              en: 'Iowa: 4 Decks' },
  stroopEmotional: { ru: 'Эмоциональный Stroop',         en: 'Emotional Stroop' },
  spatialSpan:     { ru: 'Пространственный ряд (обратный)', en: 'Spatial Span (Backward)' },

  // Round-6 — descriptions
  posnerDesc:          { ru: 'Реагируйте на мишень, cue может обмануть',    en: 'React to target; cue may mislead' },
  antDesc:             { ru: '3 механизма внимания в одном тесте',          en: '3 attention networks in one test' },
  bartDesc:            { ru: 'Надувайте шар или забирайте деньги',           en: 'Pump balloon or cash out' },
  iowaDesc:            { ru: 'Учитесь избегать невыгодных колод',            en: 'Learn to avoid disadvantageous decks' },
  stroopEmotionalDesc: { ru: 'Цвет шрифта vs значение слова',                 en: 'Font color vs word meaning' },
  spatialSpanDesc:     { ru: 'Повторите последовательность в обратном порядке', en: 'Reproduce sequence in reverse' },

  // Round-6 — intro descriptions
  posnerIntroDesc: {
    ru: 'В центре — точка, смотри на неё. Сбоку мигает подсказка: чаще она права, но иногда обманывает, а иногда не указывает никуда. Потом появляется мишень — жми ту сторону, где она возникла. Когда подсказка обманула, ответ выходит заметно медленнее. Игра как раз и смотрит, сколько времени экономит верная подсказка и сколько отнимает ложная. Проба Познера, 1980.',
    en: 'A dot in the centre — keep your eyes on it. A cue flashes to one side: usually it is right, sometimes it misleads you, sometimes it points nowhere. Then the target appears — press the side it showed up on. When the cue misled you, the answer comes out noticeably slower. That is what the game measures: how much time a true cue saves and a false one costs. The Posner cueing task, 1980.'
  },
  antIntroDesc: {
    ru: 'Смотри в центр. Сперва мигает подсказка — где-то сбоку, в центре, сразу в двух местах или её нет вовсе. Потом появляется ряд стрелок: жми в ту сторону, куда смотрит СРЕДНЯЯ. Соседние часто смотрят иначе и сбивают — их надо не замечать. Игра ловит три разные вещи сразу: успел ли ты собраться по сигналу, помогла ли подсказка найти место, и насколько мешают соседи. Тест Фана–Познера, 2002.',
    en: 'Look at the centre. First a cue flashes — to one side, in the middle, in two places at once, or not at all. Then a row of arrows appears: press the way the MIDDLE one points. The neighbours often point elsewhere and throw you off — ignore them. The game catches three separate things at once: whether the cue got you ready, whether it helped you find the place, and how much the neighbours interfere. The Fan–Posner test, 2002.'
  },
  bartIntroDesc: {
    ru: 'Шар надувается кнопкой: каждое нажатие кладёт монету в копилку, но копилка пока не твоя. Нажми «Забрать» — и деньги уходят в банк. Только шар может лопнуть, и предел у каждого свой, заранее его не видно. Лопнул — копилка обнуляется, банк остаётся. Вся игра про то, где остановиться: осторожничаешь — заработаешь мало, жадничаешь — потеряешь набранное.',
    en: 'Each press pumps the balloon and puts a coin in the pot, but the pot is not yours yet. Press "Collect" and the money goes to the bank. The balloon can burst, and every balloon has its own limit, which you cannot see in advance. If it bursts, the pot is gone; the bank stays. The whole game is about where to stop: play it too safe and you earn little, push too far and you lose what you gathered.'
  },
  iowaIntroDesc: {
    ru: 'Перед тобой четыре колоды. Каждая карта приносит выигрыш, а иногда вместе с ним и потерю. Две колоды выглядят щедрее, но изредка бьют так, что съедают весь заработок; две другие дают поменьше, зато на длинной дистанции остаются в плюсе. Какая какая — не сказано, это выясняется только по ходу, по собственным потерям. Задача простая: закончить партию в плюсе. Карточная проба Айовы.',
    en: 'Four decks in front of you. Every card brings a win, and sometimes a loss along with it. Two decks look more generous but occasionally hit hard enough to eat everything you earned; the other two give less and stay ahead over the long run. Which is which is not stated — you find out as you go, from your own losses. The goal is simple: finish the round in the black. The Iowa Gambling Task.'
  },
  stroopEmotionalIntroDesc: {
    ru: 'Называй ЦВЕТ, которым написано слово, а само слово не читай. Слова здесь разные: тревожные, приятные и обычные. На тревожных рука сама замедляется, хотя смысл слова к заданию не относится вовсе, — именно эту невольную задержку игра и ловит. Эмоциональный вариант пробы Струпа.',
    en: 'Name the COLOUR the word is printed in, and do not read the word itself. The words come in three kinds: alarming, pleasant and plain. On the alarming ones your hand slows down by itself, even though the meaning has nothing to do with the task — and that involuntary delay is exactly what the game catches. The emotional version of the Stroop task.'
  },
  spatialSpanIntroDesc: {
    ru: 'Клетки загораются по одной — запомни порядок. Потом нажми их в обратном порядке: сначала ту, что загорелась последней. С каждым успехом ряд длиннее.\n\nCANTAB-стиль: сетка квадратов вспыхивает в случайном порядке. Повторите последовательность В ОБРАТНОМ порядке. Длина растёт пока не ошибётесь дважды на одной длине. Backward вариант — более чистый тест visuospatial working memory чем forward (требует ментальной перестановки).',
    en: 'Squares light up one by one: remember the order. Then tap them in reverse, starting with the one that lit up last. Each success makes the sequence longer.\n\nCANTAB-style: a grid where squares light up in random order. Reproduce the sequence IN REVERSE. Length grows until you fail twice at the same length. Backward variant — purer test of visuospatial working memory than forward (requires mental rearrangement).'
  },

  // Round-6 — benefits
  benefitPosner1: { ru: 'Пространственное внимание', en: 'Spatial attention' },
  benefitPosner2: { ru: 'Переключиться, когда подсказка обманула', en: 'Switching over when the cue misled you' },
  benefitPosner3: { ru: 'Скорость реакции',           en: 'Reaction speed' },
  benefitAnt1:    { ru: 'Собраться по сигналу',       en: 'Getting ready on a signal' },
  benefitAnt2:    { ru: 'Найти место по подсказке',   en: 'Finding the place from a cue' },
  benefitAnt3:    { ru: 'Не поддаться помехе',        en: 'Not giving in to a distractor' },
  benefitBart1:   { ru: 'Принятие решений в риске',   en: 'Risk decision-making' },
  benefitBart2:   { ru: 'Калибровка вероятностей',    en: 'Probability calibration' },
  benefitBart3:   { ru: 'Импульс vs осторожность',    en: 'Impulse vs caution' },
  benefitIgt1:    { ru: 'Аффективное обучение',       en: 'Affective learning' },
  benefitIgt2:    { ru: 'Долгосрочная стратегия',     en: 'Long-term strategy' },
  benefitIgt3:    { ru: 'Соматические маркеры',       en: 'Somatic markers' },
  benefitStroop2_1: { ru: 'Подавление эмоций',         en: 'Emotion suppression' },
  benefitStroop2_2: { ru: 'Внимание цепляется за тревожные слова',          en: 'Attention catches on alarming words' },
  benefitStroop2_3: { ru: 'Контроль реакции',          en: 'Response control' },
  benefitSs1:     { ru: 'Зрительно-простр. память',   en: 'Visuospatial memory' },
  benefitSs2:     { ru: 'Ментальная перестановка',    en: 'Mental rearrangement' },
  benefitSs3:     { ru: 'Span backward',               en: 'Backward span' },

  // ─── Group games (merged cards): Inhibition + AttentionConflict + Span ──
  // Inhibition (Go/No-Go + Stop-Signal + Mixed)
  inhibition:        { ru: 'Торможение',                          en: 'Inhibition' },
  inhibitionDesc:    { ru: 'Go/No-Go и Стоп-сигнал в одной игре',  en: 'Go/No-Go and Stop-Signal in one game' },
  inhibitionIntroDesc: {
    ru: 'Два разных торможения в одной игре. «Запрет» — решить НЕ нажимать, пока рука не пошла. «Отмена начатого» — остановить уже начавшееся нажатие по внезапному сигналу; это труднее, и промахи здесь нормальны. «Микс» чередует оба, и переключаться между ними тяжелее, чем делать каждое по отдельности. Результат по каждому режиму считается отдельно, поэтому прежние партии не путаются с новыми.',
    en: 'Two different kinds of stopping in one game. "Hold back" — decide NOT to press before your hand moves. "Cancel" — stop a press you have already started, on a sudden signal; this is harder, and misses here are normal. "Mix" alternates the two, and switching between them is harder than doing either alone. Each mode is scored separately, so earlier rounds do not get mixed up with new ones.'
  },
  inhibitionModeLabel: { ru: 'Парадигма',  en: 'Paradigm' },
  inhibitionGngHint:   { ru: 'Зелёный круг = жми. Красный = НЕ жми. Решение ДО движения.', en: 'Green = press. Red = DON\'T press. Decide before moving.' },
  inhibitionSsHint:    { ru: 'Жми GO быстро. Если появится ✋ — отмени уже начатое.', en: 'Tap GO fast. If ✋ appears — cancel the initiated motion.' },
  inhibitionMixedHint: { ru: 'Чередование Go/No-Go и Стоп-сигнала — тренировка переключения между типами торможения.', en: 'Alternates Go/No-Go and Stop-Signal — trains switching between inhibition types.' },
  mixedMode:           { ru: 'Микс',  en: 'Mixed' },
  benefitInhibition1:  { ru: 'Подавление импульса',     en: 'Impulse suppression' },
  benefitInhibition2:  { ru: 'Скорость остановки',      en: 'Stopping speed' },
  benefitInhibition3:  { ru: 'Контроль ошибок',         en: 'Error control' },

  // Attention Conflict (Stroop + Stroop-emotional + Flanker)
  attentionConflict:        { ru: 'Конфликт внимания',                en: 'Attention Conflict' },
  attentionConflictDesc:    { ru: 'Подавление автоматического конфликтующего ответа', en: 'Suppress automatic conflicting response' },
  attentionConflictPickMode:{ ru: 'Выбери парадигму',  en: 'Choose paradigm' },

  /**
   * НАБОРЫ (`src/constants/gameSuites.ts`) — несколько парадигм под одной
   * карточкой, режим выбирается плашками внутри. Подписи режимов называют НЕ
   * игру, а спор: человек выбирает не «фланкер», а «что мешает — бока».
   */
  suiteStroop:        { ru: 'Струп',                     en: 'Stroop' },
  suiteStroopDesc:    { ru: 'Цвет спорит со смыслом: чернила против слова и против эмоции', en: 'Colour argues with meaning: ink vs word, ink vs emotion' },
  suiteArrows:        { ru: 'Стрелки',                   en: 'Arrows' },
  suiteArrowsDesc:    { ru: 'Одна стрелка и две кнопки: мешают бока, позиция, число вариантов или подсказка', en: 'One arrow, two buttons: flankers, position, number of choices or a cue' },
  suiteStream:        { ru: 'Долгий поток',              en: 'Long stream' },
  suitePositions:     { ru: 'Позиции',                   en: 'Positions' },

  /** Сортировка жидкостей — игра в хабе «Башни», заведена 05.09.2026. */
  /**
   * ⚠️ КОРОТКОЕ ИМЯ. «Пробирки: переливание» не помещалось в шапку партии: её
   * правый край занят мини-питомцем и кнопкой правил, и на 403 px заголовок
   * обрезался на «Пробирки: переливан». Подробность ушла в описание.
   */
  waterSort:            { ru: 'Пробирки',                en: 'Test Tubes' },
  waterSortDesc:        { ru: 'Слей цвета так, чтобы в каждой пробирке остался один', en: 'Pour the colours until each tube holds just one' },
  waterSortIntroDesc:   { ru: 'Нажми пробирку, чтобы поднять верхний столбик, и вторую — чтобы вылить. Лить можно только на свой цвет или в пустую пробирку, и только пока есть место. Уровень взят, когда каждая пробирка пуста или полна одним цветом. Заранее считай, куда денется цвет, который сейчас мешает: свободных пробирок всего две.', en: 'Tap a tube to lift its top run, tap another to pour. You may only pour onto the same colour or into an empty tube, and only while there is room. The level is done when every tube is empty or full of one colour. Think ahead about where the colour in your way will go: there are only two free tubes.' },
  waterSortLvlParams:   { ru: '{c} цветов · по {h} порций · {e} свободные пробирки', en: '{c} colours · {h} portions each · {e} free tubes' },
  waterSortStuck:       { ru: 'Ходов больше нет — отмени или начни уровень заново', en: 'No moves left — undo or restart the level' },
  waterSortHint:        { ru: "Нажми пробирку, потом вторую — верхний столбик перельётся", en: "Tap one tube, then another — the top run pours across" },
  waterSortEmptyVessel:   { ru: "Пустая пробирка", en: "Empty tube" },
  ballSortIntroDesc: { ru: "Нажми трубку, чтобы поднять верхние шарики одного цвета, и вторую — чтобы перекатить их туда. Катить можно только на свой цвет или в пустую трубку, и только пока есть место. Уровень взят, когда каждая трубка пуста или полна одним цветом. Заранее считай, куда денется цвет, который сейчас мешает: свободных трубок всего две.", en: "Tap a tube to lift its top run of one colour, tap another to roll them across. You may only roll onto the same colour or into an empty tube, and only while there is room. The level is done when every tube is empty or full of one colour. Think ahead about where the colour in your way will go: there are only two free tubes." },
  ballSortLvlParams: { ru: "{c} цветов · по {h} шариков · {e} свободные трубки", en: "{c} colours · {h} balls each · {e} free tubes" },
  ballSortHint: { ru: "Нажми трубку, потом вторую — верхние шарики перекатятся", en: "Tap one tube, then another — the top balls roll across" },
  ballSortEmptyVessel: { ru: "Пустая трубка", en: "Empty tube" },
  nutSortIntroDesc: { ru: "Нажми стержень, чтобы снять верхние гайки одного цвета, и второй — чтобы накрутить их туда. Накручивать можно только на свой цвет или на пустой стержень, и только пока есть место. Уровень взят, когда каждый стержень пуст или занят одним цветом. Заранее считай, куда денется цвет, который сейчас мешает: свободных стержней всего два.", en: "Tap a bolt to lift its top run of one colour, tap another to screw them on. You may only add onto the same colour or onto an empty bolt, and only while there is room. The level is done when every bolt is empty or holds one colour. Think ahead about where the colour in your way will go: there are only two free bolts." },
  nutSortLvlParams: { ru: "{c} цветов · по {h} гаек · {e} свободные стержни", en: "{c} colours · {h} nuts each · {e} free bolts" },
  nutSortHint: { ru: "Нажми стержень, потом второй — верхние гайки перекрутятся", en: "Tap one bolt, then another — the top nuts screw across" },
  nutSortEmptyVessel: { ru: "Пустой стержень", en: "Empty bolt" },
  sortRefuseFull: { ru: "Там уже полно", en: "No room there" },
  sortRefuseColour: { ru: "Сверху другой цвет — сюда нельзя", en: "A different colour is on top — not here" },
  sortRefusePointless: { ru: "Так ничего не изменится", en: "That would change nothing" },
  sortRefuseLocked: { ru: "Этот ещё закрыт", en: "This one is still locked" },
  waterSortBenefitPlan: { ru: 'Считать наперёд: ход, освобождающий место сейчас, может закрыть выход потом', en: 'Planning ahead: a move that frees a slot now can block the way out later' },
  waterSortBenefitHold: { ru: 'Держать в уме, какие цвета где спрятаны под верхним слоем', en: 'Holding in mind which colours are hidden under the top layer' },
  waterSortBenefitPatience: { ru: 'Терпение: тупик здесь дешевле предотвратить, чем разобрать', en: 'Patience: a dead end is cheaper to avoid than to unpick' },
  suitePositionsDesc: { ru: 'Запомнить, ГДЕ загорелось: узор целиком, цепочка блоков, цепочка наоборот', en: 'Remember WHERE it lit: a whole pattern, a chain of blocks, a chain in reverse' },
  /**
   * ⚠️ «Матрица» — четвёртый заход, три предыдущих отбила проба
   * suite-labels-dont-shadow-settings, и каждый раз по делу:
   *   «Сетка»  — лежит внутри своей же настройки «Размер сетки»
   *   «Клетки» — внутри подсказок партии «Запомните клетки!»
   *   «Узор»   — внутри СОБСТВЕННОГО переключателя игры «Static (pattern)»
   * Последнее и есть случай Струпа: у матрицы памяти уже есть свой выбор режима
   * (узор разом / по одной клетке), и плашка набора не смеет его повторять.
   */
  suiteModeGrid:      { ru: 'Матрица',                   en: 'Matrix' },
  suiteModeCorsi:     { ru: 'Блоки Корси',               en: 'Corsi blocks' },
  suiteModeBackward:  { ru: 'Наоборот',                  en: 'Backward' },
  // Набор «Собери сумму» — решение Дениса 13.11.2026: «Считалка: счёт» и «Числовые пары: счёт» — одна игра, режимы внутри.
  suiteSum:           { ru: 'Собери сумму',              en: 'Make the sum' },
  suiteSumDesc:       { ru: 'Набрать цель из чисел на поле: на скорость по сетке, составом числа из фишек или вперемешку', en: 'Build the target from the numbers on the board: a timed grid, a number composition from chips, or both mixed' },
  suiteModeSpeed:     { ru: 'На скорость',               en: 'Speed' },
  suiteModeComposition: { ru: 'Состав числа',            en: 'Composition' },
  suiteModeMixed:     { ru: 'Вперемешку',                en: 'Mixed up' },
  sumRuleSpeedSub:    { ru: 'Тапай или веди пальцем: набери сумму, пока не вышло время', en: 'Tap or swipe the numbers: reach the target before time runs out' },
  sumRuleCompSub:     { ru: 'Собери цель из фишек и нажми «Проверить»', en: 'Build the target from the chips, then press Check' },
  sumMixedRuleChanges: { ru: 'Правило раунда может смениться', en: 'The rule may change each round' },
  suiteStreamDesc:    { ru: 'Поток проб без пауз: держать редкую цель и держать правило, которое меняется', en: 'A stream with no breaks: hold a rare target, hold a rule that keeps changing' },
  suiteModeEmotion:   { ru: 'Эмоциональный',             en: 'Emotional' },
  suiteModeFlanker:   { ru: 'Бока',                      en: 'Flankers' },
  // Наборы «Торможение» и «Решения» — 12.09.2026, расформирование развилок
  // `inhibition-hub` и `risk-hub` (задачи 80eb49c9 и 4dce5eb9).
  suiteInhibition:     { ru: 'Стоп и запрет',                en: 'Stop and hold' },
  suiteInhibitionDesc: { ru: 'Не нажать на запрет и отменить уже начатое движение', en: "Don't press the forbidden one, and cancel a move already started" },
  suiteModeAllInOne:   { ru: 'Всё вместе',                   en: 'All in one' },
  suiteModeGoNoGo:     { ru: 'Запрет',                       en: 'Forbidden one' },
  suiteModeStopSignal: { ru: 'Отмена начатого',              en: 'Cancel a started move' },
  suiteDecisions:      { ru: 'Решения',                      en: 'Decisions' },
  suiteDecisionsDesc:  { ru: 'Правило не объявляют — его приходится вывести из выигрышей и потерь', en: 'Nobody states the rule — you infer it from wins and losses' },
  suiteModeReversal:   { ru: 'Правило меняется',             en: 'Rule flips' },
  suiteModeDecks:      { ru: 'Четыре колоды',                en: 'Four decks' },
  suiteModeBalloon:    { ru: 'Надувай шар',                  en: 'Pump the balloon' },
  suiteModeSimon:     { ru: 'Позиция',                   en: 'Position' },
  suiteModeChoice:    { ru: 'Выбор',                     en: 'Choice' },
  suiteModeAnt:       { ru: 'Подсказка',                 en: 'Cue' },
  suiteGameLabel:     { ru: 'Игра',                      en: 'Game' },
  suiteModeVigilance: { ru: 'Редкая цель',               en: 'Rare target' },
  suiteModeSwitch:    { ru: 'Смена правил',              en: 'Rule switch' },
  /**
   * ⚠️ БЕЗ ЧИСЛА РЕЖИМОВ. Стояло «Все три» — с тех пор парадигм стало десять, и
   * подпись полгода врала на экране. Счёт в тексте устаревает молча при каждом
   * добавлении и каждом переезде в соседний хаб; формулировка без числа — нет.
   */
  attentionConflictFootnote:{
    ru: 'Раздел про одно: держать правило, когда всё вокруг толкает ответить иначе. Помеха бывает разной — спорящий признак, запрет на готовое движение, невыгодная привычка, — и каждая парадигма хранит свой замер отдельно.',
    en: 'One theme here: holding a rule while everything pushes you to answer otherwise. The interference comes in different shapes — a conflicting feature, a forbidden ready move, a habit that costs you — and each paradigm keeps its own measure.'
  },

  // Span group (Digit Span + Corsi + Spatial Span)
  spanGroup:        { ru: 'Объём памяти',                              en: 'Memory Span' },
  spanGroupDesc:    { ru: 'Цифры или пространство, прямой или обратный', en: 'Digits or space, forward or backward' },
  spanPickModality: { ru: 'Выбери модальность', en: 'Choose modality' },
  spanFootnote: {
    ru: 'Wechsler / Corsi paradigm. Биомаркер max_span сохраняется отдельно для каждой модальности — можно сравнивать вербальную и пространственную WM на одном экране Statistics.',
    en: 'Wechsler / Corsi paradigm. Biomarker max_span saved separately per modality — verbal vs spatial WM comparable on one Statistics screen.'
  },

  // Round-6 — new skill
  skillRisk:      { ru: 'Тренируем: оценка риска',     en: 'Training: risk assessment' },

  // Shared

  /**
   * СТРОКА «ЧТО ДЕЛАТЬ» ВО ВРЕМЯ ПАРТИИ (аудит 19.08.2026, п. 37).
   *
   * Правило игры жило только в справке «?», а в справку посреди раунда никто не
   * ходит — там счёт идёт на секунды. В 47 играх такая строка была, в этих —
   * нет, и человек догадывался о правиле по последствиям.
   *
   * `hint_center_arrow` НАМЕРЕННО ОБЩИЙ для ANT и «Фланкера»: правило про
   * центральную стрелку у них дословно одно. Отдельные antHint/flankerHint были
   * бы ровно тем дублем, который схлопывали 19.08 (см. dictionary-duplicates).
   */
  hint_center_arrow: { ru: 'Отвечай по ЦЕНТРАЛЬНОЙ стрелке — боковые сбивают', en: 'Answer by the CENTRE arrow — the side ones mislead' },
  choiceRtHint:     { ru: 'Появилась стрелка — жми кнопку той же стороны',      en: 'When an arrow appears, press the button on the same side' },
  counterHint:      { ru: 'Тапай или веди пальцем по числам, пока не наберётся нужная сумма', en: 'Tap or swipe across the numbers until they add up to the target' },
  picturePairsHint: { ru: 'Открывай по две карточки и запоминай, где что',      en: 'Flip two cards at a time and remember what is where' },
  schulteHint:      { ru: 'Тапай числа по порядку — какое искать, написано сверху', en: 'Tap the numbers in order — the one to find is shown above' },
  sdmtHint:         { ru: 'Смотри на ключ сверху: под каждым знаком своя цифра', en: 'Use the key above: every symbol has its own digit' },
  vocabSrsHint:     { ru: 'Выбери перевод показанного слова',                   en: 'Pick the translation of the word above' },

  posnerHint:     { ru: 'Где появилась мишень? Не доверяйте подсказке слепо', en: 'Where did target appear? Don\'t trust cue blindly' },
  bartHint:       { ru: 'Pump надувает (+1¢) · Cash забирает в банк',         en: 'Pump inflates (+1¢) · Cash banks it' },
  bartPopped:     { ru: '💥 Шар лопнул — деньги потеряны',                  en: '💥 Burst — money lost' },
  bartCashed:     { ru: '✓ Деньги в банке',                                  en: '✓ Cashed in' },
  bartPump:       { ru: 'Pump',                                              en: 'Pump' },
  bartCash:       { ru: 'Cash',                                              en: 'Cash' },
  balloonsCount:  { ru: 'Шаров',                                             en: 'Balloons' },
  iowaHint:       { ru: 'Выберите колоду · Учитесь какие выгодные',          en: 'Pick a deck · Learn which are good' },
  stroop2Hint:    { ru: 'Жмите ЦВЕТ ШРИФТА · игнорируйте значение слова',    en: 'Tap FONT COLOR · ignore word meaning' },
  color_red:      { ru: 'Красный', en: 'Red' },
  color_green:    { ru: 'Зелёный', en: 'Green' },
  color_blue:     { ru: 'Синий',   en: 'Blue' },
  color_yellow:   { ru: 'Жёлтый',  en: 'Yellow' },

  // Round 7 — CPT
  cpt:            { ru: 'CPT: устойчивое внимание', en: 'CPT: Sustained Attention' },
  cptDesc:        { ru: 'Жми на X. На высоких уровнях — только если перед X была A', en: 'Tap X. On higher levels — only when X follows A' },
  cptIntroDesc: {
    ru: 'Примерно раз в секунду появляется буква. На первых уровнях жми на каждую X. Дальше правило строже: жать надо только на ту X, перед которой была A, — остальные пропускать. Темп растёт, и подмешиваются буквы, похожие на X. Партия всегда около 90 секунд: труднее становится само задание, а не время. Самое трудное здесь — не начало, а конец: внимание к последним минутам садится у всех, и игра смотрит именно на это.',
    en: 'About once a second a letter appears. On the first levels, press every X. Later the rule gets stricter: press only the X that had an A before it, and let the rest go. The pace picks up and letters that look like X get mixed in. A round always runs about 90 seconds: it is the task that gets harder, not the clock. The hard part is not the start but the end — attention sags in the last minutes for everyone, and that is exactly what the game is watching.'
  },
  cptStrenuous:   { ru: 'Игра на концентрацию — лучше в спокойной обстановке', en: 'A concentration task — best in a calm setting' },
  cptHint:        { ru: 'Жми на X (на AX-уровнях — только если перед X была A)', en: 'Tap X (on AX levels — only if X followed an A)' },

  benefitCpt1:    { ru: 'Устойчивое внимание (vigilance)',  en: 'Sustained attention (vigilance)' },
  benefitCpt2:    { ru: 'Контроль импульса (X = stop)',      en: 'Impulse control (X = stop)' },
  benefitCpt3:    { ru: 'Ровность реакции — насколько она не скачет',      en: 'Steadiness of reaction — how little it jumps' },

  skillSustainedAttention: { ru: 'Тренируем: устойчивое внимание', en: 'Training: sustained attention' },

  // Round 7 — PRL
  prl:            { ru: 'PRL: смена правил',           en: 'PRL: Reversal Learning' },
  prlDesc:        { ru: 'Один из 2 цветов даёт +10. Когда правило поменяется — переключись', en: 'One of 2 colors pays +10. When rule reverses — switch' },
  prlIntroDesc: {
    ru: 'Перед тобой два круга. Один чаще приносит деньги, другой чаще пустой — какой именно, заранее не сказано, это выясняется по ходу. Угадывать не нужно: смотри, что приносит, и держись этого. Главное — иногда круги молча меняются местами, и хороший становится плохим. Предупреждения не будет: понять это можно только по тому, что удачный выбор вдруг перестал работать. Две-три осечки подряд после хорошей серии — верный знак, что пора пробовать другой круг. Игра смотрит не на везение, а на то, быстро ли ты замечаешь перемену и не упрямишься ли со старым выбором. Классическая проба на переучивание, Cools 2002.',
    en: 'Two circles. One pays more often, the other is mostly empty — which is which is not stated, you work it out as you go. No guessing is needed: watch what pays and stay with it. The catch is that the circles quietly swap round now and then, and the good one becomes the bad one. There is no warning: the only sign is that a choice that was working suddenly stops. Two or three misses in a row after a good run mean it is time to try the other circle. The game is not watching your luck but how quickly you notice the change, and whether you keep stubbornly to the old choice. The classic reversal-learning task, Cools 2002.'
  },
  prlHint:        { ru: 'Выбирай круг. Правило может меняться — следи за фидбеком', en: 'Pick a circle. Rule may change — watch feedback' },
  prlNote:        { ru: 'Главное правило: после нескольких правильных подряд правила меняются. Не упрямься со старым выбором.', en: 'Key rule: after several correct in a row, rules swap. Don\'t persist with old choice.' },
  benefitPrl1:    { ru: 'Обучение по обратной связи', en: 'Learning from feedback' },
  benefitPrl2:    { ru: 'Гибкость к смене правил',            en: 'Flexibility to rule changes' },
  benefitPrl3:    { ru: 'Финансовые решения (Iowa+BART+PRL)',  en: 'Financial decisions (Iowa+BART+PRL)' },

  // Round 7 — C2 Phonemic Fluency
  phonemic:        { ru: 'Беглость речи (COWAT)',           en: 'Phonemic Fluency (COWAT)' },
  phonemicDesc:    { ru: 'Назови максимум слов на букву за 60с', en: 'Name max words on a letter in 60s' },
  phonemicScriptFallback: { ru: 'Задание идёт на латинице: беглость «на букву» в вашей письменности ставится иначе. Называйте слова латиницей.', en: 'The task runs in the Latin alphabet: letter-based fluency works differently in your script. Type words in Latin letters.' },
  phonemicIntroDesc: {
    ru: 'Вспомни как можно больше слов на показанную букву, пока идёт время. Напечатай слово и нажми Enter. Имена собственные и повторы не засчитываются.\n\nCOWAT (Controlled Oral Word Association Test) — классический тест беглости речи. За 60 сек называй максимум слов, начинающихся с заданной буквы. Запрещены имена собственные и повторы. Биомаркеры: word_count, mean_inter_word_sec (время между словами — выше = труднее доступ к лексикону), first_half vs second_half (выносливость). Прямая мера лексической доступности под временным давлением — критично для публичных выступлений и переговоров.',
    en: 'Recall as many words as you can that start with the letter shown before time runs out. Type a word and press Enter. Proper names and repeats do not count.\n\nCOWAT (Controlled Oral Word Association Test) — classic verbal fluency test. In 60s name max words starting with a given letter. No proper names, no repetitions. Biomarkers: word_count, mean_inter_word_sec (time between words — higher = harder lexical access), first_half vs second_half (endurance). Direct measure of lexical access under time pressure — critical for public speaking and negotiations.'
  },
  phonemicAutoPick:{ ru: 'Случайная буква', en: 'Random letter' },
  phonemicRules:   { ru: 'Правила: только нарицательные, длина ≥ 2, без повторов',
                    en: 'Rules: common nouns only, length ≥ 2, no repetitions' },
  voiceSilent:     { ru: 'Запись получилась немой — микрофон не отдал звук. Проверьте разрешение для приложения и запишите ещё раз, иначе мы услышим тишину.', en: 'The recording came out silent — the microphone gave no sound. Check the app’s permission and record again, otherwise we will just hear silence.' },
  voicePlay:       { ru: 'Прослушать запись', en: 'Play the recording' },
  voiceCheckHint:  { ru: 'Послушайте себя перед отправкой: бывает, что микрофон пишет шум вместо голоса.', en: 'Listen to yourself before sending: sometimes the microphone records noise instead of your voice.' },
  // Живой уровень во время записи: до v1.209 тишина и речь выглядели одинаково —
  // бегущие секунды и красный кружок. 13 голосовых из 16 с одного устройства уехали
  // немыми, и человек узнавал об этом никогда.
  voiceLevelLabel:   { ru: 'Уровень микрофона', en: 'Microphone level' },
  voiceLevelHearing: { ru: 'Слышим вас', en: 'We can hear you' },
  voiceLevelSilence: { ru: 'Тишина — микрофон не отдаёт звук', en: 'Silence — the microphone is giving no sound' },
  voiceCeilingReached: { ru: 'Запись остановилась сама — дошла до потолка длины. Отправьте как есть или запишите ещё одну.', en: 'The recording stopped on its own — it hit the length limit. Send it as is or record another one.' },
  // Развилка вместо молчаливой отправки немой записи. Запрета нет: могли говорить
  // шёпотом или в шумном месте — порог отличает тишину от звука, но не голос от шума.
  voiceStaleWebView: { ru: "Похоже, на этом устройстве устарел системный WebView (Chrome {v}) — из-за этого запись выходит немой, хотя доступ к микрофону выдан. Обновите приложение «Android System WebView» в Google Play и запишите ещё раз.", en: "This device seems to run an outdated system WebView (Chrome {v}) — recordings come out silent even though microphone access is granted. Update the “Android System WebView” app in Google Play and record again." },
  voiceSilentTitle:  { ru: 'Мы вас не слышим', en: 'We cannot hear you' },
  voiceSendAnyway:   { ru: 'Всё равно отправить', en: 'Send anyway' },
  feedbackShortTitle: { ru: "Это всё?", en: "Is that all?" },
  feedbackShortBody: { ru: "Похоже, диктовка не дописала — в сообщении одно-два слова. Допишите или отправьте как есть.", en: "It looks like dictation stopped early — the message is one or two words. Add to it, or send as is." },
  feedbackShortEdit: { ru: "Дописать", en: "Add more" },
  voiceWriteInstead: { ru: 'Напишу текстом', en: 'I’ll type it instead' },
  phonemicHint:    { ru: 'Слова на букву "{L}". Жми Enter после каждого', en: 'Words starting with "{L}". Press Enter after each' },
  phonemicPlaceholder: { ru: '{L}...', en: '{L}...' },
  phonemicAdd:     { ru: 'добавить', en: 'add' },
  benefitFlu1:     { ru: 'Беглость речи',          en: 'Verbal fluency' },
  benefitFlu2:     { ru: 'Лексический доступ',     en: 'Lexical access' },
  benefitFlu3:     { ru: 'Публичные выступления',  en: 'Public speaking' },

  // Round 7 — C4 Story Recall
  story:           { ru: 'Story Recall: память на детали', en: 'Story Recall: detail memory' },
  storyDesc:       { ru: 'Прочитай рассказ → восстанови сейчас и через 90с',
                    en: 'Read a story → recall now and after 90s' },
  storyIntroDesc: {
    ru: 'Прочитай рассказ и запомни детали: имена, числа, места, действия. Потом реши несколько примеров и напиши всё, что помнишь. После второй паузы с примерами напиши ещё раз.\n\nLogical Memory subtest (Wechsler Memory Scale) — классическая проба эпизодической памяти. Читаешь короткий рассказ (~30 сек), затем дистрактор-задачи (арифметика 30 сек) — immediate recall (восстанови всё что помнишь). Затем дистрактор 90 сек — delayed recall. Биомаркеры: immediate_recall_pct (% ключевых деталей), delayed_recall_pct, retention_rate (delayed/immediate; ≥0.85 = норма). Critical для бизнеса: помнишь ли детали встречи через 1.5 мин дистрактора.',
    en: 'Read the story and remember the details: names, numbers, places, actions. Then solve a few sums and write down everything you remember. After a second round of sums, write it down once more.\n\nLogical Memory subtest (Wechsler Memory Scale) — classic episodic memory test. Read a short story (~30 sec), then distractor (arithmetic 30 sec) — immediate recall (write what you remember). Then distractor 90 sec — delayed recall. Biomarkers: immediate_recall_pct, delayed_recall_pct, retention_rate (delayed/immediate; ≥0.85 = normal). Critical for business: do you remember meeting details after 1.5 min of distraction.'
  },
  storyInfo:       { ru: 'Структура теста', en: 'Test structure' },
  storyInfoBody:   { ru: 'Read 30s → Math distractor 30s → Recall 1 → Math distractor 90s → Recall 2',
                    en: 'Read 30s → Math distractor 30s → Recall 1 → Math distractor 90s → Recall 2' },
  storyReadPhase:  { ru: 'ЧИТАЙ И ЗАПОМИНАЙ', en: 'READ AND MEMORIZE' },
  storyReadHint:   { ru: 'Запоминай детали — потом восстановишь', en: 'Remember details — you will recall them' },
  storyDistractor1:{ ru: 'отвлечение 1', en: 'distractor 1' },
  storyDistractor2:{ ru: 'отвлечение 2', en: 'distractor 2' },
  storyDistractorHint: { ru: 'Решай задачи. Это пауза перед recall.', en: 'Solve math. This is the pause before recall.' },
  storyImmediate:  { ru: 'IMMEDIATE RECALL', en: 'IMMEDIATE RECALL' },
  storyDelayed:    { ru: 'DELAYED RECALL', en: 'DELAYED RECALL' },
  storyRecallHint: { ru: 'Напиши всё что помнишь из рассказа', en: 'Write everything you remember from the story' },
  storyRecallPlaceholder: { ru: 'имена, числа, места, действия...', en: 'names, numbers, places, actions...' },
  storyDone:       { ru: 'Готово', en: 'Done' },
  // Отчёт 3c7b98c5 (26.09.2026): у чтения не было ни кнопки перехода, ни слова о том, что он случится сам.
  storyReadDone:   { ru: 'Запомнил — дальше', en: 'Got it — next' },
  storyReadAuto:   { ru: 'Дальше само через {n} с', en: 'Moves on by itself in {n} s' },
  storyReadyRecall: { ru: 'Готов к пересказу', en: 'Ready to recall' },
  benefitStory1:   { ru: 'Эпизодическая память',     en: 'Episodic memory' },
  benefitStory2:   { ru: 'Удержание под отвлечением', en: 'Retention under distraction' },
  benefitStory3:   { ru: 'Бизнес-встречи / детали',   en: 'Business meetings / details' },

  // Round 7 — C5 RMET
  rmet:            { ru: 'Прочти эмоцию',   en: 'Read the emotion' },
  rmetDesc:        { ru: 'Угадай, что человек чувствует', en: 'Guess what the person feels' },
  rmetIntroDesc: {
    ru: 'Посмотри на глаза и прочитай короткую подсказку. Выбери из четырёх слов то, что лучше всего называет чувство человека.\n\nУпражнение ПО МОТИВАМ парадигмы распознавания эмоций по глазам (Baron-Cohen, 2001) — это не сам тест. Там фотографии глаз и 36 пунктов; здесь свой материал и 18. Значит нормы оригинала сюда НЕ переносятся, и сравнивать себя с ними нельзя. Показываем выражение и короткий контекст, ты выбираешь одну эмоцию из четырёх. Мерка — точность. Полезно там, где надо считывать состояние собеседника: переговоры, публичная речь.',
    en: 'Look at the eyes and read the short hint. Out of four words, pick the one that best names what the person feels.\n\nAn exercise INSPIRED BY the eyes-based emotion recognition paradigm (Baron-Cohen, 2001) — it is not that test. The original uses photographs of eyes and 36 items; this one uses its own material and 18. So the original norms do NOT carry over here and you should not compare yourself against them. You see an expression and a short context, and pick one emotion out of four. The measure is accuracy. Useful wherever you must read another person’s state: negotiation, public speaking.',
  },
  rmetNote:        { ru: 'Замена для оригинала с фотографиями: схематичные рисованные глаза. Психометрически направление верное, точные нормы могут отличаться.',
                    en: 'Substitute for the original photo set: schematic drawn eyes. Psychometric direction valid; exact norms may differ.' },
  rmetHint:        { ru: 'Какая эмоция? Выбери одну', en: 'Which emotion? Pick one' },
  benefitRmet1:    { ru: 'Cognitive empathy',         en: 'Cognitive empathy' },
  benefitRmet2:    { ru: 'Theory of Mind',            en: 'Theory of Mind' },
  benefitRmet3:    { ru: 'Переговоры и коммуникация', en: 'Negotiations and communication' },

  skillSocial:     { ru: 'Тренируем: социальное познание', en: 'Training: social cognition' },

  alert_permission_needed: { ru: 'Нужно разрешение', en: 'Permission needed' },
  msg_allow_notifications: { ru: 'Разреши уведомления в настройках устройства, чтобы получать напоминания.', en: 'Allow notifications in your device settings to receive reminders.' },
  alert_backup_copied: { ru: 'Бэкап скопирован ✓', en: 'Backup copied ✓' },
  alert_backup: { ru: 'Бэкап', en: 'Backup' },
  msg_backup_copied_full: { ru: 'Весь бэкап скопирован в буфер обмена. Вставь его в заметки или файл и сохрани. Для восстановления — скопируй этот текст и нажми «Восстановить из бэкапа».', en: 'The full backup is copied to the clipboard. Paste it into notes or a file and keep it safe. To restore — copy that text and tap “Restore from backup”.' },
  msg_clipboard_copy_failed: { ru: 'Не удалось скопировать в буфер обмена.', en: 'Could not copy to clipboard.' },
  alert_export_error: { ru: 'Ошибка экспорта', en: 'Export error' },
  msg_backup_create_failed: { ru: 'Не удалось создать бэкап', en: 'Failed to create backup' },
  alert_backup_restored: { ru: 'Бэкап восстановлен ✓', en: 'Backup restored ✓' },
  alert_restore_from_clipboard: { ru: 'Восстановление из буфера', en: 'Restore from clipboard' },
  msg_paste_backup_json: { ru: 'Скопируй текст бэкапа (JSON) в буфер обмена и снова нажми «Восстановить из бэкапа».', en: 'Copy the backup text (JSON) to the clipboard, then tap “Restore from backup” again.' },
  alert_import_error: { ru: 'Ошибка импорта', en: 'Import error' },
  msg_restore_failed: { ru: 'Не удалось восстановить', en: 'Failed to restore' },
  label_profile: { ru: 'Профиль', en: 'Profile' },
  desc_profile_section: { ru: 'У каждого профиля свой набор тренажёров, свой плейлист зарядки и своя история.', en: 'Each profile has its own set of exercises, its own warm-up playlist and its own history.' },
  label_personal: { ru: 'Личные', en: 'Personal' },
  label_themed_group: { ru: '🎯 Тематические', en: '🎯 Themed' },
  btn_cancel: { ru: 'Отмена', en: 'Cancel' },
  btn_reset: { ru: 'Сбросить', en: 'Reset' },
  label_unlocked: { ru: 'Разблокировано', en: 'Unlocked' },
  badge_morning_warmup: { ru: 'Утренняя Зарядка', en: 'Morning Warm-up' },
  label_all_48_games: { ru: 'Все тренажёры: {n}', en: 'All {n} exercises' },
  desc_full_library: { ru: 'Полная библиотека: 12 памяти · 7 внимания · 14 логики · 15 скорости/торможения. Все 48 — без ограничений.', en: 'Full library: 12 memory · 7 attention · 14 logic · 15 speed/inhibition. All 48 — no limits.' },
  btn_switch_to_profile: { ru: 'Переключиться на этот профиль', en: 'Switch to this profile' },
  label_current_profile: { ru: 'Это твой текущий профиль', en: 'This is your current profile' },
  label_sound: { ru: 'Звук', en: 'Sound' },
  label_vibration: { ru: 'Вибрация', en: 'Vibration' },
  label_reminders: { ru: 'Напоминания', en: 'Reminders' },
  label_reminder_warmup: { ru: '🧠 Зарядка', en: '🧠 Warm-up' },
  label_reminder_sleep: { ru: '🌙 Перед сном', en: '🌙 Before sleep' },
  btn_replay_tutorial: { ru: 'Показать туториал заново', en: 'Replay the tutorial' },
  btn_save_backup: { ru: 'Сохранить бэкап прогресса', en: 'Save progress backup' },
  btn_restore_backup: { ru: 'Восстановить из бэкапа', en: 'Restore from backup' },
  /**
   * 🔴 БЫЛО 48. Стало 47, потому что одна игра парадигмой НЕ была: упражнение на
   * распознавание эмоций числилось как тест Reading the Mind in the Eyes
   * (Baron-Cohen, 2001), хотя в оригинале фотографии глаз и 36 пунктов, а у нас
   * свой материал и 18. Нормы оригинала к нему неприменимы, значит и в счёт
   * валидированных он не входит. Переименовано и переписано во всех 12 языках.
   * ⚠️ Оставшиеся 47 УНАСЛЕДОВАНЫ и поштучно не проверены — это отдельная
   * задача про 24 неописанные игры. Цифра должна быть правдой, а не круглой.
   */
  label_validated_paradigms: { ru: '47 валидированных парадигм', en: '47 validated paradigms' },
  btn_hint: { ru: 'Подсказка', en: 'Hint' },
  btn_undo: { ru: 'Отменить', en: 'Undo' },
  dropModeDrag: { ru: 'Перетаскивать', en: 'Drag' },   // выбор способа ответа в паузе «Цветов и форм» (shell/drop_baskets.dart)
  dropModeTap: { ru: 'Нажимать', en: 'Tap' },
  label_on: { ru: 'Вкл', en: 'On' },
  label_off: { ru: 'Выкл', en: 'Off' },
  sudokuLineHighlight:    { ru: 'Подсветка строки и столбца', en: 'Row and column highlight' },
  label_balloon: { ru: 'Шар', en: 'Balloon' },
  label_burst_risk: { ru: 'Риск взрыва на след. pump', en: 'Burst risk on next pump' },
  desc_counter_rules: { ru: 'Выберите числа, сумма которых равна целевому числу. Если сумма превысит цель - ошибка!', en: 'Select numbers that sum to the target. If sum exceeds target - error!' },
  label_find_sum: { ru: 'НАЙДИТЕ СУММУ', en: 'FIND SUM' },
  label_your_sum: { ru: 'Ваша сумма:', en: 'Your sum:' },
  label_correct_excl: { ru: 'ВЕРНО!', en: 'CORRECT!' },
  btn_stop: { ru: 'СТОП', en: 'STOP' },
  hint_autocheck: { ru: 'авто-проверка после ввода', en: 'auto-check after input' },
  msg_correct_level_up: { ru: 'Правильно! +1 уровень', en: 'Correct! +1 level' },
  label_was: { ru: 'Было', en: 'Was' },
  label_mode_static: { ru: '🔲 Static (паттерн)', en: '🔲 Static (pattern)' },
  label_mode_sequential: { ru: '➡️ Sequential (порядок)', en: '➡️ Sequential (order)' },
  label_reference: { ru: 'эталон', en: 'reference' },
  label_mnemonics: { ru: 'Мнемоника', en: 'Mnemonics' },
  desc_mnemonics_short: { ru: 'Запоминание слов или чисел в порядке', en: 'Memorize words or numbers in order' },
  desc_mnemonics_rules: { ru: 'Запомните порядок, затем отмечайте элементы сверху вниз, слева направо. Штраф: 15 сек.', en: 'Memorize the order, then select items top-to-bottom, left-to-right. Penalty: 15 sec.' },
  label_words: { ru: 'Слова', en: 'Words' },
  label_count: { ru: 'Количество', en: 'Count' },
  label_selected: { ru: 'Выбрано', en: 'Selected' },
  label_restore_order: { ru: 'Восстановите порядок', en: 'Restore the order' },
  hint_top_to_bottom: { ru: 'Сверху вниз, слева направо', en: 'Top to bottom, left to right' },
  label_photo_memory: { ru: '📸 Фото-память', en: '📸 Photo memory' },
  desc_photo_memory: { ru: 'Все карты на миг откроются — запомни и собери пары', en: 'All cards flash for an instant — memorize them and match the pairs' },
  label_memorize: { ru: '📸 ЗАПОМИНАЙ', en: '📸 MEMORIZE' },
  desc_proofreading: { ru: 'Найдите все вхождения двух заданных символов в таблице', en: 'Find all occurrences of two given symbols in the table' },
  label_rows: { ru: 'Строки', en: 'Rows' },
  label_columns: { ru: 'Столбцы', en: 'Columns' },
  label_type: { ru: 'Тип', en: 'Type' },
  label_digits_numbers: { ru: 'Цифры', en: 'Numbers' },
  label_letters: { ru: 'Буквы', en: 'Letters' },
  label_mixed_1a2b: { ru: '1-А-2-Б', en: '1-A-2-B' },
  hint_backward_harder: { ru: 'Обратный режим сложнее — мозг привычно ищет по возрастанию.', en: 'Backward is harder — brain naturally searches ascending.' },
  label_not_set: { ru: 'Не SET — разбор по признакам:', en: 'Not a SET — attribute breakdown:' },
  label_shape: { ru: 'Форма', en: 'Shape' },
  label_color: { ru: 'Цвет', en: 'Color' },
  label_fill: { ru: 'Штрих', en: 'Fill' },
  label_count_short: { ru: 'Кол-во', en: 'Count' },
  hint_set_rule: { ru: 'Каждый признак должен быть либо ОДИНАКОВ на всех 3, либо РАЗНЫЙ на всех 3', en: 'Each attribute must be either ALL SAME across the 3 or ALL DIFFERENT across the 3' },
  hint_simon_color_rule: { ru: '🔵 → ⬅️ левая  ·  🔴 → ➡️ правая  (по цвету, не по позиции)', en: '🔵 → ⬅️ left  ·  🔴 → ➡️ right  (by color, not by position)' },
  desc_targets: { ru: 'Два объекта одинакового цвета = мишень. Нажмите на кнопку, когда видите мишень.', en: 'Two objects of same color = target. Click when you see a target.' },
  targetsGridFieldHint: { ru: 'Найди две фигуры с одинаковым цветом и числом', en: 'Find two shapes with the same color and number' },
  targetsGridJokerHint: { ru: 'Найди квадрат с цветом и числом предыдущего круга', en: 'Find a square matching the previous circle’s color and number' },
  hint_targets_field: { ru: 'Поле: 2 из 3 фигур одного цвета', en: 'Field: 2 of 3 shapes same color' },
  hint_targets_joker: { ru: 'Джокер: цвет предыдущего круга = цвет квадрата', en: 'Joker: prev circle color = square color' },
  label_ready: { ru: 'Готовы?', en: 'Ready?' },
  hint_targets_press: { ru: 'Нажмите МИШЕНЬ!, когда увидите два объекта одинакового цвета', en: 'Click TARGET! when you see two objects of the same color' },
  btn_start_caps: { ru: 'НАЧАТЬ', en: 'START' },
  label_lives: { ru: 'Жизни', en: 'Lives' },
  label_prev_circle: { ru: 'Пред. круг:', en: 'Prev circle:' },
  label_target_excl: { ru: 'МИШЕНЬ!', en: 'TARGET!' },
  hint_targets_tap_if: { ru: 'Нажмите, если видите мишень (2 одинаковых цвета)', en: 'Click if you see a target (2 same colors)' },
  label_level_short: { ru: 'Ур.', en: 'Lvl' },
  desc_word_pairs_rules: { ru: 'Запомните пары слов, затем восстановите связи. Штраф за ошибку: 15 сек.', en: 'Memorize word pairs, then restore connections. Penalty: 15 sec per error.' },
  label_random_pairs: { ru: 'Случайные пары', en: 'Random pairs' },
  label_translation: { ru: 'Перевод', en: 'Translation' },
  label_translate: { ru: 'Перевод', en: 'Translate' },
  label_pairs_count: { ru: 'Количество пар', en: 'Number of pairs' },
  label_memorize_word_pairs: { ru: 'Запомните пары слов', en: 'Memorize word pairs' },
  label_found: { ru: 'Найдено', en: 'Found' },
  // ── Окно цели «сколько дней подряд» (07.09.2026) ────────────────────────────
  // ⚠️ ЧИСЛО В ПОДПИСИ — ПРОИЗВОЛЬНОЕ, поэтому после него НЕТ склоняемого слова.
  // Варианты 7/14/30 все берут «дней», а основание бывает любым: 2 → «2 дня»,
  // 21 → «21 день». Сокращение «дн.» снимает склонение целиком; помощник
  // склонения ради двух строк — лишняя сущность. Проба сторожит.
  goalSheetDays: { ru: '{n} дней', en: '{n} days' },
  goalSheetToday: { ru: 'Сегодня: {g} партий · {p} ⭐ · серия {s}', en: 'Today: {g} games · {p} ⭐ · streak {s}' },
  // 09.09.2026, отчёт 622e217d: «предложили какой-то рекорд поставить» — слово «рекорд» читалось
  // как требование. Подпись объясняет ОСНОВАНИЕ предложения: сколько дней подряд уже получалось.
  goalSuggest_best_streak: { ru: 'Твоя лучшая серия — {n} дн. подряд', en: 'Your longest streak so far: {n} days in a row' },
  goalSuggest_at_top: { ru: 'Ты уже держал {n} дн.', en: 'You already held {n} days' },
  // ⚠️ Факт, а не упрёк: «в прошлый раз было 30» — это число, «ты не смог» — оценка.
  goalSuggest_smaller: { ru: 'В прошлый раз было {n} — начнём с меньшего', en: 'Last goal was {n} — start smaller' },
  // Подписи вкладок нижнего тулбара. Короткие нарочно: пять штук делят ширину
  // телефона, и длинное слово там обрежется многоточием у всех сразу.
  // ⚠️ ТРЁХ ИЗ ПЯТИ ЗДЕСЬ НЕТ — и это не пропуск. «Главная», «Прогресс» и
  // «Зарядка» уже живут ключами `home`, `progress` и `warmupPickerTitle`; свои
  // копии поймал гейт dictionary-duplicates в тот же день, и он прав: одно
  // действие — одно слово, иначе переводчик двенадцати языков пишет три строки
  // вместо одной, а человек видит на соседних экранах разные подписи.
  tabGames: { ru: 'Игры', en: 'Games' },
  // Каталог «Игры»: поиск и фильтр шире развилок (задача f5025027, решение Дениса 01.10).
  catalogSearch: { ru: 'Найти игру', en: 'Find a game' },
  catalogFilter: { ru: 'Фильтр', en: 'Filter' },
  catalogProfileScope: { ru: 'По профилю', en: 'For my profile', es: 'Por perfil', de: 'Nach Profil', zh: '按档案', hi: 'प्रोफ़ाइल के अनुसार', pt: 'Por perfil', fr: 'Selon le profil', it: 'Per profilo', ja: 'プロフィール別', ko: '프로필별', ar: 'حسب الملف الشخصي' },
  catalogPlaylistStart: { ru: 'С чего начать', en: 'Start here', es: 'Por dónde empezar', de: 'Hier anfangen', zh: '从这里开始', hi: 'यहाँ से शुरू करें', pt: 'Por onde começar', fr: 'Par où commencer', it: 'Da dove iniziare', ja: '最初に遊ぶ', ko: '여기서 시작', ar: 'ابدأ هنا' },
  catalogPlaylistNext: { ru: 'Попробовать дальше', en: 'Try next', es: 'Prueba después', de: 'Als Nächstes ausprobieren', zh: '接下来试试', hi: 'इसके बाद आज़माएँ', pt: 'Experimente depois', fr: 'À essayer ensuite', it: 'Da provare dopo', ja: '次に試す', ko: '다음으로 도전', ar: 'جرّب بعد ذلك' },
  catalogSort: { ru: 'Сортировка', en: 'Sort', es: 'Orden', de: 'Sortierung', zh: '排序', hi: 'क्रम', pt: 'Ordenação', fr: 'Tri', it: 'Ordina', ja: '並べ替え', ko: '정렬', ar: 'الترتيب' },
  catalogView: { ru: 'Вид каталога', en: 'Catalogue view', es: 'Vista del catálogo', de: 'Katalogansicht', zh: '目录视图', hi: 'कैटलॉग का रूप', pt: 'Vista do catálogo', fr: 'Vue du catalogue', it: 'Vista catalogo', ja: 'カタログ表示', ko: '카탈로그 보기', ar: 'عرض الكتالوج' },
  catalogGridView: { ru: 'Плитки', en: 'Tiles', es: 'Cuadrícula', de: 'Kacheln', zh: '网格', hi: 'टाइलें', pt: 'Grelha', fr: 'Grille', it: 'Griglia', ja: 'タイル', ko: '타일', ar: 'مربعات' },
  catalogListView: { ru: 'Список', en: 'List', es: 'Lista', de: 'Liste', zh: '列表', hi: 'सूची', pt: 'Lista', fr: 'Liste', it: 'Elenco', ja: 'リスト', ko: '목록', ar: 'قائمة' },
  catalogSortRecent: { ru: 'Недавно играли', en: 'Recently played', es: 'Jugados recientemente', de: 'Zuletzt gespielt', zh: '最近玩过', hi: 'हाल में खेले गए', pt: 'Jogados recentemente', fr: 'Joués récemment', it: 'Giocati di recente', ja: '最近プレイ', ko: '최근 플레이', ar: 'لعبت مؤخرًا' },
  catalogSortRecentShort: { ru: 'Недавно', en: 'Recent', es: 'Recientes', de: 'Zuletzt', zh: '最近', hi: 'हाल में', pt: 'Recentes', fr: 'Récents', it: 'Recenti', ja: '最近', ko: '최근', ar: 'مؤخرًا' },
  catalogSortAlphabet: { ru: 'По алфавиту', en: 'Alphabetical', es: 'Alfabético', de: 'Alphabetisch', zh: '按名称', hi: 'वर्णक्रम', pt: 'Alfabética', fr: 'Alphabétique', it: 'Alfabetico', ja: '名前順', ko: '이름순', ar: 'أبجديًا' },
  catalogSortAlphabetShort: { ru: 'А–Я', en: 'A–Z', es: 'A–Z', de: 'A–Z', zh: '名称', hi: 'अ–ह', pt: 'A–Z', fr: 'A–Z', it: 'A–Z', ja: '名前', ko: '이름', ar: 'أ–ي' },
  catalogSortFrequent: { ru: 'Чаще играли', en: 'Most played', es: 'Más jugados', de: 'Am häufigsten gespielt', zh: '最常玩', hi: 'सबसे ज़्यादा खेले गए', pt: 'Mais jogados', fr: 'Les plus joués', it: 'Più giocati', ja: 'プレイ回数順', ko: '플레이 횟수순', ar: 'الأكثر لعبًا' },
  catalogSortFrequentShort: { ru: 'Чаще', en: 'Most played', es: 'Más jugados', de: 'Häufig', zh: '常玩', hi: 'ज़्यादा', pt: 'Mais jogados', fr: 'Fréquents', it: 'Più giocati', ja: '回数', ko: '횟수', ar: 'الأكثر' },
  catalogSortRecommended: { ru: 'Рекомендуемые сначала', en: 'Recommended first', es: 'Recomendados primero', de: 'Empfohlene zuerst', zh: '推荐优先', hi: 'सुझाए गए पहले', pt: 'Recomendados primeiro', fr: 'Recommandés d’abord', it: 'Consigliati prima', ja: 'おすすめ順', ko: '추천순', ar: 'الموصى بها أولاً' },
  catalogSortRecommendedShort: { ru: 'Советуем', en: 'Suggested', es: 'Sugeridos', de: 'Empfohlen', zh: '推荐', hi: 'सुझाए गए', pt: 'Sugeridos', fr: 'Conseillés', it: 'Consigliati', ja: 'おすすめ', ko: '추천', ar: 'مقترحة' },
  catalogBySection: { ru: 'Разделы', en: 'Sections' },
  catalogBySkill: { ru: 'Навыки', en: 'Skills' },
  catalogNothing: { ru: 'Ничего не нашлось', en: 'No games match your search' },
  tabPet: { ru: 'Питомец', en: 'Pet' },
  // ⚠️ Ключа «все игры» здесь НЕТ нарочно: он уже есть ниже (`allGames`), и
  // второй с тем же смыслом — ровно тот дубль, что ловит гейт dictionary-duplicates.
  favouriteSections: { ru: 'Чаще всего играешь', en: 'What you play most' },
  // Языковая зарядка. ⚠️ В подписи НЕТ обещаний про мозг и деменцию — решение
  // Дениса (метод §10): «защищает от деменции» и «мозг стареет медленнее»
  // запрещены, отсрочка симптомов ≠ профилактика болезни.
  languagesWarmupTitle: { ru: 'Языковая зарядка', en: 'Language warm-up' },
  /**
   * ⚠️ ЯЗЫКИ ЗДЕСЬ НЕ НАЗВАНЫ НАРОЧНО — правка 09.09.2026. Прежний текст обещал
   * «английский и испанский», и на английском интерфейсе это была ЛОЖЬ: свой
   * язык целью не бывает, англоговорящий получает испанский и запасной. Пару
   * решает `языкиДляИнтерфейса`, и она показывается ОТДЕЛЬНОЙ строкой под
   * подписью — так текст не может разойтись с тем, что запустится.
   */
  languagesWarmupDesc: { ru: 'Два иностранных вперемешку, родной остаётся опорой. Ошибок будет больше, чем на одном языке, — так и задумано', en: 'Two foreign languages mixed, your own stays the anchor. You will make more mistakes than on one language — that is the point' },
  andMore: { ru: 'ещё {n} ›', en: '{n} more ›' },
  // 07.09.2026: ключ звался из anagrams.tsx:319, а в словаре его не было —
  // игрок видел бы в панели сырое «anagramBonusJar». Копилка — настоящие
  // слова из букв базы, не попавшие в цели уровня (AllWordsGame.tsx:79).
  // ⚠️ Пока только ru/en: остальные языки падают на en по цепочке фолбэков.
  //    Транскреация — за каналом «Тексты и переводы».
  anagramBonusJar: { ru: 'Копилка', en: 'Bonus' },
  label_restore_pairs: { ru: 'Восстановите пары', en: 'Restore pairs' },
  title_about_game: { ru: 'Об игре', en: 'About Game' },
  title_how_it_works: { ru: 'Как это работает', en: 'How it works' },
  title_real_life_benefits: { ru: 'Польза в жизни', en: 'Real-life benefits' },
  title_tip: { ru: 'Совет', en: 'Tip' },
  desc_regular_training_tip: { ru: 'Регулярные тренировки по 5-10 минут в день дают лучший результат, чем редкие длинные сессии.', en: 'Regular 5-10 minute daily sessions give better results than occasional long sessions.' },
  // ЗАЧЕМ «Как играть» вместо «Справка» (репорты по set-game и n-back: «не понимаю
  // как играть, справка где?»): человек ищет глазами свой вопрос, а не служебное
  // слово «справка» — кнопка должна называться его словами.
  btn_help: { ru: 'Как играть', en: 'How to play', es: 'Cómo jugar', pt: 'Como jogar', de: 'Spielanleitung', zh: '怎么玩', hi: 'कैसे खेलें' },
  warmupPlayAction: { ru: 'Играть', en: 'Play', es: 'Jugar', pt: 'Jogar', de: 'Spielen', fr: 'Jouer', it: 'Gioca', zh: '开始', ja: 'プレイ', ko: '시작', hi: 'खेलें', ar: 'العب' },
  warmupIncluded: { ru: 'Что входит', en: 'What’s included', es: 'Qué incluye', pt: 'O que inclui', de: 'Inhalt', fr: 'Contenu', it: 'Cosa include', zh: '包含内容', ja: '内容', ko: '구성', hi: 'इसमें क्या है', ar: 'محتوى التمرين' },
  warmupChooseHint: { ru: 'Выберите время суток или серию', en: 'Choose a time of day or a series', es: 'Elige un momento del día o una serie', pt: 'Escolha a hora do dia ou uma série', de: 'Wähle eine Tageszeit oder eine Serie', fr: 'Choisissez un moment ou une série', it: 'Scegli un momento della giornata o una serie', zh: '选择时段或训练系列', ja: '時間帯またはシリーズを選択', ko: '시간대나 시리즈를 선택하세요', hi: 'समय या सीरीज़ चुनें', ar: 'اختر وقتًا من اليوم أو سلسلة' },
  // Подпись под глобальной «?»-кнопкой (GameHelpOverlay) — голая иконка не читалась.
  btn_rules: { ru: 'Правила', en: 'Rules', es: 'Reglas', pt: 'Regras', de: 'Regeln', zh: '规则', hi: 'नियम' },
  btn_got_it: { ru: 'Понятно', en: 'Got it', es: 'Entendido', pt: 'Entendi', de: 'Verstanden', zh: '明白了', hi: 'समझ गया' },
  // Одноразовое облачко-указатель на «?» при первом заходе в игру.
  helpCoachText: {
    ru: 'Не понимаешь, как играть? Правила игры — здесь',
    en: 'Not sure how to play? The rules are here',
    es: '¿No sabes cómo jugar? Las reglas están aquí',
    pt: 'Não sabe como jogar? As regras estão aqui',
    de: 'Unklar, wie es geht? Hier sind die Regeln',
    zh: '不知道怎么玩？规则在这里',
    hi: 'खेलना समझ नहीं आया? नियम यहाँ हैं',
  },
  toast_new_level_unlocked: { ru: '🎉 Новый уровень разблокирован!', en: '🎉 New level unlocked!' },

  // ── v1.132: вынесенные из инлайн-тернаров `language === 'ru' ? … : …` ──
  // (index/settings/pet/statistics/shop/onboarding + src/components).
  // Плейсхолдеры {n}/{max}/{best}/{avg}/{name}/{emoji}/{tg} подставляются через .replace().

  // Home (index)
  streakLabel: { ru: 'Стрик', en: 'Streak' },   // дневной стрик (brStreak «Серия» — про Brain Workshop, не путать)
  streakCalendarTitle: { ru: 'Календарь серии', en: 'Streak calendar' },
  streakCurrent: { ru: 'Текущая серия', en: 'Current streak' },
  streakTrainingDays: { ru: 'Дней тренировок', en: 'Training days' },
  streakBestCaption: { ru: 'Это твоя самая длинная серия за всё время', en: 'This is your longest streak of all time' },
  streakEmpty: { ru: 'Заверши Зарядку — и первый огонёк появится в календаре.', en: 'Finish a Warm-up and your first flame will appear on the calendar.' },
  streakPreviousMonth: { ru: 'Предыдущий месяц', en: 'Previous month' },
  streakNextMonth: { ru: 'Следующий месяц', en: 'Next month' },
  streakTrainingDay: { ru: 'Тренировка завершена', en: 'Training completed' },
  streakNoTraining: { ru: 'Без тренировки', en: 'No training' },
  resumeGameTitle: { ru: 'Продолжить: {game}', en: 'Continue: {game}' },
  petSynapse: { ru: 'Питомец Синапс', en: 'Synapse pet' },
  // Синапс говорит после партии (задача 852e4b4a): кнопка в пузыре на экране питомца листает реплики.
  synapseNextLine: { ru: 'Следующая фраза', en: 'Next line' },
  // Кабинет преподавателя (ecosystem.coach/2, нативный экран, 11.11.2026)
  coachTeacherTitle: { ru: 'Кабинет преподавателя', en: 'Teacher cabinet' },
  coachStudentTitle: { ru: 'Мои преподаватели', en: 'My teachers' },
  coachYourName: { ru: 'Ваше имя для учеников', en: 'Your name for students' },
  coachStudentName: { ru: 'Ваше имя для преподавателя', en: 'Your name for the teacher' },
  coachSaveProfile: { ru: 'Стать преподавателем', en: 'Become a teacher' },
  coachNoStudents: { ru: 'Учеников пока нет. Отправьте ссылку-приглашение.', en: 'No students yet. Send an invite link.' },
  coachInvite: { ru: 'Пригласить ученика', en: 'Invite a student' },
  coachInviteReady: { ru: 'Отправьте эту ссылку ученику. Она одноразовая и действует 7 дней.', en: 'Send this link to your student. It works once, for 7 days.' },
  coachCopyLink: { ru: 'Скопировать приглашение', en: 'Copy invite link' },
  coachCopied: { ru: 'Приглашение скопировано', en: 'Invite link copied' },
  coachTrainings: { ru: 'Тренировки ученика', en: 'Student trainings' },
  coachNoTrainings: { ru: 'Тренировок пока нет', en: 'No trainings shared yet' },
  coachTimeUnknown: { ru: 'время на устройстве неизвестно', en: 'device time unknown' },
  coachHiddenByStudent: { ru: 'скрыто учеником', en: 'hidden by the student' },
  coachNoCoaches: { ru: 'Вы не подключены к преподавателю.', en: 'You are not connected to a teacher.' },
  coachAcceptTitle: { ru: 'Подключиться к преподавателю', en: 'Connect to a teacher' },
  coachAcceptButton: { ru: 'Подключиться к преподавателю сейчас', en: 'Connect to teacher' },
  coachConsentText: { ru: 'Я согласен, что этот преподаватель видит выбранное ниже из этого приложения — с этого момента. Отключить можно в любой момент.', en: 'I agree that this teacher sees what I select below from this app, from now on. I can turn it off at any time.' },
  coachScopeCompletion: { ru: 'Что и когда я выполнил', en: 'What and when I completed' },
  coachScopeMetrics: { ru: 'Очки, скорость, точность, время', en: 'Scores, speed, accuracy, time' },
  coachScopeErrors: { ru: 'Мои частые ошибки', en: 'My frequent mistakes' },
  coachScopeHistory: { ru: 'Все тренировки, не только задания', en: 'All trainings, not only assignments' },
  coachRevoke: { ru: 'Перестать показывать', en: 'Stop sharing' },
  coachDisconnect: { ru: 'Отключиться от преподавателя', en: 'Disconnect from teacher' },
  coachUnavailable: { ru: 'Кабинет преподавателя сейчас недоступен. Тренировки работают как обычно.', en: 'The teacher cabinet is unavailable right now. Your training works as usual.' },
  coachSignInTitle: { ru: 'Вход в кабинет', en: 'Sign in to the cabinet' },
  coachSignInHint: { ru: 'Один аккаунт для PsyGames, Chess & Go, TypeFree и Smart Alarm. Тренировки остаются на устройстве, пока вы не подключитесь к преподавателю.', en: 'One account for PsyGames, Chess & Go, TypeFree and Smart Alarm. Your training stays on this device until you connect to a teacher.' },
  coachSignInGoogle: { ru: 'Войти через Google', en: 'Continue with Google' },
  coachSignInApple: { ru: 'Войти через Apple', en: 'Sign in with Apple' },
  coachEmailLabel: { ru: 'Почта для входа', en: 'E-mail for sign-in' },
  coachSendLink: { ru: 'Прислать ссылку для входа', en: 'Send sign-in link' },
  coachLinkSent: { ru: 'Проверьте почту и откройте ссылку на этом устройстве.', en: 'Check your mail and open the link on this device.' },
  coachSignOut: { ru: 'Выйти из кабинета', en: 'Sign out of the cabinet' },
  coachSignInFailed: { ru: 'Не получилось войти. Попробуйте ещё раз.', en: 'Could not sign in. Try again.' },
  coachSharedScopes: { ru: 'Видно преподавателю', en: 'Shared with the teacher' },
  coachLastAt: { ru: 'последняя {date}', en: 'last {date}' },
  petSize: { ru: 'Размер питомца', en: 'Pet size' },
  petWalks: { ru: 'Гуляет по экрану', en: 'Walks around the screen' },
  gamePaused: { ru: '⏸ Пауза — пишете отзыв', en: '⏸ Paused — writing feedback' },
  // --- выход из живой партии: вопрос вместо молчаливой потери доски, v1.205 ---
  exitConfirmTitle: { ru: 'Выйти из игры?', en: 'Leave the game?' },
  exitConfirmSaved: { ru: 'Партия сохранится — вернётесь и продолжите с этого места.', en: 'Your game will be saved — come back and pick up where you left off.' },
  exitConfirmLost: { ru: 'Партия не сохранится: доска и прогресс пропадут.', en: 'This game will not be saved: the board and your progress will be lost.' },
  pauseFinish: { ru: 'Закончить и записать', en: 'Finish and save' },
  pauseEasier: { ru: 'Уровень проще', en: 'Easier level' },
  pauseHarder: { ru: 'Уровень сложнее', en: 'Harder level' },
  puzzleShowSolution: { ru: 'Показать решение', en: 'Show solution' },
  puzzleSolutionUnavailable: {
    ru: 'Решение для этой позиции не найдено. Отмените последний ход или начните заново.',
    en: 'No solution was found for this position. Undo the last move or start over.',
    it: 'Non è stata trovata una soluzione per questa posizione. Annulla l’ultima mossa o ricomincia.',
    fr: 'Aucune solution n’a été trouvée pour cette position. Annule le dernier coup ou recommence.',
    pt: 'Não foi encontrada uma solução para esta posição. Desfaça a última jogada ou recomece.',
    ar: 'لم يُعثر على حل لهذه الوضعية. تراجع عن آخر حركة أو ابدأ من جديد.',
    ko: '현재 상태의 해답을 찾지 못했어요. 마지막 수를 되돌리거나 다시 시작하세요.',
    de: 'Für diese Stellung wurde keine Lösung gefunden. Nimm den letzten Zug zurück oder starte neu.',
    es: 'No se encontró una solución para esta posición. Deshaz el último movimiento o vuelve a empezar.',
    hi: 'इस स्थिति का हल नहीं मिला। पिछली चाल वापस लें या फिर से शुरू करें।',
    ja: 'この状態の解答が見つかりませんでした。最後の操作を取り消すか、最初からやり直してください。',
    zh: '未找到当前局面的解法。请撤销上一步或重新开始。',
  },
  puzzleSecondAction: { ru: 'Второе действие', en: 'Second action' },
  puzzleSecondNoLamp: { ru: 'Не ставить', en: 'No lamp' },
  puzzleSecondGrass: { ru: 'Трава', en: 'Grass' },
  puzzleSecondNoDomino: { ru: 'Нет домино', en: 'No domino' },
  puzzleHighlightNumber: { ru: 'Подсветить число', en: 'Highlight a number' },
  puzzleSecondPencil: { ru: 'Карандаш', en: 'Pencil' },
  // Клавиши «Нежити»: имя чудовища для чтеца экрана, на самой клавише знак (sections/sudoku.ts).
  puzzleUndeadGhost: { ru: 'Призрак', en: 'Ghost' },
  puzzleUndeadVampire: { ru: 'Вампир', en: 'Vampire' },
  puzzleUndeadZombie: { ru: 'Зомби', en: 'Zombie' },
  /* ★ 16.09.2026 «Пространство»: у четырёх режимов правая кнопка — РОВНО обратное
     левой, это замер, а не догадка. Левая и правая в одной точке возвращают доску
     в исходное: Трубы 15/15 · Поворот квадрата 5/5 · Шестнадцать 32/32 · Трубы со
     сдвигом 16/16. Контроль — Сапёр, где правая ставит флажок: 0/1, обратной не
     является. До этого все четыре подписывались общим «Второе действие». */
  puzzleSecondTurnBack: { ru: 'Повернуть обратно', en: 'Turn back' },
  puzzleSecondSlideBack: { ru: 'Сдвинуть обратно', en: 'Slide back' },
  puzzleSecondFlag: { ru: 'Флажок', en: 'Flag' },
  puzzleSecondEmpty: { ru: 'Пусто', en: 'Empty' },
  puzzleSecondCross: { ru: 'Крестик', en: 'Cross' },
  puzzleSecondDot: { ru: 'Точка', en: 'Dot' },
  puzzleSecondMark: { ru: 'Пометка', en: 'Mark' },
  /* Лаборатория пространства: строка режима. Отчёт ee0889e7 — «Свободная игра и что
     под ней зачем эта строка»: счётчик пройденного относится к УРОВНЯМ, а человек
     видел его в свободной игре и читал как показание того, что делает сейчас. */
  spatialFreePlay: { ru: 'Свободная игра', en: 'Free play' },
  spatialFreePlayHint: { ru: 'Здесь ходы в прогресс не идут. Нажми «Начать уровни»', en: 'Moves here do not count towards progress. Tap “Start levels”' },
  spatialFreePlayNote: { ru: 'В свободной игре ходы в прогресс уровней не идут.', en: 'Free play moves don’t count towards level progress.' },
  spatialDoneInLevels: { ru: 'В уровнях пройдено', en: 'Completed in levels' },
  spatialDone: { ru: 'Пройдено', en: 'Completed' },
  /* ★ 16.09.2026 «Пространственная лаборатория» — экран был зашит по-русски (~40 строк) во всех 12 языках: на английском интерфейсе рядом стояли «Number Twist» и «Числа · Отменить · Проще». Приёмка 50b87961. */
  spatialLabSaveOldUnreadable: { ru: 'Старое сохранение не прочитано и не перезаписано. Эта партия без сохранения.', en: 'Your old save could not be read and was left untouched. This game will not be saved.' },
  spatialLabSaveUnavailable: { ru: 'Хранилище недоступно. Эта партия без сохранения.', en: 'Storage is unavailable. This game will not be saved.' },
  spatialLabSaveFailed: { ru: 'Не удалось сохранить последние ходы.', en: 'Could not save your latest moves.' },
  spatialLabRestoring: { ru: 'Восстанавливаю локальную партию…', en: 'Restoring your game…' },
  spatialLabRedo: { ru: 'Вернуть', en: 'Redo' },
  spatialLabReplay: { ru: 'Повтор', en: 'Replay' },
  spatialLabNew: { ru: 'Новая', en: 'New' },
  spatialLabTurnLeft: { ru: 'Повернуть влево', en: 'Turn left' },
  spatialLabTurnRight: { ru: 'Повернуть вправо', en: 'Turn right' },
  spatialLabRestartConfirm: { ru: 'Начать заново? Текущие ходы будут потеряны.', en: 'Start over? Your current moves will be lost.' },
  spatialLabStay: { ru: 'Остаться', en: 'Keep playing' },
  spatialLabEasier: { ru: 'Проще', en: 'Easier' },
  spatialLabHarder: { ru: 'Сложнее', en: 'Harder' },
  spatialLabStartLevels: { ru: 'Начать уровни', en: 'Start levels' },
  spatialLabGuideLeft: { ru: 'Выделенный блок: поверни влево ↶.', en: 'Highlighted block: turn it left ↶.' },
  spatialLabGuideRight: { ru: 'Выделенный блок: поверни вправо ↷.', en: 'Highlighted block: turn it right ↷.' },
  spatialLabNetGoal: { ru: 'Нажми трубу и поворачивай её кнопками внизу или двойным нажатием. Соедини все трубы с источником, без открытых концов.', en: 'Tap a pipe and turn it with the buttons below or a double tap. Connect every pipe to the source, with no open ends.' },
  spatialLabTwiddleGoal: { ru: 'Выбери блок 2×2. Расставь числа по строкам от 1 до {n}.', en: 'Pick a 2×2 block. Put the numbers in order, row by row, from 1 to {n}.' },
  spatialLabCellPipe: { ru: 'Труба {dirs}, строка {r}, столбец {c}', en: 'Pipe {dirs}, row {r}, column {c}' },
  spatialLabCellNumber: { ru: 'Число {n}, строка {r}, столбец {c}', en: 'Number {n}, row {r}, column {c}' },
  spatialLabLocked: { ru: 'Закреплена', en: 'Locked in place' },
  spatialLabTurning: { ru: 'Поворот…', en: 'Turning…' },
  spatialLabReplayProgress: { ru: 'Повтор: {i}/{n}', en: 'Replay: {i}/{n}' },
  spatialLabSolved: { ru: 'Готово! Задача решена.', en: 'Done! Puzzle solved.' },
  spatialLabOpenEnds: { ru: 'Открытых концов: {n}', en: 'Open ends: {n}' },
  spatialLabBlockPos: { ru: 'Блок: {r}, {c}', en: 'Block: {r}, {c}' },
  spatialLabWarmupNote: { ru: 'Шаг зарядки · отдельная партия, личное сохранение не меняется', en: 'Workout step · a separate game, your own save stays as it is' },
  spatialLabLocalSave: { ru: 'Партия и прогресс сохраняются только на этом устройстве', en: 'Your game and progress are saved on this device only' },
  spatialLabTwiddleL1: { ru: 'Один поворот: блок уже выделен, направление подсказано.', en: 'One turn: the block is already highlighted and the direction is shown.' },
  spatialLabTwiddleL2: { ru: 'Один поворот: блок и направление найди сам.', en: 'One turn: find the block and the direction yourself.' },
  spatialLabTwiddleL3: { ru: 'Два поворота одного и того же блока — разворот на 180°.', en: 'Two turns of the same block — a 180° turn.' },
  spatialLabTwiddleL4: { ru: 'Два поворота разных блоков, которые перекрываются.', en: 'Two turns of different blocks that overlap.' },
  spatialLabTwiddleL5: { ru: 'Самое короткое решение — три хода, и блоки задевают общие числа.', en: 'The shortest solution is three moves, and the blocks share numbers.' },
  spatialLabTwiddleExact: { ru: 'Поле {w}×{w}. Ходов в самом коротком решении: {n}.', en: '{w}×{w} board. Moves in the shortest solution: {n}.' },
  spatialLabTwiddleBound: { ru: 'Поле {w}×{w}. Суммарный сдвиг чисел от своих мест, в клетках: {d}. Ходов — не меньше {m}.', en: '{w}×{w} board. Total distance of the numbers from their places, in cells: {d}. At least {m} moves.' },
  // «Сдвиг чисел» на полях 4×4 и 5×5 — описание ступени ДО раздачи: нижняя оценка ходов там
  // считается по самой доске, и на экране настройки её ещё нет (flutter/lib/games/spatial_lab/screen.dart,
  // `_levelNote`). Строка — `spatialLabTwiddleBound` без последней фразы, на всех языках.
  spatialLabShiftDisplacement: { ru: 'Поле {w}×{w}. Суммарный сдвиг чисел от своих мест, в клетках: {d}.', en: '{w}×{w} board. Total distance of the numbers from their places, in cells: {d}.' },
  spatialLabTwiddleNoColour: { ru: 'Числа на своих местах не подсвечиваются.', en: 'Numbers already in place are not shown in colour.' },
  spatialLabNetL1: { ru: 'Поверни одну выделенную трубу — остальные закреплены.', en: 'Turn the one highlighted pipe — the rest are locked.' },
  spatialLabNetL2: { ru: 'Одна труба повёрнута неверно. Найди её сам — подсказки и закреплённых труб нет.', en: 'One pipe is turned the wrong way. Find it yourself — no hint, nothing locked.' },
  spatialLabNetL3: { ru: 'Неверно повёрнуты две соседние трубы, соединённые друг с другом.', en: 'Two neighbouring pipes that join each other are turned the wrong way.' },
  spatialLabNetL4: { ru: 'Неверно повёрнуты Т-развилка и три трубы рядом с ней.', en: 'A T-junction and the three pipes next to it are turned the wrong way.' },
  spatialLabNetL5: { ru: 'Сбиты все трубы, которые можно повернуть, — собери сеть целиком.', en: 'Every pipe that can turn is off — rebuild the whole network.' },
  spatialLabNetPatch: { ru: 'Поле {w}×{w}. Неверно повёрнутых труб: {a}, все одним связным участком; развилок среди них — не меньше {j}.', en: '{w}×{w} board. Wrongly turned pipes: {a}, all in one connected patch; junctions among them: at least {j}.' },
  spatialLabNetLoops: { ru: 'Замкнутых колец в сети: {c}.', en: 'Closed loops in the network: {c}.' },
  spatialLabNetNoColour: { ru: 'Трубы, до которых дошла вода, не подсвечиваются.', en: 'Pipes the water has reached are not shown in colour.' },
  spatialLabSixteenGoal: { ru: 'Нажми клетку — выделятся её строка и столбец. Стрелки внизу сдвигают их по кругу. Расставь числа по строкам от 1 до {n}.', en: 'Tap a cell to select its row and column. The arrows below slide them round. Put the numbers in order, row by row, from 1 to {n}.' },
  spatialLabNetslideGoal: { ru: 'Нажми клетку — выделятся её строка и столбец. Стрелки внизу сдвигают их по кругу. Соедини все трубы с источником, без открытых концов.', en: 'Tap a cell to select its row and column. The arrows below slide them round. Connect every pipe to the source, with no open ends.' },
  spatialLabShiftRowLeft: { ru: 'Сдвинуть строку влево', en: 'Slide row left' },
  spatialLabShiftRowRight: { ru: 'Сдвинуть строку вправо', en: 'Slide row right' },
  spatialLabShiftColUp: { ru: 'Сдвинуть столбец вверх', en: 'Slide column up' },
  spatialLabShiftColDown: { ru: 'Сдвинуть столбец вниз', en: 'Slide column down' },
  spatialLabLinePos: { ru: 'Строка {r}, столбец {c}', en: 'Row {r}, column {c}' },
  spatialLabGuideRowLeft: { ru: 'Выделенная строка: сдвинь влево ←.', en: 'Highlighted row: slide it left ←.' },
  spatialLabGuideRowRight: { ru: 'Выделенная строка: сдвинь вправо →.', en: 'Highlighted row: slide it right →.' },
  spatialLabGuideColUp: { ru: 'Выделенный столбец: сдвинь вверх ↑.', en: 'Highlighted column: slide it up ↑.' },
  spatialLabGuideColDown: { ru: 'Выделенный столбец: сдвинь вниз ↓.', en: 'Highlighted column: slide it down ↓.' },
  spatialLabShiftL1: { ru: 'Один сдвиг: линия выделена, направление подсказано.', en: 'One slide: the line is highlighted and the direction is shown.' },
  spatialLabNetslideShifts: { ru: 'Поле {w}×{w}. Сдвигов, которыми перемешана сеть: {s}.', en: '{w}×{w} board. Slides used to scramble the network: {s}.' },
  puzzlesSlideIntroDesc: { ru: 'Цель — вывести главный блок к выходу. Тяни блок пальцем в свободное место: он едет только по прямой и только пока есть куда. Ходы не ограничены, но лишние считаются — думай, прежде чем двигать.', en: 'Goal: get the main block out. Drag a block with your finger into the free space; it only travels straight and only while there is room. Moves are unlimited but counted — think before you push.' },
  puzzlesSokobanIntroDesc: { ru: 'Цель — закатить все бочки на метки. Ходи стрелками; бочку можно только ТОЛКАТЬ перед собой, тянуть нельзя. Бочка, загнанная в угол или к стене между метками, застревает навсегда — тогда остаётся «Отменить» или «Заново».', en: 'Goal: push every barrel onto a mark. Walk with the arrows; a barrel can only be PUSHED ahead of you, never pulled. A barrel forced into a corner is stuck for good — then it is undo or restart.' },
  puzzlesNetIntroDesc: { ru: 'Цель — соединить все трубы с источником так, чтобы не осталось открытых концов. Нажимай кусок — он поворачивается на четверть. Нужно в другую сторону — включи «Повернуть обратно» под полем: пока кнопка горит, нажатие поворачивает кусок обратно.', en: 'Goal: connect every pipe to the source with no open ends. Tap a piece to turn it a quarter. Need the other way? Switch on “Turn back” below the board: while it is lit, a tap turns the piece back.' },
  puzzlesNetslideIntroDesc: { ru: 'Та же сеть, но куски НЕ поворачиваются. Нажимай стрелку с краю — весь ряд или столбец уезжает по кругу, и то, что ушло за край, появляется с другой стороны. Один сдвиг трогает сразу многое: считай ход заранее.', en: 'The same network, but pieces never turn. Tap an arrow at the edge and the whole row or column wraps around — what leaves one side comes back on the other. One slide moves a lot at once, so plan the move first.' },
  puzzlesTwiddleIntroDesc: { ru: 'Цель — расставить числа по порядку, слева направо и сверху вниз. Нажми внутри квадрата из клеток — он повернётся целиком, вместе со всем, что в нём. Поэтому каждый поворот и чинит, и ломает: собирай с угла.', en: 'Goal: put the numbers in order, left to right and top to bottom. Tap inside a square of cells and it turns as one block with everything inside it. Every turn both fixes and breaks — work from a corner.' },
  puzzlesCubeIntroDesc: { ru: 'Цель — собрать все метки на грани многогранника. Веди его стрелками: он перекатывается через ребро и забирает метку той гранью, которая на неё легла. Метка возвращается на поле, если прокатиться по клетке снова, — порядок обхода решает всё.', en: 'Goal: collect every marker on the faces of the solid. Steer with the arrows: it tips over an edge and picks a marker up with whichever face lands on it. Rolling back over a square puts the marker down again, so the order of your route decides everything.' },
  puzzlesFlipIntroDesc: { ru: 'Цель — погасить всё поле. Нажимай клетки: каждое нажатие переворачивает не только её, но и соседей по кресту. Порядок нажатий неважен, важно ЧТО нажать: дважды одно и то же — как не нажимал вовсе.', en: 'Goal: turn the whole board off. Tap cells: each tap flips the cell and its neighbours in a cross. Order does not matter, the choice does — tapping the same cell twice is the same as not tapping it.' },
  puzzlesSixteenIntroDesc: { ru: 'Цель — расставить числа по порядку. Нажимай стрелку с краю: строка или столбец уезжает по кругу, ушедшее с края возвращается с другой стороны. В отличие от пятнашек здесь двигается не одна плитка, а весь ряд.', en: 'Goal: put the numbers in order. Tap an arrow at the edge: the row or column wraps around, and what leaves one side returns on the other. Unlike the fifteen puzzle, a move shifts a whole line, not one tile.' },
  puzzlesFifteenIntroDesc: { ru: 'Цель — расставить числа по порядку, пустая клетка в конце. Нажимай плитку, СОСЕДНЮЮ с пустой клеткой, — она в неё и съедет; по остальным нажимать бесполезно. Стрелками проще: они не промахиваются мимо плитки.', en: 'Goal: put the numbers in order with the gap at the end. Tap a tile NEXT TO the gap and it slides in; tapping anything else does nothing. The arrows are easier — they cannot miss a tile.' },
  puzzlesUntangleIntroDesc: { ru: 'Цель — растащить узлы так, чтобы ни одна линия не пересекала другую. Тяни узел пальцем; линии тянутся за ним. Решение есть всегда, и обычно проще начинать с узла, у которого больше всего линий.', en: 'Goal: pull the nodes apart until no two lines cross. Drag a node with your finger and the lines follow it. A solution always exists, and it is usually easier to start from the node with the most lines.' },
  puzzleSecondErase: { ru: 'Стереть', en: 'Erase' },
  puzzleSecondNoLine: { ru: 'Нет линии', en: 'No line' },
  puzzleSecondNoTrack: { ru: 'Нет рельсов', en: 'No track' },
  puzzleSecondNoBridge: { ru: 'Нет моста', en: 'No bridge' },
  puzzleSecondToPrev: { ru: 'К предыдущей', en: 'To previous' },
  puzzleSecondWhite: { ru: 'Белая', en: 'White' },   // Unruly: правая кнопка автора — пустая → белая → чёрная (unruly.c, interpret_move)
  puzzleTapUnruly: { ru: 'Тычок по клетке: пусто → чёрная → белая', en: 'Tap a cell: empty → black → white' },   // Чёт-нечет: подпись тычка под полем (отзыв ab1e8434)
  puzzleNextStep: { ru: 'Следующий шаг', en: 'Next step' },
  // Имена приёмов учителя головоломок Тэтхэма (flutter/lib/games/puzzles/techniques.dart): приём по смыслу, общий для всех игр.
  teachLogicClueFull: { ru: 'Число уже набрано — остальным клеткам этой подсказки ничего не достаётся.', en: 'The number is already reached — the clue\'s other cells get nothing.' },
  teachLogicClueNeedsAll: { ru: 'Подсказке нужно ровно столько, сколько свободных клеток осталось, — значит, заняты все.', en: 'The clue needs exactly as many as there are free cells left — so all of them are taken.' },
  teachLogicOnlyPlace: { ru: 'Больше этому негде быть — только здесь.', en: 'There is nowhere else for it — only here.' },
  teachLogicRuleOut: { ru: 'Отбрасываем: такой вариант нарушил бы правило.', en: 'Ruled out: this option would break a rule.' },
  teachLogicAllAgree: { ru: 'Во всех оставшихся вариантах здесь одно и то же — значит, так и есть.', en: 'Every remaining option agrees here — so that is the answer.' },
  teachLogicPair: { ru: 'Эти клетки связаны: известна одна — известна и другая.', en: 'These cells are linked: knowing one gives the other.' },
  teachLogicConnect: { ru: 'Иначе часть поля окажется отрезанной.', en: 'Otherwise part of the board would be cut off.' },
  teachLogicNoShortLoop: { ru: 'Иначе замкнулась бы петля там, где её быть не должно.', en: 'Otherwise a loop would close where it must not.' },
  teachLogicTrial: { ru: 'Простым приёмом не берётся: здесь решатель перебирал варианты.', en: 'No simple technique gets this: the solver had to try options here.' },
  puzzleSelect: { ru: 'Взять', en: 'Select' },
  pauseExitGame: { ru: 'Выйти из упражнения', en: 'Leave exercise' },
  pauseSoundOff: { ru: 'Тихий режим', en: 'Quiet mode' },
  pauseSoundOn: { ru: 'Вернуть звук', en: 'Sound back on' },
  // Полноэкранный режим игры (`src/services/immersive.ts`): подпись — действие, как у звука выше.
  pauseFullscreenOff: { ru: 'Не скрывать панели телефона', en: 'Keep phone bars visible' },
  pauseFullscreenOn: { ru: 'Скрывать панели телефона', en: 'Hide phone bars in game' },
  pauseReport: { ru: 'Сообщить о проблеме', en: 'Report a problem' },
  gamePauseOpen: { ru: 'Пауза и выход', en: 'Pause and exit' },
  exitConfirmStay: { ru: 'Продолжить игру', en: 'Keep playing' },
  restartConfirmTitle: { ru: 'Начать заново?', en: 'Start over?' },
  stopConfirmTitle: { ru: 'Остановить упражнение?', en: 'Stop the exercise?' },
  exitConfirmLeave: { ru: 'Выйти', en: 'Leave' },
  // --- a11y: подписи для скринридеров (VoiceOver/TalkBack), v1.161 ---
  a11yBack:        { ru: 'Назад', en: 'Back' },
  a11yHelp:        { ru: 'Правила игры', en: 'Game rules' },
  a11yNewTable:    { ru: 'Новая таблица', en: 'New table' },
  a11yErase:       { ru: 'Стереть', en: 'Erase' },
  a11yLeft:        { ru: 'Влево', en: 'Left' },
  a11yRight:       { ru: 'Вправо', en: 'Right' },
  a11yUp:          { ru: 'Вверх', en: 'Up' },
  a11yDown:        { ru: 'Вниз', en: 'Down' },
  a11yDigitStyle:  { ru: 'Стиль цифр', en: 'Digit style' },
  a11yShelf:       { ru: 'Полка', en: 'Shelf' },
  /**
   * Препятствия для скринридера. Замок, цепь и лёд нарисованы поверх ниши —
   * зрячий видит их сразу, незрячему до 31.08.2026 не сообщалось НИЧЕГО:
   * подпись говорила только «Полка 6: пусто», и человек пытался туда положить.
   */
  a11yShelfBlocked: { ru: 'заперта', en: 'locked' },
  a11yShelfOpensIn: { ru: 'откроется через', en: 'opens in' },
  a11yShelfFrozen:  { ru: 'примёрзла', en: 'frozen' },
  a11yPeg:         { ru: 'Стержень', en: 'Peg' },
  a11yBalls:       { ru: 'шариков', en: 'balls' },
  a11yEmpty:       { ru: 'пусто', en: 'empty' },
  a11ySelected:    { ru: 'выбрано', en: 'selected' },
  a11yFound:       { ru: 'найдено', en: 'found' },
  a11yCell:        { ru: 'Ячейка', en: 'Cell' },
  // Состояния клетки в играх семейства «сетка со вспышкой» (матрица, N-back,
  // Корси, размах): без них скринридер называл только координаты, и незрячему
  // было неизвестно, горит клетка или уже отвечена.
  a11yLit:         { ru: 'горит', en: 'lit' },
  a11yCorrect:     { ru: 'верно', en: 'correct' },
  a11yMissed:      { ru: 'пропущена', en: 'missed' },
  a11yRow:         { ru: 'Строка', en: 'Row' },
  a11yCol:         { ru: 'Колонка', en: 'Column' },
  a11yRefresh:     { ru: 'Обновить', en: 'Refresh' },
  a11yCatAll:      { ru: 'Все разделы', en: 'All sections' },
  a11yCatAccent:   { ru: 'Акцентные темы', en: 'Accent themes' },
  a11yCatSound:    { ru: 'Звуковые паки', en: 'Sound packs' },
  a11yCatFrame:    { ru: 'Рамки', en: 'Frames' },
  a11yCatTitle:    { ru: 'Титулы', en: 'Titles' },
  a11yCatAvatar:   { ru: 'Аватары', en: 'Avatars' },
  a11yCatPet:      { ru: 'Для питомца', en: 'For the pet' },
  a11yEyesPhoto:   { ru: 'Фотография глаз', en: 'Photo of eyes' },
  statPassedOfPlayed:    { ru: 'Пройдено / сыграно', en: 'Passed / played' },
  statFastest:           { ru: 'Самая быстрая', en: 'Fastest' },
  statSlowest:           { ru: 'Самая долгая', en: 'Slowest' },
  statScoreBars:         { ru: 'Столбик = очки за попытку, последние {n}', en: 'Each bar = score for one attempt, last {n}' },
  statOlder:             { ru: 'раньше', en: 'older' },
  statNewer:             { ru: 'свежее', en: 'newer' },
  // Вкладки экрана статистики: итоги против движения. Итог одинаков вчера и сегодня,
  // повод вернуться даёт вторая вкладка — «неделю назад ряд был 5, сегодня 7».
  statsTabSummary:       { ru: 'Сводка', en: 'Summary' },
  statsTabHistory:       { ru: 'История', en: 'History' },
  historyYesterday:      { ru: 'Вчера', en: 'Yesterday' },
  // {n} — насколько именно изменился результат; единицы подставляет экран (очки/секунды).
  historyBetter:         { ru: 'лучше на {n}', en: '{n} better' },
  historyWorse:          { ru: 'хуже на {n}', en: '{n} worse' },
  historySame:           { ru: 'как в прошлый раз', en: 'same as last time' },
  // Первая партия упражнения: сравнивать не с чем, и это честнее любого «рост».
  historyFirstRun:       { ru: 'первый раз', en: 'first time' },
  // Упражнение знакомо, но сложность новая (уровень 2 Шульте — сетка 6×6, а не 5×5).
  // Сказать «хуже» тому, кто ТОЛЬКО ЧТО взял следующий уровень, — прямая ложь.
  historyNewTask:        { ru: 'новая сложность', en: 'new difficulty' },
  historyLevelShort:     { ru: 'ур. {n}', en: 'lv {n}' },
  historyTailHint:       { ru: 'Показаны последние {n} дней с тренировками', en: 'Showing your last {n} days with training' },
  // Пустая история у нового человека — обычное дело, а не поломка. Никаких выдуманных
  // «примерных» результатов: показать чужой прогресс под видом своего нельзя.
  historyEmptyTitle:     { ru: 'История начнётся с первой партии', en: 'Your history starts with the first round' },
  historyEmptyHint:      { ru: 'Здесь будет видно, что вы играли по дням и как менялся результат — лучше или хуже прошлого раза.', en: 'Here you will see what you played day by day and how each result moved — better or worse than last time.' },
  historyEmptyCta:       { ru: 'Выбрать упражнение', en: 'Pick an exercise' },
  historyScopedTitle:    { ru: 'В этом профиле партий пока нет', en: 'Nothing in this profile yet' },
  historyScopedHint:     { ru: 'Сыгранное есть, но за другими упражнениями или другим профилем. Откройте все игры.', en: 'You do have rounds, but under other exercises or another profile. Open all games.' },
  // --- «Рекомендуем сегодня»: три упражнения с причиной, почему именно они (recommend.ts) ---
  recoTitle:        { ru: 'Рекомендуем сегодня', en: 'Recommended today' },
  recoHint:         { ru: 'Три упражнения на сегодня — набор не меняется до завтра', en: 'Three exercises for today — the set stays until tomorrow' },
  recoDoneToday:    { ru: 'Сегодня сыграно', en: 'Played today' },
  recoWhyComeback:  { ru: 'Давно не играли', en: 'Not played in a while' },
  recoWhyGrowth:    { ru: 'Здесь вы растёте', en: 'You are growing here' },
  recoWhyWeakspot: { ru: 'здесь пока слабее всего', en: 'your weakest spot right now' },
  sourcesTitle:     { ru: 'Источники', en: 'Sources' },
  sourcesIntro:     { ru: 'Данные и графика, взятые из открытых источников, — и условия, на которых они используются.', en: 'Data and artwork taken from open sources, and the terms they are used under.' },
  sourceHsk30:      { ru: 'Пиньинь, тоны и уровни для китайских слов. Первоисточник — список Министерства образования КНР.', en: 'Pinyin, tones and levels for Chinese words. Original source: the PRC Ministry of Education word list.' },
  sourceWiktionaryVoice: { ru: 'Живые записи произношения слов: 632 записи на русском, немецком и английском. Читают носители языка — участники Викисловаря и проекта Lingua Libre.', en: 'Real human pronunciation recordings: 632 samples in Russian, German and English, read by native speakers from Wiktionary and the Lingua Libre project.' },
  voiceCreditsTitle: { ru: 'Кто читает слова', en: 'Who reads the words' },
  sourceCburnett:   { ru: 'Векторные шахматные фигуры на доске в упражнении «Доска в уме».', en: 'Vector chess pieces on the board in the “Blind board” exercise.' },
  sourceWiktionaryVoiceName: { ru: 'Записи произношения Викисловаря', en: 'Wiktionary pronunciation recordings' },
  sourceWiktionaryVoiceCredit: { ru: 'Авторы Викисловаря и Lingua Libre — полный список ниже', en: 'Wiktionary and Lingua Libre contributors — full list below' },
  sourceCburnettName: { ru: 'Шахматные фигуры Cburnett', en: 'Cburnett chess pieces' },
  acTypeInhibition:       { ru: 'Удержать руку', en: 'Hold the hand' },
  acTypeTargets:          { ru: 'Мишень или нет', en: 'Target or not' },
  hubPickExercise:        { ru: 'Выбери упражнение', en: 'Pick an exercise' },
  flexibilityGroup:       { ru: 'Гибкость', en: 'Flexibility' },
  flexibilityGroupDesc:   { ru: 'Не залипать на одном признаке', en: 'Do not get stuck on one feature' },
  flexibilityGroupFootnote: { ru: 'Во всех трёх переключаться приходится самому: сигнала «правило сменилось» здесь никто не подаёт.', en: 'In all three you must switch on your own: nobody signals that the rule has changed.' },
  flexibilityGroupIntroDesc: { ru: 'Три пробы, где переключаться надо САМОМУ. В «Закономерностях» ряд объясняется гипотезой, и в какой-то момент она перестаёт работать — надо бросить её, а не подпирать. В «Тройке признаков» карточки различаются по четырём свойствам, и на каждом ходу ищешь по другому. В «Символ-цифре» держишь ключ и раз за разом переходишь между его строками.\n\nЭто не то же самое, что «Переключение задач» и Висконсинский тест: там смену правила задают извне — сигналом или молчанием. Здесь никто ничего не подаёт, и залипание на удобном признаке видно по времени, а не по ошибке.', en: 'Three paradigms where the switching is on you. In Patterns a hypothesis explains the row until it stops working — you must drop it rather than prop it up. In Set the cards differ along four features and each move asks a different one. In Symbol-Digit you hold a key and keep moving between its rows.\n\nThis is not the same as the Switching Task or the Wisconsin test: there the rule change comes from outside, by cue or by silence. Here nobody signals anything, and getting stuck on a convenient feature shows up in your time rather than in an error.' },
  routesGroup:            { ru: 'Маршруты', en: 'Routes' },
  routesGroupDesc:        { ru: 'Проложить путь, который обязан покрыть всё', en: 'Draw a path that must cover everything' },
  routesGroupFootnote:    { ru: 'Обе пробы про одно: почти каждый ход законен сам по себе и заводит в тупик. Выигрывает не тот, кто быстрее тянет линию, а тот, кто просчитал покрытие заранее.', en: 'Both are about the same thing: almost every move is legal on its own and leads to a dead end. It is not the fastest line that wins, but the one who worked out the coverage first.' },
  routesGroupIntroDesc:   { ru: 'Две головоломки на покрытие. В «Точках» пары соединяются линиями, которые не пересекаются и вместе занимают всю сетку. В «Одной линии» надо обойти все рёбра фигуры, ни по одному не пройдя дважды.\n\nМеряется в обеих не аккуратность руки, а расчёт наперёд. Почти любой ход выглядит допустимым в момент, когда его делаешь, и запирает решение через три хода — увидеть это можно только до того, как повёл линию. Тем же занята развилка «Башни», только там переносят предметы, а здесь ведут путь.', en: 'Two coverage puzzles. In Dots you join pairs with lines that never cross and together fill the grid. In One Line you must walk every edge of a figure without repeating one.\n\nNeither measures a steady hand — both measure looking ahead. Almost any move looks legal at the moment you make it and locks the solution three moves later; you can only see that before the line is drawn. The Towers hub does the same job, only there you move objects and here you draw a path.' },
  goalDonePick:           { ru: 'Названные товары убраны — цель взята, остальное можно было оставить', en: 'The named goods are gone — goal met; the rest could stay' },
  goalDoneFree:           { ru: 'Ниша освобождена — цель взята, полки убирать было не нужно', en: 'The niche is free — goal met; the shelves did not need clearing' },
  goalDoneMoves:          { ru: 'Уложились в лимит ходов', en: 'Within the move limit' },
  acTypeChoice:           { ru: 'Выбор из нескольких', en: 'Choice among several' },
  acTypePosner:           { ru: 'Подсказка верная и ложная', en: 'Valid and invalid cue' },
  acTypeAnt:              { ru: 'Три сети внимания разом', en: 'Three attention networks at once' },
  acTypeCpt:              { ru: 'Долгий поток · жать не на всё', en: 'A long stream · do not press on everything' },
  acTypeSwitch:           { ru: 'Правило меняется по сигналу', en: 'The rule changes on a cue' },
  acTypeWcst:             { ru: 'Правило меняется молча', en: 'The rule changes silently' },
  spanTypeListening:      { ru: 'Слова на слух · порядок', en: 'Words by ear · order' },
  spanTypeReading:        { ru: 'Чтение + удержание', en: 'Reading + holding' },
  spanTypeNBack:          { ru: 'Ряд без конца · N шагов назад', en: 'Endless stream · N steps back' },
  spanTypeOperation:      { ru: 'Счёт + удержание', en: 'Arithmetic + holding' },
  chessGroup:             { ru: 'Шахматы', en: 'Chess' },
  chessGroupDesc:         { ru: 'Доска, поля и фигуры: держать позицию в голове и узнавать узор', en: 'Board, squares and pieces: hold the position in your head and recognise the pattern' },
  chessGroupIntroDesc:    { ru: 'Два шахматных упражнения, и тренируют они РАЗНОЕ — поэтому их два, а не одно с переключателем.\n\n«Доска в уме» убирает позицию из виду: цвет полей, маршрут коня, память о расстановке и партия вслепую. Меряется, сколько вы удержали без доски перед глазами.\n\n«Детский мат» оставляет позицию на виду и засекает секундомер. Узор один и тот же — ферзь и слон на f7, — он ЗАУЧЕН, и вопрос не «сможете ли», а «за сколько увидите». Время на позицию сокращается с уровнем с 20 секунд до 4, а с 31-го уровня приходит мат с жертвой в два-три хода.\n\nПозиции взяты из двух источников: свой генератор классических дебютных ловушек и база задач Lichess (CC0) — настоящие детские маты из сыгранных партий, отобранные по рейтингу.', en: 'Two chess exercises, and they train DIFFERENT things — which is why there are two of them rather than one with a toggle.\n\nBoard in Mind takes the position out of sight: square colours, knight routes, position recall and a blindfold game. What is measured is how much you held without a board in front of you.\n\nScholar’s Mate leaves the position in plain sight and starts a stopwatch. The pattern is always the same — queen and bishop on f7 — you already KNOW it, and the question is not whether you can but how fast you see it. Time per position shrinks from 20 seconds to 4, and from level 31 on comes mate with a SACRIFICE in two or three moves.\n\nPositions come from two sources: an in-house generator of classic opening traps and the Lichess puzzle database (CC0) — real scholar’s mates from played games, picked by rating.' },
  wordsWarmupTitle: { ru: 'Словесная зарядка', en: 'Word warm-up' },
  wordsWarmupDesc: { ru: 'Анаграммы, филворды и беглость речи подряд, каждое со своего уровня', en: 'Anagrams, word search and verbal fluency in turn, each from its own level' },
  warmupPlanCount: { ru: 'Подходов: {n}', en: 'Rounds: {n}' },
  chessWarmupTitle: { ru: 'Шахматная зарядка', en: 'Chess warm-up' },
  chessWarmupDesc: { ru: 'Оба упражнения подряд, каждое со своего уровня. Уровни зарядка не двигает', en: 'Both exercises in turn, each from its own level. The warm-up does not move your levels' },
  chessGroupFootnote:     { ru: 'Доска одна, а навыка два. «Доска в уме» убирает позицию из виду и меряет, что вы удержали. «Детский мат» оставляет её на виду и меряет, за сколько секунд вы увидели знакомый узор.', en: 'One board, two skills. Board in Mind takes the position out of sight and measures what you held. Scholar’s Mate leaves it in plain sight and measures how many seconds it takes you to spot a familiar pattern.' },
  sortingGroup: { ru: 'Сортировка', en: 'Sorting' },
  sortingGroupDesc: { ru: 'Разложить по ёмкостям, где место кончается', en: 'Fill containers where space runs out' },
  sortingGroupFootnote: { ru: 'Обе пробы про один дефицит: не в каком порядке класть, а КУДА — свободных мест меньше, чем предметов.', en: 'Both are about one scarcity: not what order to place things in, but WHERE — there are fewer free slots than items.' },
  sortingGroupIntroDesc: { ru: 'Две пробы про один дефицит: не в каком ПОРЯДКЕ класть, а КУДА. В «Сортировке товаров» ниша вмещает от одного до четырёх предметов, и три одинаковых исчезают; в «Переливалке» слой можно лить только на свой цвет и только пока в колбе есть место.\n\nЭтим они отличаются от «Башен», куда просятся по названию. Там ход ограничен ПОРЯДКОМ — больший диск не ложится на меньший, — а места хватает всегда. Здесь наоборот: правило простое, а свободных мест меньше, чем предметов, и почти каждый законный ход сужает будущее. Выигрывает не тот, кто быстро находит, куда влезет, а тот, кто держит в голове, что останется после хода.', en: 'Both are about one scarcity: not what ORDER to place things in, but WHERE. In Goods Sorting a niche holds one to four items and three alike vanish; in Water Sort a layer pours only onto its own colour and only while the tube has room.\n\nThat is what separates them from Towers, where the name suggests they belong. There a move is limited by ORDER — a larger disc never sits on a smaller one — and room never runs out. Here it is the reverse: the rule is simple, but free slots are fewer than items, and almost every legal move narrows the future. The winner is not whoever finds a slot fastest, but whoever holds in mind what will be left after the move.' },
  anagramCrossword: { ru: 'Кроссворд', en: 'Crossword' },
  anagramCrosswordHint: { ru: 'Слова из этих букв вписываются в сетку и пересекаются: найденная буква открывает соседнее слово', en: 'Words from these letters go into a grid and cross: a found letter opens the word beside it' },
  towersGroup:            { ru: 'Башни', en: 'Towers' },
  inhibitionGroup: { ru: "Торможение", en: "Response inhibition" },
  inhibitionGroupDesc: { ru: "Удержать руку, когда она уже пошла", en: "Hold your hand back once it has already started" },
  inhibitionGroupFootnote: { ru: "Здесь нет спора двух признаков — есть готовое движение, которое надо отменить. «Торможение» держит две пробы режимами: не жать на запретное и остановить уже начатое.", en: "There is no clash of two cues here — there is a movement already under way that must be cancelled. Inhibition holds two paradigms as modes: withholding a response, and stopping one already started." },
  towersGroupDesc:        { ru: 'Переложить по правилам, продумав ходы вперёд', en: 'Restack by the rules, planning moves ahead' },
  towersGroupFootnote:    { ru: 'Обе пробы меряют одно: сколько ходов вы удерживаете в голове, прежде чем взяться за первый.', en: 'Both measure the same thing: how many moves you hold in your head before making the first one.' },
  inhibitionGroupIntroDesc: { ru: "Две пробы на одно и то же умение — отменить движение, которое уже пошло. В «Торможении» два режима: не жать на запретный знак и остановить нажатие, когда сигнал «стоп» приходит УЖЕ ПОСЛЕ старта. В пробе Познера подсказка направляет взгляд, и иногда направляет неверно — цена в том, что внимание надо снять с неправильного места и перевести.\n\nЭто не то же, что «Конфликт внимания». Там спорят два признака сразу, и выигрывает тот, кто сузил внимание. Здесь спора нет: есть готовое действие и необходимость его отменить, а помогает обратное — не торопиться с ответом. Поэтому пробы и разведены по разным развилкам.", en: "Two paradigms for one skill: cancelling a movement already under way. Inhibition has two modes — withholding a press on the forbidden sign, and stopping a press when the “stop” signal arrives AFTER you have started. In the Posner task a cue directs your gaze, and sometimes directs it wrongly — the cost is having to pull attention off the wrong place and move it.\n\nThis is not the same as Attention Conflict. There, two cues clash at once and narrowing attention wins. Here there is no clash: an action is already launched and must be cancelled, and the opposite helps — not rushing the answer. That is why the two live in separate hubs." },
  towersGroupIntroDesc:   { ru: 'Две классические пробы на планирование. В ханойской башне диски переносят между стержнями, и больший нельзя класть на меньший. В башне Лондона шарики переставляют между колышками разной высоты, чтобы получить заданную картинку за отведённое число ходов.\n\nМеряется в обеих одно: сколько ходов человек удерживает в голове ДО первого движения. Тот, кто хватается за первый попавшийся ход, упирается в тупик и теряет ходы на возврат; тот, кто просчитал цепочку, идёт напрямую. Это и есть планирование в чистом виде — без языка, без памяти на факты, без скорости.', en: 'Two classic planning paradigms. In the Tower of Hanoi you move disks between pegs, and a larger one may never sit on a smaller. In the Tower of London you rearrange balls across pegs of different heights to match a target picture within a move limit.\n\nBoth measure the same thing: how many moves you hold in your head BEFORE the first one. Grab the nearest move and you hit a dead end and spend moves undoing it; work out the chain and you go straight there. That is planning in its pure form — no language, no memory for facts, no speed.' },
  languagesGroup:         { ru: 'Языки', en: 'Languages' },
  languagesGroupDesc:     { ru: 'Память на слово и память на его звучание', en: 'Memory for a word and memory for how it sounds' },
  languagesGroupFootnote: { ru: 'Две стороны чужого языка тренируются по-разному: словарь — глазами, произношение — ухом. Поэтому здесь два входа, а не общий список.', en: 'The two sides of a foreign language train differently: vocabulary by eye, pronunciation by ear. Hence two doors rather than one flat list.' },
  languagesGroupIntroDesc: { ru: 'Чужой язык держится на двух разных памятях. Первая — на слово: узнать его, вспомнить без подсказки, достать из головы за секунду. Вторая — на звучание: услышать разницу между близкими звуками, удержать её и повторить.\n\nОни не заменяют друг друга. Можно знать тысячу слов и не разобрать беглую речь; можно ставить произношение и не иметь чем говорить. Поэтому здесь два входа: «Слова» и «Слух».', en: 'A foreign language rests on two different memories. One is for the word: recognising it, recalling it unaided, pulling it out in a second. The other is for sound: hearing the difference between close phonemes, holding it, reproducing it.\n\nNeither replaces the other. You can know a thousand words and not follow fluent speech; you can polish pronunciation and have nothing to say. Hence two doors: Words and Hearing.' },
  visualMemoryGroup: { ru: 'Зрительная память', en: 'Visual Memory' },
  visualMemoryGroupDesc: { ru: 'Запомнить увиденное и воспроизвести', en: 'Hold what you saw and put it back' },
  visualMemoryGroupFootnote: { ru: 'Порядок по весу: матрица и пары — короткие заходы, «Доска в уме» заметно тяжелее и требует держать расстановку целиком.', en: 'Ordered by weight: matrix and pairs are short runs; the blind board is markedly heavier and asks you to hold a whole position.' },
  visualMemoryGroupIntroDesc: {
    ru: 'Три пробы на одно: увидеть, удержать и вернуть увиденное. Матрица памяти показывает вспышку клеток и просит повторить рисунок; парные картинки требуют помнить, что где лежало; «Доска в уме» держит целую шахматную позицию, которая скрылась под одинаковыми фишками.\n\nЗрительная память короткая и ёмкая: картинку можно «сфотографировать» целиком, но она тает за секунды, если её не проговорить или не связать со смыслом. Отсюда порядок внутри развилки — от коротких заходов к тяжёлому.',
    en: 'Three takes on one thing: see it, hold it, put it back. Memory matrix flashes cells and asks for the pattern; picture pairs require remembering what lay where; the blind board holds a whole chess position that vanished under identical tokens.\n\nVisual memory is short and capacious: a picture can be "photographed" whole, yet it melts within seconds unless named or tied to meaning. Hence the order inside the hub — from short runs to the heavy one.',
  },
  mnemonicsGroup: { ru: 'Мнемотехники', en: 'Mnemonics' },
  mnemonicsGroupDesc: { ru: 'Привязать новое к тому, что уже помнишь', en: 'Tie the new to what you already know' },
  mnemonicsGroupFootnote: { ru: 'Общий приём: новое запоминается не само по себе, а сцепкой с уже известным — местом, лицом, словом, образом.', en: 'The shared trick: the new is remembered not on its own but hooked to the known — a place, a face, a word, an image.' },
  mnemonicsGroupIntroDesc: {
    ru: 'Четыре техники одного приёма: новое цепляется к уже известному. «Мнемотехники» учат превращать список в образы; «Дворец памяти» раскладывает их по знакомому маршруту; «Лица и имена» привязывают имя к черте лица; «Пары слов» связывают два слова так, чтобы одно вытягивало другое.\n\nПамять плохо держит одиночное и хорошо — связанное. Поэтому запоминают не усилием, а сцепкой: место, лицо, слово, образ. Все четыре тренируют именно её.',
    en: 'Four techniques of one trick: the new gets hooked to the known. Mnemonics turn a list into images; the Memory Palace lays them along a familiar route; Faces and Names ties a name to a feature; Word Pairs link two words so one pulls the other.\n\nMemory holds isolated things badly and connected things well. So you remember not by effort but by hook: a place, a face, a word, an image. All four train exactly that.',
  },
  countingGroup: { ru: 'Счёт', en: 'Counting' },
  countingBlockEstimate: { ru: 'Вычисление и оценка', en: 'Calculate and estimate' },
  countingBlockPlacement: { ru: 'Расстановка на поле', en: 'Placement puzzles' },
  countingBlockOther: { ru: 'Отдельные игры', en: 'Standalone games' },
  countingGroupShade: { ru: 'Закрась по подсказкам', en: 'Shade by Clues' },
  countingGroupPartition: { ru: 'Раздели поле', en: 'Divide the Grid' },
  countingGroupDesc: { ru: 'Числа в уме: пересчёт, прикидка, скорость', en: 'Numbers in the head: counting, estimating, speed' },
  countingGroupFootnote: { ru: 'Разные подходы к одному навыку: удержать число, прикинуть, посчитать быстро, разложить на слагаемые, продолжить ряд.', en: 'Different takes on one skill: hold a number, estimate, count fast, split into parts, continue a series.' },
  // 07.10.2026 — развилка «Релаксация» (b271f702).
  allForks: { ru: 'Все развилки', en: 'All hubs' },
  relaxationGroup: { ru: 'Релаксация', en: 'Relaxation' },
  relaxationGroupDesc: { ru: 'Дыхание, глаза, пауза — короткий отдых для головы', en: 'Breathing, eyes, a pause — a short rest for the mind' },
  relaxationGroupFootnote: { ru: 'Здесь ничего не меряется и не оценивается: это передышка между тренировками, а не проба.', en: 'Nothing is measured or scored here: this is a break between workouts, not a test.' },
  wordsGroup: { ru: 'Слова', en: 'Words' },
  wordsGroupDesc: { ru: 'Словарь и извлечение слова из памяти', en: 'Vocabulary and pulling a word out of memory' },
  wordsGroupFootnote: { ru: 'От узнавания слова до извлечения его из памяти без подсказки — по нарастанию усилия.', en: 'From recognising a word to pulling it out unaided — in order of effort.' },
  hearingGroup: { ru: 'Слух', en: 'Hearing' },
  hearingGroupDesc: { ru: 'Задание звучит: различить, повторить, назвать тон', en: 'The task is heard: tell apart, repeat, name the tone' },
  hearingGroupFootnote: { ru: 'Почти всем нужен голос в системе: без него упражнение честно говорит об этом и не притворяется. Ритму и высоте голос не нужен — там звучат тоны.', en: 'Most of them need a system voice: without one the exercise says so instead of pretending. Rhythm and pitch need none — those are tones.' },
  searchGroup: { ru: 'Поиск глазами', en: 'Visual Search' },
  searchGroupDesc: { ru: 'Найти нужное среди похожего', en: 'Find the one among the many' },
  searchGroupFootnote: { ru: 'Общее у всех: цель известна заранее, трудность — в том, что рядом лежит похожее.', en: 'What they share: you know what you are looking for; the difficulty is everything similar lying next to it.' },
  riskGroup: { ru: 'Решения под риском', en: 'Decisions Under Risk' },
  riskGroupDesc: { ru: 'Выбор, когда исход неизвестен', en: 'Choosing when the outcome is unknown' },
  riskGroupFootnote: { ru: 'Три классические пробы: рискнуть ещё раз, распознать невыгодную колоду, заметить смену правила.', en: 'Three classic paradigms: push your luck, spot the bad deck, notice the rule change.' },
  trackerStepwise:        { ru: 'Двигать шагами по кнопке', en: 'Move step by step, by button' },
  // Вид шаров в трекере объектов (05.09.2026). Названия короткие: под ними стоит
  // сама картинка шара, и подпись здесь — опора для голосового доступа, а не
  // объяснение. Фактуру выбирают глазами.
  ballStyleTitle: { ru: 'Вид шаров', en: 'Ball look' },
  // «Детский мат» — этюды на скорость (просьба Дениса 05.09.2026).
  scholarsMate:        { ru: 'Детский мат', en: 'Scholar’s mate' },
  scholarsMateDesc:    { ru: 'Заученный узор на скорость: меряется не «сможешь ли», а за сколько увидишь. Начинается с детского мата, дальше приходят соседние — ферзь при коне, мат слоном, удушающий, мат дурака. Время на позицию падает с 20 секунд до 4.', en: 'A memorised pattern against the clock: what is measured is not whether you can, but how fast you see it. It starts with the scholar’s mate, then neighbouring ones arrive — queen with a knight, bishop mate, smothered mate, fool’s mate. Time per position drops from 20 seconds to 4.' },
  scholarsMateIntroDesc: { ru: "Один и тот же узор: ферзь и слон бьют на f7 — у чёрных на f2. Тапни фигуру, потом клетку; ход один, время на него идёт полосой сверху. Дальше по лестнице времени меньше, а позиции приходят из настоящих партий; под конец — маты с жертвой: сначала отдаёшь фигуру, потом ставишь мат. Звёзды идут за СКОРОСТЬ, а не за число решённых: узор вы и так знаете.", en: "One and the same pattern: queen and bishop strike f7 — f2 for Black. Tap a piece, then a square; one move, and the bar on top is your time. Higher up the ladder there is less time and the positions come from real games; at the end come mates with a sacrifice: give up a piece first, then mate. Stars are for SPEED, not for how many you solved — you know the pattern already." },
  scholarsMateAsk:     { ru: 'Поставь мат в один ход', en: 'Mate in one' },
  scholarsDefendAsk:   { ru: 'Грозит мат — защитись', en: 'Mate is threatened — defend' },
  scholarsThreatAsk:   { ru: 'Грозит ли мат следующим ходом?', en: 'Is mate threatened next move?' },
  scholarsSacrificeAsk:{ ru: 'Мат с жертвой — начни', en: 'Mate with a sacrifice — begin' },
  scholarsMotifQueenKnight: { ru: 'Ферзь при коне', en: 'Queen with a knight' },
  scholarsMotifBishopF7:  { ru: 'Матует слон', en: 'Bishop mates' },
  scholarsMotifQueenAlone: { ru: 'Ферзь без поддержки', en: 'Queen unsupported' },
  scholarsMotifFool:      { ru: 'Мат дурака', en: 'Fool’s mate' },
  scholarsMotifKnight:    { ru: 'Мат конём в дебюте', en: 'Knight mate in the opening' },
  scholarsMotifSmothered: { ru: 'Удушающий мат', en: 'Smothered mate' },
  scholarsNewMotif:       { ru: 'Новый узор', en: 'New pattern' },
  scholarsMotif_backRankMate: { ru: 'Мат по последней горизонтали', en: 'Back-rank mate' },
  scholarsMotif_pillsburysMate: { ru: 'Мат Пильсбери', en: 'Pillsbury’s mate' },
  scholarsMotif_operaMate: { ru: 'Оперный мат', en: 'Opera mate' },
  scholarsMotif_epauletteMate: { ru: 'Эполетный мат', en: 'Epaulette mate' },
  scholarsMotif_cornerMate: { ru: 'Угловой мат', en: 'Corner mate' },
  scholarsMotif_hookMate: { ru: 'Мат крюком', en: 'Hook mate' },
  scholarsMotif_swallowstailMate: { ru: 'Ласточкин хвост', en: 'Swallow’s tail mate' },
  scholarsMotif_arabianMate: { ru: 'Арабский мат', en: 'Arabian mate' },
  scholarsMotif_anastasiaMate: { ru: 'Мат Анастасии', en: 'Anastasia’s mate' },
  scholarsMotif_morphysMate: { ru: 'Мат Морфи', en: 'Morphy’s mate' },
  scholarsMotif_bodenMate: { ru: 'Мат Бодена', en: 'Boden’s mate' },
  scholarsMotif_doubleBishopMate: { ru: 'Мат двух слонов', en: 'Double bishop mate' },
  scholarsMotif_dovetailMate: { ru: 'Голубиный хвост', en: 'Dovetail mate' },
  scholarsMotif_killBoxMate: { ru: 'Мат «коробка»', en: 'Kill box mate' },
  scholarsMotif_vukovicMate: { ru: 'Мат Вуковича', en: 'Vukovic mate' },
  scholarsMotif_balestraMate: { ru: 'Балестра', en: 'Balestra mate' },
  scholarsMotif_triangleMate: { ru: 'Треугольный мат', en: 'Triangle mate' },
  scholarsMotif_blindSwineMate: { ru: 'Мат «слепые свиньи»', en: 'Blind swine mate' },
  scholarsPickMotif:      { ru: 'Отработать один узор', en: 'Drill a single pattern' },
  scholarsPickMotifHint:  { ru: 'Выбери мат — и он пойдёт подряд, без лестницы и без примеси других', en: 'Pick a mate and it comes one after another, with no ladder and nothing else mixed in' },
  scholarsSacrificeMode:  { ru: 'Мат с жертвой', en: 'Mate with a sacrifice' },
  scholarsSacrificeModeHint: { ru: 'Отдать фигуру, вскрыть поле и доиграть до мата — в два-три хода', en: 'Give up a piece, open the square and play it out to mate — in two or three moves' },
  scholarsFlow:           { ru: 'Поток · 10 мин', en: 'Flow · 10 min' },
  scholarsFlowHint:       { ru: 'Без перерывов и уровней: позиции идут подряд, пока не кончится время', en: 'No breaks, no levels: positions keep coming until time runs out' },
  scholarsBank:        { ru: 'Позиций в наборе: {n}', en: 'Positions in the set: {n}' },
  scholarsMedian:      { ru: 'Медиана', en: 'Median' },
  scholarsUsually:     { ru: 'за {n} подходов', en: 'over {n} runs' },
  scholarsBest:        { ru: 'Верно было', en: 'Correct was' },
  // Да/нет для вопроса «грозит ли мат»: общих ключей в словаре нет.
  // ⚠️ `с` и `Время вышло` НЕ заводим — они уже есть как secShort и timeIsUp;
  // гейт дублей это ловит, и правильно: два ключа с одним текстом расходятся
  // при переводе, и в одном месте останется старая формулировка.
  ballGlossy:     { ru: 'Глянцевые',      en: 'Glossy' },
  ballGlass:      { ru: 'Стеклянные',     en: 'Glass' },
  ballFluffy:     { ru: 'Пушистые',       en: 'Fluffy' },
  ballMatte:      { ru: 'Матовые',        en: 'Matte' },
  ballChrome:     { ru: 'Хромовые',       en: 'Chrome' },
  ballJelly:      { ru: 'Желейные',       en: 'Jelly' },
  ballNeon:       { ru: 'Неоновые',       en: 'Neon' },
  ballStone:      { ru: 'Каменные',       en: 'Stone' },
  ballBubble:     { ru: 'Мыльный пузырь', en: 'Soap bubble' },
  trackerStepwiseOffered: { ru: 'В системе включено «уменьшить движение». Здесь движение — само упражнение, поэтому оно идёт как обычно; пошаговый режим можно включить галочкой выше.', en: 'Your system has “reduce motion” on. Here motion is the exercise itself, so it runs as usual; the step-by-step mode is the checkbox above.' },
  srsTyping:              { ru: 'Печатать', en: 'Type it' },
  srsTypingHint:          { ru: 'Опечатка не пускает дальше — исправьте её', en: 'A typo blocks the way — fix it to go on' },
  srsTypingTask:          { ru: 'Напечатайте перевод целиком', en: 'Type the translation in full' },
  srsTypingNeedsKeyboard: { ru: 'Режим «Печатать» доступен там, где есть настоящая клавиатура: он тренирует извлечение из памяти вместе с набором вслепую, а на экранной клавиатуре это было бы другое упражнение.', en: '“Type it” needs a real keyboard: it trains recall together with touch typing, and on an on-screen keyboard that would be a different exercise.' },
  dictation:          { ru: 'Диктант', en: 'Dictation' },
  dictationDesc:      { ru: 'Фраза звучит — вы печатаете её целиком', en: 'A phrase is read out — you type it in full' },
  dictationConfigDesc:{ ru: 'Фраза звучит, но на экране её нет. Печатайте по памяти на слух: опечатка не пускает дальше, прослушать можно сколько угодно раз.', en: 'The phrase is spoken but not shown. Type it by ear: a typo blocks the way, and you may replay as often as you like.' },
  dictationTask:      { ru: 'Наберите то, что услышали', en: 'Type what you heard' },
  /*
   * 🎓 РАЗБОР «ДИКТАНТА» (30.09.2026): диктовать себе кусками. {c} — кусок фразы уровня по два-три слова
   * (у китайского — по четыре знака), {i} — его номер.
   */
  teachDictIntro: { ru: 'Фразу целиком в голове не удержать — её диктуют себе кусками. Услышали всю, разбили на куски по два-три слова, набираете кусок за куском.', en: 'A whole phrase will not stay in your head — you dictate it to yourself in pieces. Hear it all, split it into pieces of two or three words, type piece by piece.' },
  teachDictListen: { ru: 'Сначала слушайте фразу целиком, ничего не набирая.', en: 'First listen to the whole phrase without typing anything.' },
  teachDictChunk: { ru: 'Кусок {i}: «{c}». Проговорите его про себя — и наберите.', en: 'Piece {i}: “{c}”. Say it to yourself — then type it.' },
  teachDictStuck: { ru: 'Застряли на знаке — переслушайте фразу, а не перебирайте буквы: ввод всё равно стоит, пока знак не верный.', en: 'Stuck on a character? Replay the phrase instead of trying letters: the input will not move until the character is right.' },
  teachDictDone: { ru: 'Так и пишите: услышали целиком → разбили на куски → диктуете себе кусок за куском.', en: 'Write it the same way: hear it whole → split it into pieces → dictate to yourself piece by piece.' },
  dictationHint:      { ru: 'Ненабранное скрыто точками — это диктант, а не списывание', en: 'Untyped characters stay dotted — this is dictation, not copying' },
  dictationNeedsKeyboard: { ru: 'Нужна настоящая клавиатура: упражнение сводит скорость слуха и набора, а на экранной клавиатуре это другая задача.', en: 'A real keyboard is required: the exercise matches listening speed to typing speed, and on an on-screen keyboard that is a different task.' },
  chineseTones:      { ru: 'Тоны китайского', en: 'Chinese Tones' },
  chineseTonesShort: { ru: 'Тоны', en: 'Tones' },
  chineseTonesDesc:  { ru: 'Слышите слог — определяете тон', en: 'Hear a syllable, name its tone' },
  ctConfigDesc:      { ru: 'В китайском тон — это смысл: mā «мама», mà «ругать». Звучит слог — вы отвечаете, какой в нём тон. Дальше — слог целиком.', en: 'In Chinese the tone is the meaning: mā “mother”, mà “to scold”. A syllable is played — you name its tone. Later, the whole syllable.' },
  ctPickTone:        { ru: 'Какой тон прозвучал?', en: 'Which tone did you hear?' },
  ctPickPinyin:      { ru: 'Какой слог прозвучал?', en: 'Which syllable did you hear?' },
  ctTone:            { ru: 'тон', en: 'tone' },
  /*
   * 🎓 РАЗБОР «ТОНОВ КИТАЙСКОГО» (30.09.2026): слушать движение голоса. {zh} {py} — слово из банка
   * игры, {a}/{b} — пара второго и третьего тона одного слога.
   */
  teachZhIntro: { ru: 'Слушайте не слог, а ДВИЖЕНИЕ голоса. Один и тот же слог в четырёх тонах — четыре разных слова.', en: 'Listen not to the syllable but to how the voice MOVES. One syllable in four tones is four different words.' },
  teachZhTone1: { ru: 'Тон 1 — {zh} {py}: голос ровный и высокий, как протяжная нота.', en: 'Tone 1 — {zh} {py}: the voice stays high and level, like a held note.' },
  teachZhTone2: { ru: 'Тон 2 — {zh} {py}: голос идёт снизу вверх, как в переспросе «а?».', en: 'Tone 2 — {zh} {py}: the voice rises, as in a puzzled “huh?”.' },
  teachZhTone3: { ru: 'Тон 3 — {zh} {py}: голос проваливается вниз и немного поднимается — самый низкий из четырёх.', en: 'Tone 3 — {zh} {py}: the voice dips and rises a little — the lowest of the four.' },
  teachZhTone4: { ru: 'Тон 4 — {zh} {py}: голос резко падает сверху вниз, как в коротком «нет!».', en: 'Tone 4 — {zh} {py}: the voice drops sharply from high to low, like a curt “no!”.' },
  teachZhPair23: { ru: 'Второй и третий легко спутать: оба кончаются подъёмом. Разница в начале: {a} {pa} сразу идёт вверх, {b} {pb} сначала уходит вниз.', en: 'Tones 2 and 3 are easy to mix up: both end by rising. The difference is at the start: {a} {pa} goes up right away, {b} {pb} first goes down.' },
  teachZhDone: { ru: 'Так и отвечайте: услышали слог — представьте его линию: ровная, вверх, яма или вниз.', en: 'Answer the same way: hear the syllable, picture its line — level, up, dip or down.' },
  recoWhyBranch:    { ru: 'Этой ветке достаётся меньше всего', en: 'This branch gets the least practice' },
  recoWhyFresh:     { ru: 'Новое в приложении', en: 'New in the app' },
  recoWhyCalm:      { ru: 'Под вечер — без гонки', en: 'For the evening — no rush' },
  recoWhyStart:     { ru: 'С чего начать', en: 'A good place to start' },
  brLongExhaleWhy:     { ru: 'Так и задумано: выдох длиннее вдоха — именно это замедляет пульс', en: 'By design: the exhale is longer than the inhale — that is what slows your pulse' },
  brSwitchToBox:       { ru: 'Хочу поровну — квадрат 4-4-4-4', en: 'Prefer even — box 4-4-4-4' },
  pauseSetupTitle: { ru: 'Настройте короткую практику', en: 'Set up a short practice' },
  pauseExperiencedOnly: { ru: 'Только для уже освоенной техники', en: 'For an already learned technique only' },
  pauseWarningsTitle: { ru: 'Перед началом', en: 'Before you start' },
  pausePracticeComplete: { ru: 'Практика завершена', en: 'Practice complete' },
  wcstRuleShifted: { ru: '↻ Правило только что сменилось — эту ошибку угадать было нельзя, так и находят новое', en: '↻ The rule just changed — this error was unavoidable, that is how you find the new one' },
  petTrainingsDone:    { ru: 'Тренировок: {n}', en: 'Trainings: {n}' },
  petUntilNextStage:   { ru: 'до стадии «{stage}» ещё {n}', en: '{n} more to reach “{stage}”' },
  petUntilNextLevel:   { ru: 'до нового уровня ещё {n}', en: '{n} more to the next level' },
  // ⚠️ Публичный тон (Денис 28.08): в текстах для игрока — «отзывы», не «репорты».
  fixedByYourReport:     { ru: 'Починили по твоим отзывам', en: 'Fixed from your reports' },
  // Благодарность стоит ПЕРВОЙ строкой блока. Раньше она была последней — и на
  // телефоне уезжала за край экрана: человек видел свою цитату и сухое «сделали
  // то-то», а «спасибо» не видел вообще (скрин от Вали, v1.170).
  thanksForReports:      { ru: 'Спасибо за твои сообщения — они помогают нам улучшать PsyGames', en: 'Thank you for your messages — they help us improve PsyGames' },
  fixedInThisUpdate: { ru: 'Исправлено в этом обновлении', en: 'Fixed in this update' },
  andMoreFixed: { ru: '…и ещё {n} по твоим прошлым отзывам', en: '…and {n} more from your earlier reports' },
  voiceRecord:     { ru: '🎤 Записать голосом', en: '🎤 Record a voice note' },
  voiceStop:       { ru: 'Стоп', en: 'Stop' },
  voiceAttached:   { ru: 'Запись прикреплена', en: 'Voice note attached' },
  voiceDenied:     { ru: 'Микрофон недоступен — напиши текстом, это тоже работает', en: 'No microphone access — just type it, that works too' },
  skipGameNamed:     { ru: 'Пропустить:', en: 'Skip:' },
  skipStep:          { ru: 'Пропустить игру', en: 'Skip this game' },
  skipReasonTitle:   { ar: 'Skip task', de: 'Skip task', en: 'Skip task', es: 'Skip task', fr: 'Skip task', hi: 'Skip task', it: 'Skip task', ja: 'Skip task', ko: 'Skip task', pt: 'Skip task', ru: 'Пропустить задание', zh: 'Skip task' },
  skipReasonMessage: { ar: 'Why do you want to skip? This helps us pick better tasks.', de: 'Why do you want to skip? This helps us pick better tasks.', en: 'Why do you want to skip? This helps us pick better tasks.', es: 'Why do you want to skip? This helps us pick better tasks.', fr: 'Why do you want to skip? This helps us pick better tasks.', hi: 'Why do you want to skip? This helps us pick better tasks.', it: 'Why do you want to skip? This helps us pick better tasks.', ja: 'Why do you want to skip? This helps us pick better tasks.', ko: 'Why do you want to skip? This helps us pick better tasks.', pt: 'Why do you want to skip? This helps us pick better tasks.', ru: 'Почему хочешь пропустить? Это поможет подобрать задания.', zh: 'Why do you want to skip? This helps us pick better tasks.' },
  skipReasonTooHard: { ar: 'Too hard', de: 'Too hard', en: 'Too hard', es: 'Too hard', fr: 'Too hard', hi: 'Too hard', it: 'Too hard', ja: 'Too hard', ko: 'Too hard', pt: 'Too hard', ru: 'Слишком сложно', zh: 'Too hard' },
  skipReasonDidNotUnderstand: { ar: 'Didn\'t understand the rules', de: 'Didn\'t understand the rules', en: 'Didn\'t understand the rules', es: 'Didn\'t understand the rules', fr: 'Didn\'t understand the rules', hi: 'Didn\'t understand the rules', it: 'Didn\'t understand the rules', ja: 'Didn\'t understand the rules', ko: 'Didn\'t understand the rules', pt: 'Didn\'t understand the rules', ru: 'Не понял правила', zh: 'Didn\'t understand the rules' },
  warmupReplaceGame: { ru: 'Другая игра', en: 'Another game' },
  warmupNoReplacement: { ru: 'Нет другой игры этого класса.', en: 'No other game of this type is available.' },
  warmupSkipFailed: { ar: 'تعذّر تخطّي اللعبة. حاول مرة أخرى.', de: 'Das Spiel konnte nicht übersprungen werden. Versuche es erneut.', en: 'Couldn’t skip this game. Try again.', es: 'No se pudo saltar el juego. Inténtalo de nuevo.', fr: 'Impossible de passer ce jeu. Réessayez.', hi: 'इस खेल को छोड़ा नहीं जा सका। फिर से कोशिश करें।', it: 'Impossibile saltare il gioco. Riprova.', ja: 'このゲームをスキップできませんでした。もう一度お試しください。', ko: '이 게임을 건너뛸 수 없습니다. 다시 시도해 주세요.', pt: 'Não foi possível pular este jogo. Tente novamente.', ru: 'Не удалось пропустить игру. Попробуйте ещё раз.', zh: '无法跳过此游戏。请重试。' },
  stopComplex:       { ru: 'Остановить', en: 'Stop the set' },
  warmupStopAsk:     { ru: 'Остановить зарядку? Сыграно {n} из {m}', en: 'Stop the warm-up? Played {n} of {m}' },
  warmupStopKeep:    { ru: 'Продолжить зарядку', en: 'Keep going' },
  skippedNamed:      { ru: 'Пропущено', en: 'Skipped' },
  setTimeUpTitle: { ru: '⏱ Время вышло — сет тут был', en: '⏱ Time is up — there was a SET' },
  setTimeUpBody: { ru: 'Подсвечен один из сетов, которые были на столе. Сет есть на КАЖДОЙ доске — игра не раздаёт поля без решения', en: 'One of the SETs that was on the table is highlighted. Every board has at least one — the game never deals an unsolvable table' },
  bridgeJustPlayed: { ru: '✓ Сыграно', en: '✓ Played' },
  petAdviceTitle: { ru: 'Совет Синапса', en: 'Synapse suggests' },
  petAdviceBody: { ru: 'Слабее всего — {skill}. Поиграй в «{game}», чтобы подтянуть эту шкалу', en: 'Your weakest is {skill}. Play “{game}” to pull that bar up' },
  a11yCard:        { ru: 'Карточка', en: 'Card' },
  a11yWrong:       { ru: 'Неверно', en: 'Wrong' },
  a11yPet:         { ru: 'Питомец Синапс', en: 'Synapse the pet' },
  a11yMenu:        { ru: 'Меню', en: 'Menu' },
  shape_circle:    { ru: 'круг', en: 'circle' },
  shape_square:    { ru: 'квадрат', en: 'square' },
  shape_triangle:  { ru: 'треугольник', en: 'triangle' },
  shape_star:      { ru: 'звезда', en: 'star' },
  shape_cross:     { ru: 'крест', en: 'cross' },
  fill_solid:      { ru: 'сплошная', en: 'solid' },
  fill_striped:    { ru: 'штриховка', en: 'striped' },
  fill_open:       { ru: 'контур', en: 'outline' },
  color_purple:    { ru: 'Фиолетовый', en: 'Purple' },

  brDimHint: { ru: '💡 Перед сном убавьте яркость экрана — так проще заснуть', en: '💡 Before sleep, dim your screen — it helps you fall asleep' },
  warmupStepOf: { ru: 'Игра {n} из {m}', en: 'Game {n} of {m}' },
  // Вопрос на мосту, когда обещанное время вышло, а подходы остались (09.09.2026).
  // Длина зарядки задана ПОДХОДАМИ, минуты — оценка; у медленного темпа они
  // расходятся. Не обрываем и не молчим — спрашиваем один раз за комплекс.
  /**
   * 🔴 РЕЖИМ БИЛИНГВО В САМОМ УПРАЖНЕНИИ. Правка Дениса 09.09.2026: зарядка —
   * финал, а режим нужен там, где ищут перевод. Подпись НЕ называет языки:
   * пара считается от интерфейса, и на английской локали она другая.
   */
  bilingualMode: { ru: 'Два языка сразу', en: 'Two languages at once' },
  bilingualModeDesc: { ru: '{a} и {b} вперемешку, русский — опора. Ошибок будет больше: так и задумано', en: '{a} and {b} mixed together, your own language stays the anchor. Expect more mistakes — that is the point' },
  warmupOvertime: { ru: 'Обещанные {m} мин вышли. Осталось подходов: {n}', en: 'The {m} min are up. Rounds left: {n}' },
  warmupNextGame: { ru: 'Следующая игра', en: 'Next game' },
  warmupFinish: { ru: 'Завершить комплекс', en: 'Finish the set' },
  setGotIt: { ru: 'Понятно', en: 'Got it' },
  setHintBtn: { ru: 'Подсказка', en: 'Hint' },
  // SET: разбор примера «что такое SET». Длинный методический текст, который до
  // 19.08.2026 существовал только на двух языках прямо в разметке экрана.
  setExampleTitle: { ru: 'Пример: что такое SET', en: 'Example: what is a SET' },
  setExampleValid: { ru: '✓ SET: форма и заливка одинаковые у всех, цвет и число — у всех разные', en: '✓ SET: shape and fill are the same on all, color and count all differ' },
  setExampleInvalid: { ru: '✗ Не SET: цвет совпал только у двух (два красных и фиолетовый)', en: '✗ Not a SET: color matches on only two cards (two red, one purple)' },
  setExampleNote: { ru: 'Каждый из 4 признаков (форма, цвет, заливка, число) должен быть либо одинаковым у всех трёх карт, либо разным у всех трёх.', en: 'Each of the 4 features (shape, color, fill, count) must be either the same on all three cards or different on all three.' },
  setTipsTitle: { ru: 'Как искать SET', en: 'How to hunt for a SET' },
  setTip1: { ru: 'Возьми любые две карты — они всегда начало сета. Пойми, какая третья их завершает (одинаковые признаки → такой же, разные → третий вариант), и поищи её на поле.', en: 'Pick any two cards — they always start a SET. Work out which third card completes them (same features → the same, different → the third option) and look for it.' },
  setTip2: { ru: 'Если какой-то признак совпал ровно у двух карт из трёх — это точно не SET.', en: 'If any feature matches on exactly two of the three cards — it is never a SET.' },
  setTip3: { ru: 'Начни с редкого: мало квадратов или полосок на поле — проверь тройки с ними первыми.', en: 'Start with what is rare: few squares or striped cards on the board — test triples with them first.' },
  whatsNewTitle: { ru: 'Что нового', en: 'What’s new' },
  versionHistory: { ru: 'Что нового · история версий', en: 'What’s new · version history' },
  updCheckBtn: { ru: 'Проверить обновления', en: 'Check for updates' },
  updLatest: { ru: 'У тебя последняя версия', en: 'You are on the latest version' },
  updAvailable: { ru: 'Доступно обновление', en: 'Update available' },
  updAvailableBody: { ru: 'Вышла новая версия — скачать сейчас?', en: 'A new version is out — download now?' },
  updDownload: { ru: 'Скачать', en: 'Download' },
  updLater: { ru: 'Позже', en: 'Later' },
  updCheckFailed: { ru: 'Не удалось проверить (нет сети?)', en: 'Check failed (offline?)' },
  petFeed: { ru: 'Угостить', en: 'Feed' },
  petFedToday: { ru: 'Сыт и доволен', en: 'Fed and happy' },
  petLook_hungry: { ru: 'Отощал — давно не кормили', en: 'Thin — not fed for a while' },
  petLook_overfed: { ru: 'Перекормлен', en: 'Overfed' },
  petLook_dirty: { ru: 'Пора помыть — неделя без мытья', en: 'Needs a wash — a week unwashed' },
  petLook_lonely: { ru: 'Скучает — неделя без тренировки', en: 'Lonely — a week without training' },
  petLook_neglected: { ru: 'Заброшен — две недели без тренировок', en: 'Neglected — two weeks without training' },
  petRename: { ru: 'Переименовать питомца', en: 'Rename pet' },
  petWash: { ru: 'Помыть', en: 'Wash' },
  petWashedToday: { ru: 'Чистый', en: 'All clean' },
  petStroke: { ru: 'Погладить', en: 'Pet' },
  petPlay: { ru: 'Поиграть', en: 'Play' },
  petSkinAuto: { ru: 'Авто', en: 'Auto' },
  shopPetSection: { ru: '🐾 Для питомца — аксессуары Синапса (надеваются глобально)', en: '🐾 For the pet — Synapse accessories (equipped globally)' },
  cosName_pet_bow: { ru: 'Бантик', en: 'Bow' },
  // Отдельный предмет на шею — бантик остался заколкой на голове.
  cosName_pet_bow_tie: { ru: 'Бабочка', en: 'Bow tie' },
  cosName_pet_party_hat: { ru: 'Праздничный колпак', en: 'Party hat' },
  cosName_pet_glasses: { ru: 'Умные очки', en: 'Smart glasses' },
  cosDesc_pet_generic: { ru: 'Аксессуар гуляющего питомца — виден на всех экранах', en: 'Accessory for the walking pet — visible on every screen' },
  shop: { ru: 'Магазин', en: 'Shop' },
  dailyChallenge: { ru: 'Вызов дня', en: 'Daily challenge' },

  // Settings — перенос прогресса, коды, тумблеры
  copied: { ru: 'Скопировано', en: 'Copied' },
  copyManually: { ru: 'Выдели код и скопируй вручную', en: 'Select and copy manually' },
  importDoneMsg: { ru: 'Перенесено {n} записей. Перезапусти приложение, чтобы увидеть прогресс.', en: 'Imported {n} entries. Restart the app to see your progress.' },
  importFailedTitle: { ru: 'Не вышло', en: 'Failed' },
  importFailedBody: { ru: 'Код повреждён или пустой. Скопируй его целиком.', en: 'Code is invalid or empty. Copy it fully.' },
  backupRestoredMsg: { ru: 'Восстановлено {n} записей. Перезапусти приложение чтобы данные применились.', en: 'Restored {n} records. Restart the app to apply the data.' },
  exercisesInProfile: { ru: '{n} тренажёров в этом профиле', en: '{n} exercises in this profile' },
  music: { ru: 'Музыка', en: 'Music' },
  colorblindMode: { ru: 'Без цвета (дальтонизм)', en: 'Colorblind mode' },
  languageBetaNote: { ru: '(Beta): переведены меню и кнопки, остальное пока на английском.', en: '(Beta): menus and buttons are translated; the rest is still in English.' },
  colorblindWhere: { ru: 'Действует там, где цвет несёт смысл: судоку, SET, Струп, Висконсинский тест, Башня Лондона', en: 'Applies where colour carries meaning: Sudoku, SET, Stroop, Wisconsin test, Tower of London' },
  devChatToggle: { ru: 'Чат с разработчиками', en: 'Developer chat button' },
  transferProgress: { ru: 'Перенос прогресса', en: 'Transfer progress' },
  transferProgressHint: { ru: 'Достижения и уровни хранятся на устройстве. Экспортируй код здесь, вставь на другом устройстве.', en: 'Achievements and levels live on this device. Export a code here, paste it on another device.' },
  exportGetCode: { ru: 'Экспорт (получить код)', en: 'Export (get code)' },
  importPasteCode: { ru: 'Импорт (вставить код)', en: 'Import (paste code)' },
  progressCodeTitle: { ru: 'Код прогресса', en: 'Progress code' },
  pasteCodeTitle: { ru: 'Вставь код', en: 'Paste code' },
  exportCodeHint: { ru: 'Скопируй этот код и вставь на другом устройстве в «Импорт».', en: 'Copy this code and paste it into "Import" on another device.' },
  copy: { ru: 'Копировать', en: 'Copy' },
  close: { ru: 'Закрыть', en: 'Close' },
  pasteCodePlaceholder: { ru: 'Вставь код сюда…', en: 'Paste code here…' },
  apply: { ru: 'Применить', en: 'Apply' },

  // Pet (Синапс)
  petName: { ru: 'Синапс', en: 'Synapse' },
  // Ряд скинов стоял вообще без подписи: четыре карточки с чужими именами
  // («Нейро-кот», «Нейрон», «Робот») и никакой связи с самим питомцем.
  // Репорт Вали: «не могу понять, кто такой Синапс — в списке он называется
  // по-другому». Заголовок называет ряд тем, что он есть: это ВНЕШНОСТЬ, а не
  // другие существа. {name} — имя питомца, его можно переименовать.
  petSkinSectionTitle: { ru: 'Как выглядит {name}', en: 'How {name} looks' },
  petGrowsHint: { ru: 'Растёт после каждой завершённой тренировки', en: 'Grows with every completed training' },
  petSkillLogic: { ru: 'Логика', en: 'Logic' },     // короткая форма (catLogic — длинное название категории)
  petSkillSpeed: { ru: 'Скорость', en: 'Speed' },
  unitTrainingOne: { ru: 'тренировка', en: 'training' },
  unitTrainings: { ru: 'тренировок', en: 'trainings' },

  // Statistics
  unitHourShort: { ru: 'ч', en: 'h' },
  unitMinShort: { ru: 'м', en: 'm' },
  allGames: { ru: 'Все игры', en: 'All games' },
  homeQuickAccess: { ru: 'Быстрый доступ', en: 'Quick access' },
  homeMostPlayed: { ru: 'Топ-4 игр', en: 'Top 4 most played', es: 'Las 4 más jugadas', de: 'Top 4 gespielte Spiele', zh: '最常玩的 4 款游戏', hi: 'सबसे ज़्यादा खेले गए 4 गेम', pt: 'Os 4 mais jogados', fr: 'Top 4 des jeux les plus joués', it: 'I 4 giochi più giocati', ja: 'よく遊ぶゲーム トップ4', ko: '가장 많이 한 게임 4개', ar: 'أكثر ٤ ألعاب لعبًا' },
  homeRecentlyPlayed: { ru: 'Недавно сыгранные', en: 'Recently played', es: 'Jugados recientemente', de: 'Zuletzt gespielt', zh: '最近玩过', hi: 'हाल ही में खेले गए', pt: 'Jogados recentemente', fr: 'Joués récemment', it: 'Giocati di recente', ja: '最近プレイしたゲーム', ko: '최근에 플레이한 게임', ar: 'ألعاب لعبتها مؤخراً' },
  homeLoginBonus: { ru: 'Бонус за вход: +{n} ⭐', en: 'Daily login bonus: +{n} ⭐', es: 'Bono diario de acceso: +{n} ⭐', de: 'Täglicher Anmeldebonus: +{n} ⭐', zh: '每日登录奖励：+{n} ⭐', hi: 'दैनिक लॉगिन बोनस: +{n} ⭐', pt: 'Bónus diário de acesso: +{n} ⭐', fr: 'Bonus de connexion du jour : +{n} ⭐', it: 'Bonus di accesso giornaliero: +{n} ⭐', ja: 'ログインボーナス：+{n} ⭐', ko: '일일 접속 보너스: +{n} ⭐', ar: 'مكافأة الدخول اليومية: +{n} ⭐' },
  homePlayFavourite: { ru: 'Сыграть снова: {game}', en: 'Play again: {game}', es: 'Volver a jugar: {game}', de: 'Erneut spielen: {game}', zh: '再玩一次：{game}', hi: 'फिर खेलें: {game}', pt: 'Jogar de novo: {game}', fr: 'Rejouer : {game}', it: 'Gioca di nuovo: {game}', ja: 'もう一度プレイ：{game}', ko: '다시 플레이: {game}', ar: 'العب مجدداً: {game}' },
  totalPlayedCompleted: { ru: 'Всего сыграно: {n} игр (завершённых)', en: 'Total played: {n} games (completed)' },
  tokensLabel: { ru: 'Очки', en: 'Tokens' },
  // 🔴 ПОДПИСЬ НАЗЫВАЕТ ТО, ЧТО СЧИТАЕТ. Замер 23.09.2026 по отзыву с кадром
  // (экран статистики: «сыграно игр 0», токенов 15, серия 1): счётчик берёт
  // ЗАВЕРШЁННЫЕ сессии из psygames_sessions, а токены начисляются ещё из шести
  // мест без всякой партии — достижения, цель дня, возврат способности, приз
  // пари, компенсация зарядки, бонус уровня. То есть «0 и 15» — законное
  // состояние, а врала подпись: человек читал «сыграно» и видел ноль.
  gamesPlayed: { ru: 'завершённых партий', en: 'completed games' },
  inGameTime: { ru: 'в игре', en: 'in game' },
  weekInReview: { ru: 'ИТОГ НЕДЕЛИ', en: 'WEEK IN REVIEW' },
  scoreBestAvg: { ru: 'Очки — рекорд {best} · ⌀ {avg}', en: 'Score — best {best} · avg {avg}' },
  trendRecentGames: { ru: 'Динамика — последние игры', en: 'Trend — recent games' },

  // Shop
  ownedBadge: { ru: '✓ Куплено', en: '✓ Owned' },
  equipped: { ru: 'Надето', en: 'Equipped' },
  equip: { ru: 'Надеть', en: 'Equip' },
  buy: { ru: 'Купить', en: 'Buy' },
  needMoreTokens: { ru: 'Мало очков', en: 'Need more' },
  shopAccentSection: { ru: 'Акцентные темы — меняют цвет интерфейса. Купи за очки, надень бесплатно.', en: 'Accent themes — recolor the UI. Buy with tokens, equip for free.' },
  shopSoundSection: { ru: '🎵 Звуковые паки — меняют характер игровых звуков. Тапни «Надеть» — сразу слышно.', en: '🎵 Sound packs — change the game sound character. Tap Equip to hear it.' },
  shopFrameSection: { ru: '🖼️ Рамки — цветной контур вокруг чипа профиля на главном экране.', en: '🖼️ Frames — a colored outline around your profile chip on the home screen.' },
  shopTitleSection: { ru: '🏷️ Титулы — подпись под именем профиля.', en: '🏷️ Titles — a caption under your profile name.' },
  shopAvatarSection: { ru: '👤 Аватары — своя иконка профиля вместо стандартного бейджа.', en: '👤 Avatars — your own profile icon instead of the default badge.' },
  shopEarnHint: { ru: 'Очки копятся за игры, стрики и ачивки.', en: 'Tokens are earned from games, streaks and achievements.' },

  // ── Расходуемые способности (src/services/abilities.ts). Штучный товар за те же
  //    очки, что и косметика: не подсказка, а возврат партии/серии. ──────────
  shopAbilitySection: { ru: '⚡ Способности — расходуются штуками. Они не решают задачу за тебя: возвращают партию и серию.', en: '⚡ Abilities — consumable, one at a time. They never solve the task for you: they give a round or a streak back.' },
  shopAbilityHint: { ru: 'Способность стоит дороже, чем может принести партия, — купить её ради заработка нельзя.', en: 'Every ability costs more than a round can ever pay out — you can never buy one to earn.' },
  a11yCatAbility: { ru: 'Способности', en: 'Abilities' },
  shopHintShort: { ru: "Подсказка для Судоку", en: "Sudoku hint" },
  shopHintCopy: { ru: "Открывает одну клетку.", en: "Reveals one cell." },
  shopPracticeCopy: { ru: "Тренировка без записи результата.", en: "Practice without saving results." },
  shopLifeShort: { ru: "Вторая жизнь", en: "Extra life" },
  shopLifeCopy: { ru: "Для «Мишеней» и «Судоку».", en: "For Targets and Sudoku." },
  shopShieldCopy: { ru: "Защищает серию при пропуске дня.", en: "Protects your streak after a missed day." },
  shopAppearance: { ru: "Оформление", en: "Appearance" },
  shopBalance: { ru: "Баланс", en: "Balance" },
  shopPricePoints: { ru: "{n} очков", en: "{n} points" },
  shopSaveIssue: { ru: "Не удалось сохранить действие. Проверьте баланс перед повтором.", en: "Could not save this action. Check your balance before trying again." },
  abName_second_life: { ru: 'Вторая жизнь («Мишени», «Судоку»)', en: 'Second life (Targets, Sudoku)' },
  abDesc_second_life: { ru: 'Одна дополнительная попытка за партию. В судоку решённая сетка засчитывается как обычно; в «Мишенях» уровень не повышается.', en: 'One extra chance per round. A solved Sudoku counts as usual; in Targets, it does not raise your level.' },
  sudokuSecondLifeUsed: { ru: 'Вторая жизнь использована', en: 'Second life used' },
  abName_sudoku_hint: { ru: 'Подсказка («Судоку»)', en: 'Hint (Sudoku)' },
  abDesc_sudoku_hint: { ru: '«Судоку»: открыть клетку, когда бесплатные подсказки кончились. Уровень засчитывается, как с бесплатной подсказкой.', en: 'Sudoku: open a cell after the free hints run out. The level still counts, just like with a free hint.' },
  abName_practice_run: { ru: 'Пробный заход', en: 'Practice run' },
  abDesc_practice_run: { ru: 'Замерные игры: партия не записывается никуда — ни очков, ни уровня, ни статистики. Пробуй без последствий.', en: 'Measured games: the round is recorded nowhere — no tokens, no level, no stats. Experiment without consequences.' },
  abName_streak_shield: { ru: 'Щит серии', en: 'Streak shield' },
  abDesc_streak_shield: { ru: 'Вернуть серию дней, оборванную пропуском. Работает только в тот день, когда серия оборвалась.', en: 'Bring back a day streak broken by one missed day. Works only on the day the streak broke.' },
  abilityInWallet: { ru: 'в кошельке: {n}', en: 'in your wallet: {n}' },
  abilityFull: { ru: 'Полный запас', en: 'Wallet full' },
  abilityUse: { ru: 'Применить', en: 'Use' },
  // Экран достижений: заголовок и подпись жили строками прямо в экране и знали
  // два языка из двенадцати. Данные (имена и описания достижений) всё ещё на
  // двух — это отдельный долг, он под учётом в ci-i18n-hardcode-guard.
  // Одно слово на три места: заголовок экрана, подпись в настройках и метка
  // для скринридера. Раньше жило под именем `a11yAchievements` — имя врало,
  // потому что строка была видимой в двух местах из трёх.
  achievementsTitle: { ru: 'Достижения', en: 'Achievements' },
  achievementsFooter: { ru: 'Достижения проверяются после каждой игры. {n} осталось.', en: 'Achievements are checked after each game. {n} left.' },
  abilitySpentNote: { ru: 'Списано {n} ⭐', en: '{n} ⭐ spent' },
  abilityStreakIntact: { ru: 'Серия цела — восстанавливать нечего. Щит остался в кошельке.', en: 'Your streak is intact — nothing to restore. The shield stays in your wallet.' },
  abilityStreakRestored: { ru: 'Серия восстановлена: {n} дней подряд', en: 'Streak restored: {n} days in a row' },
  abilityStreakStale: { ru: 'Щит чинит серию только в день обрыва — этот уже прошёл.', en: 'The shield only mends a streak on the day it broke — that day has passed.' },
  abilityNoneLeft: { ru: 'В кошельке ничего не осталось', en: 'Nothing left in your wallet' },
  abilityLifeOffer: { ru: 'Жизни кончились. Продолжить партию?', en: 'Out of lives. Continue the round?' },
  abilityLifeTake: { ru: 'Потратить одну', en: 'Spend one' },
  abilityLifeDecline: { ru: 'Закончить партию', en: 'End the round' },
  abilityLifeSpentNote: { ru: 'Вторая жизнь потрачена — уровень за эту партию не растёт', en: 'Second life spent — this round will not raise your level' },
  abilityPracticeOn: { ru: 'Включён: партия не в зачёт', en: 'On: this round will not count' },
  abilityPracticeNote: { ru: 'Ни очков, ни уровня, ни статистики', en: 'No tokens, no level, no stats' },
  abilityPracticeSpent: { ru: 'Пробный заход — партия никуда не записана', en: 'Practice run — this round was recorded nowhere' },

  // Onboarding
  onbQuizTitle: { ru: 'Подобрать под меня', en: 'Pick for me' },
  onbQuizMood: { ru: 'Чего хочется?', en: 'What are you in the mood for?' },
  onbQuizMood0: { ru: 'Расслабиться', en: 'Unwind' },
  onbQuizMood1: { ru: 'Прокачать мозг', en: 'Train my brain' },
  onbQuizMood2: { ru: 'Азарт и скорость', en: 'Thrill and speed' },
  onbQuizTime: { ru: 'Сколько времени есть?', en: 'How much time do you have?' },
  onbQuizTime0: { ru: 'Минут пять', en: 'About five minutes' },
  onbQuizTime1: { ru: 'Десять–пятнадцать', en: 'Ten to fifteen' },
  onbQuizTime2: { ru: 'Час и больше', en: 'An hour or more' },
  onbQuizTaste: { ru: 'Что ближе?', en: 'What feels closer?' },
  onbQuizTaste1: { ru: 'Числа и логика', en: 'Numbers and logic' },
  onbQuizTaste2: { ru: 'Картинки и память', en: 'Pictures and memory' },
  onbQuizYours: { ru: 'Твои игры', en: 'Your games' },
  onbQuizProfile: { ru: 'Похоже, твой профиль — {p}', en: 'Looks like your profile is {p}' },
  onbQuizOr: { ru: '…или выбери сам', en: '…or pick one yourself' },
  onbPickGameTitle: { ru: 'Выбери первую игру', en: 'Choose your first game' },
  onbPickGameBody: { ru: 'Не будем начинать с лекции. Выбери, что хочется попробовать прямо сейчас.', en: 'No lecture first. Pick what you want to try right now.' },
  onbPickGameHint: { ru: 'Память ∨ внимание ∨ логика — остальное всегда доступно на главной.', en: 'Memory ∨ attention ∨ logic — everything else stays available on Home.' },
  onbEnableReminders: { ru: 'ВКЛЮЧИТЬ НАПОМИНАНИЯ', en: 'ENABLE REMINDERS' },
  onbStartFirstWarmup: { ru: 'НАЧАТЬ ПЕРВУЮ ЗАРЯДКУ', en: 'START FIRST WARM-UP' },
  onbPlayDailyChallenge: { ru: 'СЫГРАТЬ ВЫЗОВ ДНЯ', en: 'PLAY TODAY’S CHALLENGE' },
  onbNext: { ru: 'ДАЛЬШЕ', en: 'NEXT' },
  skip: { ru: 'Пропустить', en: 'Skip' },
  pauseNextPhase: { ru: 'След. фаза', en: 'Next phase' },
  auroraProfilesTitle: { ru: "Профили", en: "Profiles" },
  profilePickerTitle: { ru: 'Выберите профиль', en: 'Choose a profile' },
  pgStudyLevelBeginner: { ru: "Начальный", en: "Beginner" },
  pgStudyLevelElementary: { ru: "Базовый", en: "Elementary" },
  pgStudyLevelIntermediate: { ru: "Средний", en: "Intermediate" },
  pgStudyLevelUpperIntermediate: { ru: "Выше среднего", en: "Upper intermediate" },
  pgStudyVocabularyMilestone: { ru: "До {value1} слов и выражений", en: "Up to {value1} words and expressions" },
  pgStudyPlacementQuestionCount: { ru: "{value1}–{value2} вопроса на понимание слов.", en: "{value1}–{value2} questions about word meanings." },
  profilePickerLibrary: { ru: 'Все игры останутся доступны', en: 'All games stay available' },
  profilePickerAudience: { ru: 'Для кого?', en: 'Who is it for?' },
  profilePickerAll: { ru: 'Все', en: 'All' },
  profilePickerChildren: { ru: 'Детям', en: 'Children' },
  profilePickerMen: { ru: 'Мужчинам', en: 'Men' },
  profilePickerWomen: { ru: 'Для женщин', en: 'Women' },
  profilePickerAge: { ru: 'Возраст', en: 'Age' },
  profilePickerAgeChild: { ru: '≤12', en: '≤12' },
  profilePickerCount: { ru: 'Профили: {n}', en: 'Profiles: {n}' },
  profilePickerFiltered: { ru: 'Профили: {n} из {all}', en: 'Profiles: {n} of {all}' },
  profilePickerEmpty: { ru: 'Нет подходящих профилей', en: 'No matching profiles' },
  profilePickerReset: { ru: 'Сбросить фильтры', en: 'Reset filters' },
  profilePickerDetails: { ru: 'О профиле', en: 'About this profile' },
  profilePickerHome: { ru: 'На главную', en: 'Go to Home' },
  profilePickerSaveFailed: { ru: 'Не удалось сохранить. Попробуйте ещё раз.', en: 'Could not save. Try again.' },
  profilePickerSharedDescription: { ru: 'Профиль настраивает порядок игр, подборку зарядок и оформление.', en: 'The profile sets game order, workout selection and appearance.' },
  rhythmTitle: { ru: 'Ритм недели', en: 'Weekly rhythm' },
  rhythmAdd: { ru: 'Добавить цель', en: 'Add a goal' },
  rhythmOffer: { ru: 'Попробовать играть в 3 разных дня недели', en: 'Try playing on 3 different days this week' },
  rhythmProgress: { ru: '{n} из 3 дней', en: '{n} of 3 days' },
  rhythmTurnOff: { ru: 'Выключить цель', en: 'Turn off goal' },
  rhythmMilestones: { ru: 'Дни с тренировками', en: 'Days with practice' },
  rhythmLegacyGoal: { ru: 'Сохранённая цель: {n} дней подряд', en: 'Saved goal: {n} days in a row' },
  rhythmReviewLegacy: { ru: 'Моя сохранённая серия', en: 'My saved streak goal' },
  auroraProfilesLibrary: { ru: "Все {n} упражнений доступны в каждом профиле", en: "All {n} exercises are available in every profile" },
  auroraStandardProfile: { ru: "Разные навыки в одной тренировке", en: "Train a mix of skills" },
  auroraChooseGame: { ru: "Выбрать игру", en: "Choose a game" },
  auroraPetLook: { ru: "Облик", en: "Appearance" },
  auroraDayGoal: { ru: "Цель дня", en: "Daily goal" },
  auroraDayGoalWrite: { ru: "Записать", en: "Write" },
  onbWarmupReady: { ru: '⚡ 5 минут, программа на сегодня уже собрана', en: '⚡ 5 minutes, today’s program is ready' },
  today: { ru: 'Сегодня', en: 'Today' },
  notNow: { ru: 'Не сейчас', en: 'Not now' },
  justLookAround: { ru: 'Просто осмотреться', en: 'Just look around' },

  // LevelCleared (баннер между уровнями)
  eyeBreakTitle: { ru: 'Передышка для глаз', en: 'Eye break' },
  eyeBreakHint: { ru: 'Посмотри вдаль, поморгай. Дай глазам отдохнуть от азарта — играешь 10-й уровень подряд.', en: 'Look into the distance, blink. Let your eyes rest — you’ve played 10 levels in a row.' },
  levelDone: { ru: 'Уровень {n} пройден!', en: 'Level {n} done!' },
  levelResultPraise: { ru: 'Отлично!', en: 'Well done!' },
  levelResultSupport: { ru: 'Не спеши. Попробуй ещё раз.', en: 'Take your time and try again.' },
  // Числовой забег (перенос LOCAL 0.4 от psygames-codex-mac, 12.09.2026).
  numberRun: { ru: 'Числовой забег', en: 'Number Run' },
  numberRunRule: {
    ru: 'Веди число по дороге: синее прибавляет, красное вычитает. У столба выбирай сторону по сумме её стопки, у стен — меньший минус. Зелёный трамплин перебрасывает через разрыв и над большим красным. На финише число пробивает стены — сколько хватит.',
    en: 'Steer your number down the road: blue adds, red subtracts. At a pole, pick the side by the sum of its stack; at walls, take the smaller minus. The green ramp throws you over a gap and over a big red. At the finish your number smashes through as many walls as it can.',
  },
  numberRunDesc: {
    ru: 'Ведёшь число по дороге и решаешь на ходу, что подобрать: синее прибавит, красное вычтет.',
    en: 'Steer a number down the road and decide on the move what to pick up: blue adds, red subtracts.',
  },
  numberRunIntroDesc: {
    ru: 'Ты ведёшь одно число по дороге и на ходу решаешь, что подобрать. Синее число прибавит написанное, красное — вычтет. Берёт середина твоего числа, а не края: чтобы взять из ряда несколько чисел, проведи своё число вбок прямо через них. Змейку синих веди пальцем, красные рядом объезжай. Столб делит дорогу надвое: сторону выбери до него — по сумме её стопки, через столб не перебраться. Из стен во всю дорогу проезжаешь одну, и её действие применится к твоему числу: бери меньший минус или сравни «×2» с прибавкой. Зелёная площадка перебрасывает через разрыв — мимо неё падение — и уносит над большим красным. Двенадцать этапов идут подряд, без остановок и без сброса числа; на финише число пробивает стены, сколько хватит. В режиме уровней на дороге встречаются задачи хаба «Счёт»: пример над тремя арками — въезжай в арку с верным ответом; янтарные числа — собери из них ровно число на табло. Каждый третий уровень охраняет страж: доберись до финиша с числом не меньше его. Ряд чисел на табло — въезжай в арку с его продолжением; числовая прямая поперёк дороги — проезжай там, где лежит значение выражения. Знаки над дорогой запомни по порядку: через участок выбери их в том же порядке.',
    en: 'You steer one number down the road and decide on the move what to pick up. A blue number adds what is written on it, a red one subtracts. Your number takes what its middle runs over, not what its edges brush: to take several numbers from one row, slide your number sideways right through them. Follow a snake of blues with your finger and swerve around the reds beside it. A pole splits the road in two: pick your side before it by the sum of that stack — you cannot cross the pole. Of a row of walls across the road you drive through one, and its action applies to your number: take the smaller minus, or compare ×2 with the plus. The green pad throws you across a gap — miss it and you fall — and carries you over a big red. Twelve stages run back to back, with no stops and no reset of your number; at the finish your number smashes through as many walls as it can. In level mode the road brings Counting hub tasks: a problem over three arches — drive into the arch with the right answer; amber numbers — collect exactly the number on the sign. Every third level is held by a guardian: reach the finish with at least its number. A number sequence on the sign — drive into the arch with its next term; a number line across the road — pass where the value of the expression lies. Remember the symbols above the road in order: a stretch later, pick them in the same order.',
  },
  numberRunTask: { ru: 'Синее прибавляет, красное вычитает', en: 'Blue adds, red subtracts' },
  numberRunWalls: { ru: 'Пробито стен', en: 'Walls broken' },
  numberRunLevelsHint: { ru: 'Уровень — 90 секунд. Задачи хаба «Счёт» входят по одной: с 4-го уровня — примеры на арках, с 7-го — «собери ровно N», с 10-го — ряды чисел, с 13-го — шкала, с 16-го — память на знаки. Каждый третий уровень — страж.', en: 'A level lasts 90 seconds. Counting hub tasks join one at a time: problems over arches from level 4, “collect exactly N” from 7, number sequences from 10, the number line from 13, symbol memory from 16. Every third level has a guardian.' },
  numberRunMarathonHint: { ru: 'Свободно — полный забег без уровней: 12 этапов подряд, 8:24.', en: 'Free: the full run without levels — 12 stages back to back, 8:24.' },
  numberRunExact: { ru: 'Собери ровно {n}', en: 'Collect exactly {n}' },
  numberRunGuard: { ru: 'страж', en: 'guardian' },
  numberRunMemorize: { ru: 'Запомни знаки по порядку', en: 'Remember the symbols in order' },
  numberRunRecall: { ru: 'Выбери знаки в том же порядке', en: 'Pick the symbols in the same order' },
  numberRunMemorizeShort: { ru: 'Запомни', en: 'Remember' },
  numberRunRecallShort: { ru: 'Повтори', en: 'Repeat' },
  numberRunReserve: { ru: 'Операция в запасе', en: 'Stored operation' },
  numberRunReserveReady: { ru: 'В запасе', en: 'Stored' },
  numberRunReserveUsed: { ru: 'Израсходовано', en: 'Used' },
  numberRunReserveTake: { ru: 'Возьми «×2» в запас', en: 'Take ×2 into storage' },
  numberRunCollected: { ru: 'Собрано', en: 'Collected' },
  numberRunOverflow: { ru: 'Перебор', en: 'Too much' },
  numberRunYourNumber: { ru: 'Твоё число', en: 'Your number' },
  numberRunFinishNumber: { ru: 'Число на финише', en: 'Number at the finish' },
  numberRunThreshold: { ru: 'Порог {n}', en: 'Threshold {n}' },
  numberRunGuardPassed: { ru: 'Страж пройден', en: 'Guardian defeated' },
  numberRunReserveHint: { ru: 'С 19-го уровня — операция в запасе: возьми «×2» и примени её, когда выгоднее.', en: 'From level 19 — a stored operation: take ×2 and apply it when it pays off most.' },
  numberRunDone: { ru: 'Забег пройден', en: 'Run completed' },
  numberRunWebOnly: {
    ru: 'Забег работает в веб-слое приложения; в этой сборке графика недоступна.',
    en: 'The run works in the app web layer; graphics are unavailable in this build.',
  },
  teachRunMiddle: {
    ru: 'Берёт середина числа, а не края. Чтобы взять из строки несколько синих, веди число вбок прямо через них, а красное объезжай.',
    en: 'Your number takes what its middle runs over, not what its edges brush. To take several blues from one row, slide sideways right through them and steer around the reds.',
  },
  teachRunColumns: {
    ru: 'У столба сложи обе стопки и выбирай большую сумму — первое число стопки часто обманывает. Сторону выбирай до столба: через него не перебраться.',
    en: 'At a pole, add up both stacks and take the bigger sum — the first number of a stack often misleads. Choose your side before the pole: you cannot cross it.',
  },
  teachRunWalls: {
    ru: 'Стена поперёк дороги: бери меньший минус. «×2» выгоднее «+N», только если твоё число уже больше N.',
    en: 'A wall across the road: take the smaller minus. “×2” beats “+N” only if your number is already bigger than N.',
  },
  teachRunRamp: {
    ru: 'Трамплин: заезжай на зелёную площадку — прыжок пронесёт над большим красным и над разрывом. Синие на другом краю — приманка: после них на площадку не успеть.',
    en: 'Ramp: drive onto the green pad — the jump carries you over the big red and over the gap. Blues on the far side are bait: after them you will not make it to the pad.',
  },
  teachRunBridge: {
    ru: 'Мост и разрыв: выбирай полосу заранее — сменить её можно только до начала пролёта. Мимо моста — падение, и забег кончается.',
    en: 'Bridge and gap: pick your lane early — you can only change it before the span begins. Miss the bridge and you fall, and the run is over.',
  },
  teachRunArches: {
    ru: 'Арки с ответами: сначала сосчитай пример, потом смотри на арки. Варианты отличаются на 1, 2 или 10 — сверяй последнюю цифру и десятки.',
    en: 'Answer arches: solve the problem first, then look at the arches. The options differ by 1, 2 or 10 — check the last digit and the tens.',
  },
  teachRunGuard: {
    ru: 'Страж: на финише твоё число должно быть не меньше стража. Каждый промах и каждое красное — минус, береги число до конца.',
    en: 'Guardian: at the finish your number must be at least the guardian’s. Every miss and every red costs you, so protect your number to the end.',
  },
  teachRunPile: {
    ru: 'Кучка вместо цифры: считай полные рамки по десять и клетки в неполной — 4 рамки и 7 клеток это 47. Рамка — два столбика по пять: сколько клеток и сколько пусто, видно сразу, без пересчёта.',
    en: 'A pile instead of digits: count the full frames of ten and the cells in the part-filled one — 4 frames and 7 cells make 47. A frame is two columns of five, so you see how many are filled and how many are empty at a glance, without counting.',
  },
  levelAlmost: { ru: 'Уровень {n} — почти!', en: 'Level {n} — almost!' },
  cleanRunBadge: { ru: '🔥 Серия {n} чистых', en: '🔥 Clean run {n}' },
  levelStarting: { ru: 'Уровень {n} запускается…', en: 'Starting level {n}…' },
  sameLevelRetry: { ru: 'Попробуем ещё раз?', en: 'Try again?' },
  outcomeGoalMet: { ru: 'Цель выполнена', en: 'Goal reached' },
  outcomeGoalMissed: { ru: 'Цель пока не достигнута', en: 'Goal not reached yet' },
  outcomeLevelMissed: { ru: 'Уровень не пройден', en: 'Level not completed' },
  outcomeAllLevelsComplete: { ru: 'Все уровни пройдены', en: 'All levels complete' },
  trailSettingsGames: { ru: 'Игры в тропе', en: 'Games in the trail' },
  trailSettingsCadence: { ru: 'Уровней до смены игры', en: 'Levels before switching games' },
  trailSettingsAuthoredOrder: { ru: 'Порядок тропы', en: 'Trail order' },
  trailSettingsDefaults: { ru: 'По умолчанию', en: 'Use defaults' },
  workoutTrailSettings: { ru: 'Настроить тропу зарядки', en: 'Edit workout trail' },
  workoutTrailOrdered: { ru: 'Порядок игр', en: 'Game order' },
  workoutTrailAvailable: { ru: 'Добавить игру', en: 'Add a game' },
  workoutTrailManual: { ru: 'Своя тропа', en: 'Custom trail' },
  workoutTrailEarlier: { ru: 'Передвинуть раньше', en: 'Move earlier' },
  workoutTrailLater: { ru: 'Передвинуть позже', en: 'Move later' },
  workoutTrailRemove: { ru: 'Убрать из тропы', en: 'Remove from trail' },
  workoutTrailKeepOne: { ru: 'Добавьте хотя бы одну игру или верните состав по умолчанию.', en: 'Add at least one game or restore the default trail.' },
  workoutTrailEasyStart: { ru: 'Новые игры в зарядке начинаются с первого уровня. Дальше — с достигнутого в зарядке.', en: 'New workout games start at level one, then resume at the level you earned in workouts.' },
  trailSettingsPositiveLevels: { ru: 'Введите целое число от 1', en: 'Enter a whole number of at least 1' },
  authoredCountingTrail: { ru: 'Тропа счёта', en: 'Counting Trail' },
  authoredSearchTrail: { ru: 'Тропа поиска', en: 'Visual Search Trail' },
  unifiedTrail: { ru: 'Единая тропа', en: 'Unified Trail' },
  unifiedTrailDesc: { ru: 'Все игры в одном маршруте', en: 'Every game in one trail' },
  favoriteAdd: { ru: 'В избранное', en: 'Add to favorites' },
  favoriteRemove: { ru: 'Убрать из избранного', en: 'Remove from favorites' },
  favoritesTitle: { ru: 'Избранное', en: 'Favorites' },
  authoredChessTrail: { ru: 'Шахматная тропа', en: 'Chess Trail' },
  authoredSortingTrail: { ru: 'Тропа сортировок', en: 'Sorting Trail' },
  sudokuClassicStandalone: { ru: 'Классическое судоку', en: 'Classic Sudoku' },
  trailJourneyRules: { ru: 'Начни с открытой ступени и выполни задание. Победа открывает следующую ступень. Если не получилось, повтори ту же задачу. Самостоятельные уровни игр сохраняются отдельно.', en: 'Start at the unlocked step and complete its task. A win opens the next step. If you lose, retry the same task. Standalone game levels are saved separately.' },
  trailPracticeRules: { ru: 'Завершай упражнения в своём темпе. После завершения открывается следующая ступень. Если нужно остановиться, выйди: штрафа нет.', en: 'Complete each exercise at your own pace. Finishing opens the next step. If you need to stop, leave without a penalty.' },
  outcomeStepCompleted: { ru: 'Этап завершён', en: 'Step complete' },
  outcomeStepNumber: { ru: 'Этап {n} из {total}', en: 'Step {n} of {total}' },
  outcomeToSummary: { ru: 'К итогам', en: 'See results' },
  outcomeCorrectOf: { ru: '{n} из {total}', en: '{n} of {total}' },
  outcomeCorrectAnswers: { ru: 'Верных ответов', en: 'Correct answers' },
  outcomeWallet: { ru: 'Очки магазина', en: 'Shop points' },
  outcomeWorkoutCredited: { ru: 'Зарядка засчитана', en: 'Workout counted' },
  levelDownRetry: { ru: 'Уровень ниже — {n}. Ещё раз…', en: 'Down to level {n} — retry…' },
  levelsInOrderHint: { ru: 'Дальше — уровни по порядку, сложность растёт', en: 'Next up — levels in order, difficulty grows' },
  nextNow: { ru: 'Дальше сразу', en: 'Next now' },
  retry: { ru: 'Ещё раз', en: 'Retry' },
  nativeScreenModelFailed: {
    ru: 'Не удалось загрузить данные экрана',
    en: 'Could not load screen data',
  },
  nativeScreenModelRetryHint: {
    ru: 'Повторите загрузку или вернитесь на главную.',
    en: 'Retry loading or return home.',
  },
  stop: { ru: 'Остановиться', en: 'Stop' },

  // Заработок за партию: множитель ×2 и блок «Сегодня» на главной (src/services/earn.ts)
  earnWhyClean: { ru: 'чисто — вдвое', en: 'clean run — double' },
  earnWhyStreak: { ru: 'серия дней — вдвое', en: 'day streak — double' },
  earnWhyRepeat: { ru: 'повтор сегодня — без удвоения', en: 'repeat today — no doubling' },
  earnWhyWarmup: { ru: 'шаг зарядки — бонус в конце комплекса', en: 'warm-up step — bonus at the end' },
  earnWhyLesson: { ru: 'партия с разбором — без удвоения', en: 'played with a walkthrough — no doubling' },
  todayEarnedTitle: { ru: 'Заработано за сегодня', en: 'Earned so far today' },
  todayEmptyHint: { ru: 'Партий сегодня ещё не было. Сыграй — здесь появится, что и сколько принесло.', en: 'No rounds today yet. Play one — this is where you’ll see what it earned.' },
  todayRoundsLabel: { ru: 'партий: {n}', en: 'rounds: {n}' },
  chessAssistTitle: { ru: 'Подсказки', en: 'Assists' },
  chessAssistBoard: { ru: 'Показывать пустую доску во время вопросов', en: 'Show an empty board during questions' },
  chessAssistCoords: { ru: 'Подписи полей по краям (a–h, 1–8)', en: 'Coordinate labels along the edges (a–h, 1–8)' },
  chessAssistNote: { ru: 'С доской это уже не работа в уме: цвет и место поля видно глазами. Включайте, пока учитесь ориентироваться.', en: 'With the board this is no longer mental work: colour and position are visible. Use it while you are still learning the coordinates.' },
  todayMore: { ru: 'и ещё {n} — весь список в статистике', en: 'and {n} more — full list in statistics' },
  practicesTitle: { ru: 'Практики дня', en: 'Practices of the day' },
  todayStreakNote: { ru: 'Серия {n} дней подряд — за партию вдвое', en: '{n} days in a row — double per round' },

  // GameResult / ResultSparkline
  earnedLabel: { ru: 'заработано', en: 'earned' },
  trendOnAverage: { ru: 'как обычно', en: 'right on your average' },
  trendBetterPct: { ru: 'лучше среднего на {n}%', en: '{n}% better than your average' },
  trendWorsePct: { ru: 'хуже среднего на {n}%', en: '{n}% worse than your average' },

  // FeedbackWidget
  feedbackSendFailed: { ru: 'Не удалось отправить. Проверь интернет и попробуй ещё раз.', en: 'Failed to send. Check your connection and try again.' },
  feedbackFabLabel: { ru: 'Сообщить о проблеме', en: 'Send feedback' },
  feedbackTabWrite: { ru: 'Написать', en: 'Write' },
  feedbackTabDialog: { ru: 'Диалог', en: 'Dialog' },
  bugFixTeam: { ru: 'Команда PsyGames', en: 'PsyGames team' },
  bugFixUnreadReply: { ru: 'Новый ответ', en: 'New reply' },
  bugFixQuestion: { ru: 'Вопрос', en: 'Question' },
  bugFixBug: { ru: 'Баг', en: 'Bug' },
  bugFixMessagePlaceholder: { ru: 'Сообщение…', en: 'Message…' },
  bugFixShotAttached: { ru: 'Скриншот прикреплён', en: 'Screenshot attached' },
  bugFixReportDetails: { ru: 'Вложения и детали', en: 'Attachments and details' },
  bugFixRepliesUnavailable: { ru: 'Ответы команды пока недоступны. Написать нам можно ниже.', en: 'Team replies aren’t available right now. You can still write to us below.' },
  dialogEmpty: { ru: 'Здесь появится переписка: твои сообщения и наши ответы. Напиши первым!', en: 'Your messages and our replies will appear here. Write first!' },
  dialogUnavailable: { ru: 'Ответы команды пока недоступны. Отзыв можно отправить во вкладке «Написать».', en: 'Team replies aren’t available right now. You can still send feedback in the Write tab.' },
  dialogOffline: { ru: 'Не удалось загрузить переписку. Проверь подключение и открой «Диалог» снова.', en: 'Couldn’t load the conversation. Check your connection and reopen Dialog.' },
  feedbackNewReply: { ru: 'Новый ответ от команды', en: 'New reply from the team' },
  dialogFixedIn: { ru: 'Починено в {v}', en: 'Fixed in {v}' },
  feedbackStatusReceived: { ru: 'Получено', en: 'Received' },
  feedbackStatusInWork: { ru: 'В работе', en: 'In progress' },
  feedbackStatusFixed: { ru: 'Исправлено', en: 'Fixed' },
  feedbackStatusReviewed: { ru: 'Рассмотрено', en: 'Reviewed' },
  dialogVoiceNote: { ru: 'Голосовое сообщение', en: 'Voice message' },
  feedbackTitle: { ru: '💬 Что не так?', en: '💬 What’s wrong?' },
  feedbackThanks: { ru: 'Спасибо! Отправлено.', en: 'Thanks! Sent.' },
  // Исход отправки словами: «спасибо» одинаково выглядело и когда запись дошла,
  // и когда потерялась, поэтому про голос говорим отдельной строкой.
  feedbackQueued: { ru: 'Сохранено. Уйдёт, как появится связь.', en: 'Saved. It will send once you’re online.' },
  feedbackAudioSent: { ru: 'запись получена', en: 'recording received' },
  feedbackAudioLost: { ru: 'Запись не загрузилась — дошёл только текст', en: 'The recording did not upload — only the text arrived' },
  unitLevelShort: { ru: 'ур.', en: 'lv' },   // строчная инлайн-форма (label_level_short «Ур.» — заголовочная)
  feedbackHint: { ru: 'Пиши как есть, даже коротко', en: 'Write it as is, even briefly' },
  feedbackPlaceholder: { ru: 'Например: открыл игру и не понял, что делать — нужна кнопка со справкой', en: 'E.g.: opened the game and had no idea what to do — need a help button' },
  feedbackAttachShot: { ru: '📷 Приложить скриншот этого экрана', en: '📷 Attach a screenshot of this screen' },
  feedbackRepeatLabel: { ru: 'Как повторить?', en: 'How to reproduce?' },
  feedbackRepeatPlaceholder: { ru: 'Шаги, которые приводят к проблеме (необязательно)', en: 'Steps that lead to the problem (optional)' },
  feedbackShotUnavailable: { ru: 'Снимок недоступен — можно отправить без него', en: 'Screenshot unavailable — you can send without it' },
  feedbackShotSent: { ru: 'Снимок приложён', en: 'Screenshot attached' },
  feedbackShotLost: { ru: 'Снимок не загрузился — дошёл только текст', en: 'The screenshot did not upload — only the text arrived' },
  send: { ru: 'Отправить', en: 'Send' },

  // LeaderboardModal / LevelProgressMap / BossRound
  leagueSeed:  { ru: 'Росток', en: 'Seed' },
  leagueSpark: { ru: 'Искра', en: 'Spark' },
  leagueFocus: { ru: 'Фокус', en: 'Focus' },
  leagueFlow:  { ru: 'Поток', en: 'Flow' },
  leagueEdge:  { ru: 'Грань', en: 'Edge' },
  sudokuBeltAls: { ru: 'Пояс ALS', en: 'ALS belt' },
  sudokuBeltChains: { ru: 'Пояс цепей', en: 'Chains belt' },
  sudokuBeltLegend: { ru: 'Доска-легенда', en: 'Legend board' },
  leaguePeak:  { ru: 'Вершина', en: 'Peak' },
  leagueSuper: { ru: 'Супер', en: 'Super' },
  leagueUltra: { ru: 'Ультра', en: 'Ultra' },
  leagueLegend: { ru: 'Легенда', en: 'Legend' },
  leagueLimit: { ru: 'Предел', en: 'Limit' },
  frameSprout:  { ru: 'Побег', en: 'Sprout' },
  frameSpark:   { ru: 'Искра', en: 'Spark' },
  frameCompass: { ru: 'Компас', en: 'Compass' },
  frameCurrent: { ru: 'Течение', en: 'Current' },
  frameBlade:   { ru: 'Лезвие', en: 'Blade' },
  frameSummit:  { ru: 'Вершина', en: 'Summit' },
  frameSurge: { ru: 'Заряд', en: 'Surge' },
  // Ставка «всё или ничего» (С3 экономики): недельный риск-контракт на жетоны
  wagerTitle: { ru: 'Всё или ничего', en: 'All or Nothing' },
  wagerDesc: { ru: 'Поставь {stake} ⭐ и заходи 7 дней подряд — заберёшь {prize} ⭐. Пропустишь день — ставка сгорит, и Щит серии её не спасёт.', en: 'Stake {stake} ⭐ and check in 7 days in a row to take {prize} ⭐. Miss a day and the stake burns — the Streak Shield won\'t save it.' },
  wagerPlace: { ru: 'Поставить {n} ⭐', en: 'Stake {n} ⭐' },
  wagerDay: { ru: 'День {d} из {t}', en: 'Day {d} of {t}' },
  wagerLostMsg: { ru: 'Ставка сгорела — день пропущен. Можно поставить снова.', en: 'The stake burned — a day was missed. You can stake again.' },
  wagerWonToast: { ru: 'Ставка сыграла! +{n} ⭐', en: 'The wager paid off! +{n} ⭐' },
  wagerLostToast: { ru: 'Ставка сгорела: −{n} ⭐', en: 'The wager burned: −{n} ⭐' },
  // Витрина тем (Т4+Т5): наборы цифр, темы карты, фоны, значки — кросс-профильно
  shopDigitsSection: { ru: 'Наборы цифр судоку', en: 'Sudoku digit sets' },
  shopThemeSection: { ru: 'Темы карты уровней', en: 'Level map themes' },
  shopBackgroundSection: { ru: 'Фоны главной', en: 'Home backgrounds' },
  shopBadgeSection: { ru: 'Значки профиля', en: 'Profile badges' },
  cosName_digits_rainbow: { ru: 'Радуга', en: 'Rainbow' },
  cosName_digits_pastel: { ru: 'Пастель', en: 'Pastel' },
  cosName_digits_neon: { ru: 'Техно-неон', en: 'Techno Neon' },
  cosName_digits_elegant: { ru: 'Элегант', en: 'Elegant' },
  cosName_profile_item: { ru: 'Стиль профиля', en: 'Profile style' },
  cosDesc_digits_generic: { ru: 'Рисованные цифры для судоку — выбор в настройках партии', en: 'Hand-drawn sudoku digits — pick them in match settings' },
  cosDesc_theme_generic: { ru: 'Подложка карты уровней в стиле другого профиля', en: 'Level map backdrop in another profile’s style' },
  cosDesc_background_generic: { ru: 'Фон главного экрана в стиле другого профиля', en: 'Home screen background in another profile’s style' },
  cosDesc_badge_generic: { ru: 'Значок другого профиля в твоём чипе на главной', en: 'Another profile’s badge on your home chip' },
  digitsLockedShop: { ru: 'Этот набор цифр продаётся в магазине', en: 'This digit set is sold in the shop' },
  voiceRecordingNative: { ru: 'Идёт запись микрофоном устройства (без индикатора уровня)', en: 'Recording with the device microphone (no level meter here)' },
  pencilMode: { ru: 'Карандаш: пометки-кандидаты', en: 'Pencil: candidate marks' },
  deepPortalHint: { ru: 'Портал: здесь стоит та же цифра, что в клетке {cell} соседней доски этого слоя', en: 'Portal: this cell holds the same digit as cell {cell} of a sibling board on this layer' },
  a11yCatDigits: { ru: 'Категория: наборы цифр', en: 'Category: digit sets' },
  a11yCatTheme: { ru: 'Категория: темы карты', en: 'Category: map themes' },
  a11yCatBackground: { ru: 'Категория: фоны', en: 'Category: backgrounds' },
  a11yCatBadge: { ru: 'Категория: значки', en: 'Category: badges' },
  frameAurora: { ru: 'Аврора', en: 'Aurora' },
  catalogGamesModes: { ru: 'Игр и режимов: {n}', en: 'Games and modes: {n}' },
  frameCrown: { ru: 'Корона', en: 'Crown' },
  frameInfinity: { ru: 'Бесконечность', en: 'Infinity' },
  leaguesTitle: { ru: 'Лиги', en: 'Leagues' },
  leaguesSeasonHint: { ru: 'Лига считается по очкам за последние 30 дней — это ваш текущий темп, а не весь путь. Пропустили неделю — лига опустится, и это нормально.', en: 'Your league comes from points earned over the last 30 days — your current pace, not your whole journey. Skip a week and it drops, and that is fine.' },
  leaguesCurrent: { ru: 'Сейчас вы здесь', en: 'You are here' },
  leaguesRank: { ru: 'Ранг {n} из {m}', en: 'Rank {n} of {m}' },
  leaguesToNext: { ru: 'До следующего ранга: {n}', en: 'To the next rank: {n}' },
  leaguesTop: { ru: 'Верхняя лига — выше некуда', en: 'Top league — nothing above' },
  leaguesLocked: { ru: 'Откроется на {n} очках за сезон', en: 'Opens at {n} points this season' },
  leaguesFrames: { ru: 'Заработанные рамки', en: 'Frames earned' },
  leaguesSeasonPoints: { ru: 'Очки за {d} дней', en: 'Points in {d} days' },
  leaguesEmpty: { ru: 'Сыграйте что-нибудь — и лига появится.', en: 'Play something and your league will appear.' },
  leaderboardTitle: { ru: '🏆 Топ игроков', en: '🏆 Leaderboard' },
  leaderboardEmpty: { ru: 'Пока пусто — стань первым!', en: 'Empty so far — be the first!' },
  // Показывается вместо пустой таблицы: чужих результатов не пришло (нет сети, домен
  // режется, таблица новой игры ещё пуста), но свой рекорд есть — и пустота вместо него
  // читалась бы как поломка приложения.
  leaderboardPersonalOnly: { ru: 'Чужих результатов пока нет. Твой рекорд:', en: 'No other results yet. Your record:' },
  // Друзья по коду приглашения (app/friends.tsx). Круг — это ВИД на уже
  // опубликованные очки: новых личных данных не заводится ни одного поля, и
  // тексты обязаны обещать ровно это, а не «друг тренировался сегодня».
  friendsTitle: { ru: 'Друзья', en: 'Friends' },
  ranksTitle: { ru: "Рекорды", en: "Records" },
  ranksEveryone: { ru: "Все", en: "Everyone" },
  ranksMyBest: { ru: "Мой лучший уровень", en: "My best level" },
  ranksNewBest: { ru: "Новый личный рекорд", en: "New personal best" },
  ranksWas: { ru: "было {n}", en: "was {n}" },
  ranksFriendPlace: { ru: "Место среди друзей: {n}", en: "Rank among friends: {n}" },
  ranksCompare: { ru: "Сравнить с друзьями", en: "Compare with friends" },
  ranksTime: { ru: "Время 5×5", en: "Time 5×5" },
  ranksSpan: { ru: "Длина ряда", en: "Span" },
  ranksInvite: { ru: "Позвать друга", en: "Invite a friend" },
  ranksEmpty: { ru: "Здесь пока никого, кроме вас.", en: "No one else is here yet." },
  ranksOffline: { ru: "Нет связи с сервером. Ваш рекорд сохранён на устройстве.", en: "Can’t reach the server. Your record is saved on this device." },
  friendsMyCode: { ru: 'Ваш код приглашения', en: 'Your invite code' },
  friendsMyCodeHint: { ru: 'Продиктуйте или покажите этот код. Кто введёт его у себя — окажется в вашем круге, а вы в его: связь всегда взаимна.', en: 'Read this code out or show it. Whoever enters it lands in your circle, and you land in theirs: the link always goes both ways.' },
  // Кода нет на экране — человек решит, что его не выдали. Говорим про связь.
  friendsCodeOffline: { ru: 'Код не пришёл — сервер не ответил. Он никуда не делся: загляните сюда, когда будет связь.', en: 'The code did not arrive — the server did not answer. It is not lost: look again when you have a connection.' },
  friendsAddTitle: { ru: 'Код друга', en: 'A friend\'s code' },
  friendsCodePlaceholder: { ru: 'Шесть знаков', en: 'Six characters' },
  friendsAddBtn: { ru: 'Добавить в круг', en: 'Add to circle' },
  friendsAdded: { ru: '{name} теперь в вашем круге — и вы в его.', en: '{name} is in your circle now — and you are in theirs.' },
  // 🔴 «Кода нет» и «нет связи» — РАЗНЫЕ беды: в первом случае ищут опечатку,
  // во втором ждать нечего. Один текст на оба заставил бы искать опечатку в
  // правильном коде.
  friendsNotFound: { ru: 'Такого кода нет. Проверьте знаки: их шесть, и похожих друг на друга 0, O, 1, I, L в коде не бывает.', en: 'No such code. Check the characters: there are six, and the look-alikes 0, O, 1, I and L never appear in a code.' },
  // ⚠️ Свой код и полный круг РАНЬШЕ говорили «такого кода нет» — сервер возвращал
  // пусто одинаково во всех случаях. Это была неправда в двух случаях из трёх.
  friendsSelfCode: { ru: 'Это ваш собственный код — им зовут вас. Дайте его тому, кого приглашаете, а сюда впишите код, который он назовёт вам.', en: 'That is your own code — it is how others invite you. Share it with the person you are inviting, and type the code they give you here.' },
  friendsCircleFull: { ru: 'В круге уже {n} человек — это предел. Уберите кого-то, чтобы добавить нового.', en: 'Your circle already holds {n} — that is the limit. Remove someone to make room.' },
  friendsAddOffline: { ru: 'Сервер не ответил — код мы даже не проверили. Это не «кода нет»: повторите, когда будет связь.', en: 'The server did not answer — the code was never even checked. This is not “no such code”: try again when you have a connection.' },
  friendsTableTitle: { ru: 'Круг в одной игре', en: 'Your circle in one game' },
  friendsViewOffline: { ru: 'Спросить сервер не вышло. Это не значит, что круг пуст — просто сейчас нет связи.', en: 'We could not ask the server. That does not mean the circle is empty — there is simply no connection now.' },
  friendsViewNoFriends: { ru: 'В круге пока никого. Дайте свой код тому, с кем хотите сравнивать результаты.', en: 'Nobody in your circle yet. Give your code to whoever you want to compare results with.' },
  friendsViewNobodyPlayed: { ru: 'В «{game}» из круга ещё никто не играл. Выберите другую игру или позовите их сыграть.', en: 'Nobody in your circle has played “{game}” yet. Pick another game, or invite them to play it.' },
  friendsMe: { ru: 'вы', en: 'you' },
  friendsScoresOnly: { ru: 'Здесь только очки зачётных партий — лучшие из них отправляются в таблицу рекордов автоматически. Дни тренировок и их история остаются на устройстве и на сервер не уходят.', en: 'Only scores from qualifying runs are shown here — the best ones are sent to the leaderboard automatically. Training days and their history stay on your device and never leave it.' },
  friendsCircle: { ru: 'Ваш круг · {n}', en: 'Your circle · {n}' },
  friendsRemove: { ru: 'Убрать из круга', en: 'Remove from circle' },
  // Разрыв взаимен — так устроен сервер. Не сказать об этом значит дать человеку
  // убрать себя из чужого круга, думая, что он правит только свой.
  friendsRemoveMutual: { ru: 'Разорвать связь с {name}? Связь взаимна: вы исчезнете и из его круга тоже.', en: 'Break the link with {name}? The link is mutual: you will disappear from their circle as well.' },
  friendsRemoveConfirm: { ru: 'Разорвать', en: 'Break the link' },
  friendsRemoveFailed: { ru: 'Разорвать не вышло — сервер не ответил. Связь осталась как была.', en: 'The link could not be broken — the server did not answer. It stayed as it was.' },
  bestAmongPlayers: { ru: 'Лучший среди игроков', en: 'Best among players' },
  levelOfMax: { ru: 'Уровень {n}/{max}', en: 'Level {n}/{max}' },
  // Для проверенных методик (Iowa, RMET, охват) уровень НИЧЕГО не усложняет — он
  // считает успешные прохождения. Называть это «уровнем» значило бы обещать рост
  // сложности, которого там нет и быть не должно: методики держатся на нормах.
  runsCompleted: { ru: 'Пройдено: {n}', en: 'Completed: {n}' },
  // Переигровка пройденного уровня с тропинки. Обещаем звёзды, а не «повторение»:
  // saveLevelStars хранит лучший результат, поэтому второй заход может только улучшить.
  levelMap: { ru: 'Карта уровней', en: 'Level map' },
  levelSector1: { ru: 'Разминка', en: 'Warm-up' },
  levelSector2: { ru: 'Тропа', en: 'Trail' },
  levelSector3: { ru: 'Роща', en: 'Grove' },
  levelSector4: { ru: 'Мост', en: 'Bridge' },
  levelSector5: { ru: 'Ущелье', en: 'Canyon' },
  levelSector6: { ru: 'Перевал', en: 'Pass' },
  levelSector7: { ru: 'Крепость', en: 'Fortress' },
  levelSector8: { ru: 'Цитадель', en: 'Citadel' },
  levelSector9: { ru: 'Пик', en: 'Peak' },
  levelSector10: { ru: 'Заоблачье', en: 'Above the Clouds' },
  tapNodeToReplay: { ru: 'Нажми на пройденный узел — переиграть и добрать звёзды', en: 'Tap a completed node to replay it and earn more stars' },
  replayingLevel: { ru: 'Переигрываешь уровень {n} · рекорд {best}', en: 'Replaying level {n} · best {best}' },
  bossTitle: { ru: 'БОСС', en: 'BOSS' },
  megaBossTitle: { ru: "Мега-босс: Самурай", en: "Mega-boss: Samurai" },
  megaBossOffer: { ru: "Пять сцепленных досок 9×9 — партия на час, с сохранением: можно уйти и вернуться. Уровень уже засчитан, отказ ничего не отнимает.", en: "Five interlocked 9×9 grids — an hour-long run with save & resume. Your level is already counted; declining costs nothing." },
  megaBossGo: { ru: "В бой", en: "Fight" },
  megaBossBadge: { ru: "Мега-босс", en: "Mega-boss" },
  bossDefeated: { ru: '🏆 Босс повержен! +⭐', en: '🏆 Boss defeated! +⭐' },
  bossSurvived: { ru: 'Босс устоял — идём дальше', en: 'Boss survived — moving on' },

  // ── вынесенные DATA-driven тернары `ru/en` из структур данных (onboarding SLIDES /
  // BossRound makeTask / KINDS фидбека / COSMETICS / STAGE_NAMES питомца / титулы
  // уровней tokens.ts / reminders / AppErrorBoundary / attention-conflict).
  // Плейсхолдер {n} (onbSlideWelcomeBody) подставляется через .replace() при рендере.

  // Onboarding — слайды (app/onboarding.tsx, SLIDES[].titleKey/bodyKey)
  onbSlideWelcomeTitle: { ru: 'Добро пожаловать в PsyGames', en: 'Welcome to PsyGames' },
  onbSlideWelcomeBody: { ru: 'Когнитивных игр — {n}: память, внимание, логика, контроль, счёт, скорость. Каждая измеряет конкретный психометрический биомаркер.', en: '{n} cognitive games — memory, attention, logic, control, math, speed. Each one measures a specific psychometric biomarker.' },
  onbSlideWarmupTitle: { ru: 'Утренняя Зарядка', en: 'Morning Warm-up' },
  onbSlideWarmupBody: { ru: '5–15 минут утром. Программа подбирается под день недели. ВТ — внимание, СР — отдых, СБ — логика. Стрик считается по дням.', en: '5–15 minutes in the morning. The program adapts to the weekday. Tue — attention, Wed — rest, Sat — logic. Streak is counted by day.' },
  onbSlideChallengeTitle: { ru: 'Ежедневный вызов', en: 'Daily challenge' },
  onbSlideChallengeBody: { ru: 'Каждый день — одна игра из ротации, одинаковая у всех игроков. Пройди раунд до конца — день засчитан, стрик 🔥 растёт. Пропустил день — стрик сгорает.', en: 'Every day — one game from the rotation, the same for all players. Finish a round — the day counts and your 🔥 streak grows. Miss a day — the streak resets.' },
  onbSlideAssessTitle: { ru: 'Оцени свой профиль', en: 'Assess your profile' },
  onbSlideAssessBody: { ru: '12 коротких тестов (≈12 минут) → radar chart твоих сильных и слабых сторон + персональные рекомендации игр. Повторяй раз в 3 месяца чтобы видеть прогресс.', en: '12 short tests (≈12 minutes) → a radar chart of your strengths and weaknesses + personal game recommendations. Repeat every 3 months to track progress.' },
  onbSlideProfilesTitle: { ru: 'Профили под цель', en: 'Goal-based profiles' },
  onbSlideProfilesBody: { ru: '11 тематических (Шахматы, Дети, Скорочтение, NZT-48, Водители, 50+, Предприниматели, Студенты ЕГЭ, Женщины, Полиглот, ODV999) — каждый со своим набором игр и плейлистом.', en: '11 themed (Chess, Kids, Speed reading, NZT-48, Drivers, 50+, Entrepreneurs, Exam students, Women, Polyglot, ODV999) — each with its own set of games and playlist.' },
  onbSlideDataTitle: { ru: 'Данные надёжны', en: 'Your data is safe' },
  onbSlideDataBody: { ru: 'Каждая сессия сохраняется и локально, и в облаке. Очистка кэша браузера = не страшно. История за месяцы и годы — твоя.', en: 'Every session is saved both locally and in the cloud. Clearing your browser cache is no problem. Months and years of history are yours.' },
  onbSlideRemindTitle: { ru: 'Напоминания', en: 'Reminders' },
  onbSlideRemindBody: { ru: 'Одно мягкое напоминание утром в 9:00 — и тренировка не потеряется в делах. Время меняется в Settings, отключить можно там же.', en: 'One gentle reminder at 9:00 AM keeps your training on track. Change the time or turn it off anytime in Settings.' },
  onbSlideGoTitle: { ru: 'Поехали!', en: 'Let’s go!' },
  onbSlideGoBody: { ru: 'Лучший способ понять PsyGames — сыграть прямо сейчас. Первый раунд займёт пару минут.', en: 'The best way to get PsyGames is to play right now. Your first round takes a couple of minutes.' },

  // BossRound — интро/HUD задач босса (makeTask → introKey/hudKey)
  bossIntroLightning: { ru: 'Какой цифры НЕ ХВАТАЕТ в ряду?', en: 'Which digit is MISSING?' },
  bossHudLightning: { ru: 'Впиши пропуск', en: 'Fill the gap' },
  bossIntroCompleteline: { ru: 'Дополни ряд до 1–9 — какой цифры нет?', en: 'Complete 1-9 — which digit is missing?' },
  bossHudCompleteline: { ru: 'Недостающая цифра', en: 'Missing digit' },
  bossIntroFinderror: { ru: 'Найди ОШИБКУ — цифра повторяется в строке', en: 'Find the ERROR — a repeat in a row' },
  bossHudFinderror: { ru: 'Тапни повтор', en: 'Tap the repeat' },
  bossIntroOddletter: { ru: 'Найди ЛИШНЮЮ — гласную среди согласных', en: 'Find the ODD letter — the vowel' },
  bossHudOddletter: { ru: 'Тапни гласную', en: 'Tap the vowel' },
  bossIntroGonogo: { ru: 'Тапни только ЗЕЛЁНЫЙ, подави остальные', en: 'Tap only GREEN' },
  bossHudGonogo: { ru: 'Зелёный!', en: 'Green!' },
  bossIntroCounting: { ru: 'Теперь СЛОЖИ подсвеченные числа — не ищи по порядку!', en: 'Now ADD the highlighted numbers!' },
  bossHudCounting: { ru: 'Сумма подсвеченных?', en: 'Sum of highlighted?' },

  // FeedbackWidget — категории репорта (KINDS[].labelKey)
  fbKindConfusion: { ru: 'Непонятно', en: 'Confusing' },
  fbKindBug: { ru: 'Не работает', en: 'Broken' },
  fbKindIdea: { ru: 'Идея', en: 'Idea' },

  // Питомец Синапс — имена стадий (бывший STAGE_NAMES в services/pet.ts, 1:1 с сайта)
  petStage1: { ru: 'Искра', en: 'Spark' },
  petStage2: { ru: 'Импульс', en: 'Impulse' },
  petStage3: { ru: 'Созвездие', en: 'Constellation' },

  // Титулы уровней профиля (бывшие LEVEL_TITLE_RU/EN в services/tokens.ts, t(lvl.titleKey))
  levelTitle0: { ru: 'Новичок', en: 'Rookie' },
  levelTitle1: { ru: 'Ученик', en: 'Student' },
  levelTitle2: { ru: 'Игрок', en: 'Player' },
  levelTitle3: { ru: 'Боец', en: 'Fighter' },
  levelTitle4: { ru: 'Эксперт', en: 'Expert' },
  levelTitle5: { ru: 'Мастер', en: 'Master' },
  levelTitle6: { ru: 'Гроссмейстер', en: 'Grandmaster' },
  levelTitle7: { ru: 'Виртуоз', en: 'Virtuoso' },
  levelTitle8: { ru: 'Гуру', en: 'Guru' },
  levelTitle9: { ru: 'Легенда', en: 'Legend' },
  levelTitle10: { ru: 'Кибермозг', en: 'Cyberbrain' },
  // Продолжение общей лестницы профиля; пороги рядом в services/tokens.ts.
  levelTitle11: { ru: 'Навигатор внимания', en: 'Focus Navigator' },
  levelTitle12: { ru: 'Следопыт памяти', en: 'Memory Pathfinder' },
  levelTitle13: { ru: 'Искатель закономерностей', en: 'Pattern Seeker' },
  levelTitle14: { ru: 'Собиратель связей', en: 'Connection Collector' },
  levelTitle15: { ru: 'Хранитель фокуса', en: 'Focus Keeper' },
  levelTitle16: { ru: 'Мастер наблюдения', en: 'Master Observer' },
  levelTitle17: { ru: 'Ловец деталей', en: 'Detail Catcher' },
  levelTitle18: { ru: 'Проводник мыслей', en: 'Guide of Thoughts' },
  levelTitle19: { ru: 'Исследователь сигналов', en: 'Signal Explorer' },
  levelTitle20: { ru: 'Картограф памяти', en: 'Memory Cartographer' },
  levelTitle21: { ru: 'Тактик внимания', en: 'Attention Tactician' },
  levelTitle22: { ru: 'Мастер ритма', en: 'Rhythm Master' },
  levelTitle23: { ru: 'Стратег поиска', en: 'Search Strategist' },
  levelTitle24: { ru: 'Настройщик фокуса', en: 'Focus Tuner' },
  levelTitle25: { ru: 'Хранитель последовательностей', en: 'Sequence Keeper' },
  levelTitle26: { ru: 'Шифровальщик', en: 'Code Maker' },
  levelTitle27: { ru: 'Разгадчик шифров', en: 'Code Breaker' },
  levelTitle28: { ru: 'Мастер переключения', en: 'Switching Master' },
  levelTitle29: { ru: 'Строитель схем', en: 'Schema Builder' },
  levelTitle30: { ru: 'Архитектор решений', en: 'Solution Architect' },
  levelTitle31: { ru: 'Механик логики', en: 'Logic Mechanic' },
  levelTitle32: { ru: 'Мастер точности', en: 'Precision Master' },
  levelTitle33: { ru: 'Режиссёр внимания', en: 'Attention Director' },
  levelTitle34: { ru: 'Хранитель равновесия', en: 'Balance Keeper' },
  levelTitle35: { ru: 'Тактик решений', en: 'Decision Tactician' },
  levelTitle36: { ru: 'Скульптор памяти', en: 'Memory Sculptor' },
  levelTitle37: { ru: 'Плетельщик узоров', en: 'Pattern Weaver' },
  levelTitle38: { ru: 'Виртуоз счёта', en: 'Number Virtuoso' },
  levelTitle39: { ru: 'Мастер маршрутов', en: 'Route Master' },
  levelTitle40: { ru: 'Инженер связей', en: 'Connection Engineer' },
  levelTitle41: { ru: 'Лоцман мыслей', en: 'Thought Pilot' },
  levelTitle42: { ru: 'Навигатор пространства', en: 'Spatial Navigator' },
  levelTitle43: { ru: 'Мастер перспективы', en: 'Perspective Master' },
  levelTitle44: { ru: 'Исследователь граней', en: 'Facet Explorer' },
  levelTitle45: { ru: 'Хранитель ориентиров', en: 'Landmark Keeper' },
  levelTitle46: { ru: 'Конструктор мысленных карт', en: 'Mind Map Builder' },
  levelTitle47: { ru: 'Виртуоз поворотов', en: 'Rotation Virtuoso' },
  levelTitle48: { ru: 'Мастер лабиринтов', en: 'Maze Master' },
  levelTitle49: { ru: 'Стратег пространства', en: 'Spatial Strategist' },
  levelTitle50: { ru: 'Картограф разума', en: 'Mind Cartographer' },
  levelTitle51: { ru: 'Мастер ассоциаций', en: 'Association Master' },
  levelTitle52: { ru: 'Хранитель образов', en: 'Image Keeper' },
  levelTitle53: { ru: 'Ткач воспоминаний', en: 'Memory Weaver' },
  levelTitle54: { ru: 'Наставник мнемоник', en: 'Mnemonic Mentor' },
  levelTitle55: { ru: 'Кузнец связей', en: 'Connection Smith' },
  levelTitle56: { ru: 'Коллекционер открытий', en: 'Discovery Collector' },
  levelTitle57: { ru: 'Виртуоз памяти', en: 'Memory Virtuoso' },
  levelTitle58: { ru: 'Архивариус мыслей', en: 'Thought Archivist' },
  levelTitle59: { ru: 'Хранитель мозаики', en: 'Mosaic Keeper' },
  levelTitle60: { ru: 'Создатель дворцов памяти', en: 'Memory Palace Builder' },
  levelTitle61: { ru: 'Мастер выбора', en: 'Choice Master' },
  levelTitle62: { ru: 'Лоцман скорости', en: 'Speed Pilot' },
  levelTitle63: { ru: 'Стратег перемен', en: 'Change Strategist' },
  levelTitle64: { ru: 'Маэстро ритма', en: 'Rhythm Maestro' },
  levelTitle65: { ru: 'Хранитель ясности', en: 'Clarity Keeper' },
  levelTitle66: { ru: 'Алхимик внимания', en: 'Attention Alchemist' },
  levelTitle67: { ru: 'Создатель тактик', en: 'Tactics Maker' },
  levelTitle68: { ru: 'Мастер сложных решений', en: 'Complex Decision Master' },
  levelTitle69: { ru: 'Виртуоз сосредоточения', en: 'Concentration Virtuoso' },
  levelTitle70: { ru: 'Маэстро решений', en: 'Decision Maestro' },
  levelTitle71: { ru: 'Искатель горизонтов', en: 'Horizon Seeker' },
  levelTitle72: { ru: 'Проводник открытий', en: 'Discovery Guide' },
  levelTitle73: { ru: 'Собиратель созвездий', en: 'Constellation Collector' },
  levelTitle74: { ru: 'Мастер головоломок', en: 'Puzzle Master' },
  levelTitle75: { ru: 'Хранитель кристаллов', en: 'Crystal Keeper' },
  levelTitle76: { ru: 'Огранщик идей', en: 'Idea Polisher' },
  levelTitle77: { ru: 'Творец кристаллов', en: 'Crystal Maker' },
  levelTitle78: { ru: 'Инженер озарений', en: 'Insight Engineer' },
  levelTitle79: { ru: 'Виртуоз открытий', en: 'Discovery Virtuoso' },
  levelTitle80: { ru: 'Архитектор созвездий', en: 'Constellation Architect' },
  levelTitle81: { ru: 'Исследователь синапсов', en: 'Synapse Explorer' },
  levelTitle82: { ru: 'Проводник нейронов', en: 'Neural Guide' },
  levelTitle83: { ru: 'Мастер импульсов', en: 'Impulse Master' },
  levelTitle84: { ru: 'Настройщик связей', en: 'Connection Tuner' },
  levelTitle85: { ru: 'Хранитель нейронных путей', en: 'Neural Path Keeper' },
  levelTitle86: { ru: 'Виртуоз синапсов', en: 'Synapse Virtuoso' },
  levelTitle87: { ru: 'Инженер импульсов', en: 'Impulse Engineer' },
  levelTitle88: { ru: 'Маэстро нейронов', en: 'Neural Maestro' },
  levelTitle89: { ru: 'Создатель нейросетей', en: 'Neural Network Builder' },
  levelTitle90: { ru: 'Архитектор синапсов', en: 'Synapse Architect' },
  levelTitle91: { ru: 'Мастер синтеза', en: 'Synthesis Master' },
  levelTitle92: { ru: 'Хранитель знаний', en: 'Knowledge Keeper' },
  levelTitle93: { ru: 'Инженер воображения', en: 'Imagination Engineer' },
  levelTitle94: { ru: 'Виртуоз логики', en: 'Logic Virtuoso' },
  levelTitle95: { ru: 'Кузнец идей', en: 'Idea Smith' },
  levelTitle96: { ru: 'Маэстро внимания', en: 'Attention Maestro' },
  levelTitle97: { ru: 'Хранитель горизонтов', en: 'Horizon Keeper' },
  levelTitle98: { ru: 'Стратег разума', en: 'Mind Strategist' },
  levelTitle99: { ru: 'Легенда Синапса', en: 'Legend of Synapse' },
  levelTitle100: { ru: 'Архитектор разума', en: 'Mind Architect' },

  // Конфликт внимания — подписи типа конфликта (SUB_GAMES[].typeKey)
  acTypeStroop: { ru: 'Цвет vs Слово', en: 'Color vs Word' },
  acTypeStroopEmotional: { ru: 'Цвет vs Эмоция', en: 'Color vs Emotion' },
  acTypeFlanker: { ru: 'Центр vs Бока', en: 'Center vs Flankers' },
  acTypeSimon: { ru: 'Цвет vs Позиция', en: 'Color vs Position' },

  // Span-хаб — подписи модальности (games/span.tsx SUB_GAMES[].typeKey;
  // forward/backward — психометрические термины, оставлены латиницей во всех языках)
  spanTypeDigit: { ru: 'Цифры · forward + backward', en: 'Digits · forward + backward' },
  spanTypeSpatialFwd: { ru: 'Пространство · forward', en: 'Spatial · forward' },
  spanTypeSpatialBwd: { ru: 'Пространство · backward', en: 'Spatial · backward' },

  // Напоминания — тексты локальных уведомлений (services/reminders.ts, translateFor)
  remindMorningTitle: { ru: '💜 Синапс ждёт тебя', en: '💜 Synapse is waiting' },
  remindMorningBody: { ru: 'Доброе утро! Утренний комплекс готов — 5-10 минут, и я подрасту', en: 'Good morning! Your warm-up is ready — 5-10 min and I grow a little' },
  remindEveningTitle: { ru: '🌙 Синапс зевает', en: '🌙 Synapse is yawning' },
  remindEveningBody: { ru: 'Спокойный вечерний комплекс — завершим день вместе?', en: 'A calm evening session — shall we wind down the day together?' },

  // Statistics — пустое состояние (был сломанный тернар t('language') === 'ru')
  statsEmptyHint: { ru: 'Сыграйте несколько игр, чтобы увидеть статистику', en: 'Play some games to see statistics' },

  // «Мозг сегодня» — вердикт зарядки (services/warmup.ts brainTodayVerdict, {d} = ±NN процентов)
  brainDeltaUp: { ru: 'Сегодня на {d}% выше среднего — ты в форме.', en: "Today is {d}% above your average — you're in good shape." },
  brainDeltaDown: { ru: 'Сегодня на {d}% ниже среднего — возможно недосып или стресс.', en: 'Today is {d}% below your average — maybe poor sleep or stress.' },
  brainDeltaNorm: { ru: 'Сегодня в твоей норме ({d}%).', en: 'Today is within your normal range ({d}%).' },

  // AppErrorBoundary — крэш-экран (вне провайдеров → translateFor + navigator.language)
  crashTitle: { ru: 'Что-то сломалось', en: 'Something broke' },
  crashHint: { ru: 'Отчёт об ошибке уже отправлен. Твои данные целы — они хранятся локально.', en: 'The error report has been sent. Your data is safe — it is stored locally.' },
  crashRestart: { ru: 'ПЕРЕЗАПУСТИТЬ', en: 'RESTART' },

  // Магазин — имена/описания косметики (COSMETICS[].nameKey/descKey в services/cosmetics.ts)
  cosName_accent_gold: { ru: 'Золото', en: 'Gold' },
  cosName_accent_neon: { ru: 'Неон', en: 'Neon' },
  cosName_accent_ocean: { ru: 'Океан', en: 'Ocean' },
  cosName_accent_rose: { ru: 'Роза', en: 'Rose' },
  cosName_accent_emerald: { ru: 'Изумруд', en: 'Emerald' },
  cosName_accent_lavender: { ru: 'Лаванда', en: 'Lavender' },
  cosName_accent_crimson: { ru: 'Багрянец', en: 'Crimson' },
  cosName_accent_cyan: { ru: 'Бирюза', en: 'Cyan' },
  cosName_accent_tangerine: { ru: 'Мандарин', en: 'Tangerine' },
  cosName_accent_indigo: { ru: 'Индиго', en: 'Indigo' },
  cosName_accent_coral: { ru: 'Коралл', en: 'Coral' },
  cosName_accent_slate: { ru: 'Графит', en: 'Slate' },
  cosName_accent_copper: { ru: 'Медь', en: 'Copper' },
  cosName_accent_mint: { ru: 'Мята', en: 'Mint' },
  cosName_accent_magenta: { ru: 'Маджента', en: 'Magenta' },
  cosDesc_accent_gold: { ru: 'Тёплый янтарный акцент — солидно, премиально', en: 'Warm amber accent — premium feel' },
  cosDesc_accent_neon: { ru: 'Кислотно-зелёный — энергично, киберпанк', en: 'Acid green — energetic, cyberpunk' },
  cosDesc_accent_ocean: { ru: 'Глубокий синий — спокойно и ясно', en: 'Deep blue — calm and clear' },
  cosDesc_accent_rose: { ru: 'Яркая фуксия — живо и тепло', en: 'Bright fuchsia — lively and warm' },
  cosDesc_accent_emerald: { ru: 'Сочный зелёный — свежо и природно', en: 'Lush green — fresh and natural' },
  cosDesc_accent_lavender: { ru: 'Мягкий фиолет — спокойная роскошь', en: 'Soft violet — calm luxury' },
  cosDesc_accent_crimson: { ru: 'Насыщенный красный — уверенно и дерзко', en: 'Deep red — bold and confident' },
  cosDesc_accent_cyan: { ru: 'Прохладный бирюзовый — свежо и технично', en: 'Cool cyan — fresh and technical' },
  cosDesc_accent_tangerine: { ru: 'Сочный оранжевый — бодро и заметно', en: 'Juicy orange — punchy and visible' },
  cosDesc_accent_indigo: { ru: 'Глубокий сине-фиолетовый — ночное небо', en: 'Deep blue-violet — night sky' },
  cosDesc_accent_coral: { ru: 'Тёплый розово-красный — живо и уютно', en: 'Warm pink-red — lively and cosy' },
  cosDesc_accent_slate: { ru: 'Строгий серо-синий — минимализм', en: 'Cool grey-blue — minimalist' },
  cosDesc_accent_copper: { ru: 'Тёплый медный — винтажно и благородно', en: 'Warm copper — vintage and noble' },
  cosDesc_accent_mint: { ru: 'Мятно-бирюзовый — лёгкость и чистота', en: 'Minty teal — light and clean' },
  cosDesc_accent_magenta: { ru: 'Яркая фуксия-2 — смело и заметно', en: 'Bold magenta — loud and visible' },
  cosName_sound_retro: { ru: 'Ретро', en: 'Retro' },
  cosName_sound_soft: { ru: 'Мягкий', en: 'Soft' },
  cosName_sound_arcade: { ru: 'Аркада', en: 'Arcade' },
  cosName_sound_crystal: { ru: 'Хрусталь', en: 'Crystal' },
  cosName_sound_deep: { ru: 'Глубина', en: 'Deep' },
  cosName_sound_chipbass: { ru: 'Чип-бас', en: 'Chip Bass' },
  cosName_sound_buzz: { ru: 'Дрель', en: 'Buzz' },
  cosDesc_sound_retro: { ru: '8-битный квадратный синтез — как старая консоль', en: '8-bit square synth — retro console' },
  cosDesc_sound_soft: { ru: 'Тёплый треугольный тон — мягче дефолта', en: 'Warm triangle tone — softer' },
  cosDesc_sound_arcade: { ru: 'Звонкий пилообразный — ярко, по-аркадному', en: 'Bright sawtooth — punchy arcade' },
  cosDesc_sound_crystal: { ru: 'Высокий чистый тон — звонко и лёгко', en: 'High clean tone — bright and airy' },
  cosDesc_sound_deep: { ru: 'Низкий бархатный тон — солидно и спокойно', en: 'Low velvety tone — calm and solid' },
  cosDesc_sound_chipbass: { ru: 'Низкий квадратный — басовитый 8-бит', en: 'Low square wave — bassy chiptune' },
  cosDesc_sound_buzz: { ru: 'Высокий пилообразный — резко и дерзко', en: 'High sawtooth — sharp and punchy' },
  cosName_frame_gold: { ru: 'Золотая рамка', en: 'Gold frame' },
  cosName_frame_crimson: { ru: 'Багровая рамка', en: 'Crimson frame' },
  cosName_frame_azure: { ru: 'Лазурная рамка', en: 'Azure frame' },
  cosName_frame_emerald: { ru: 'Изумрудная рамка', en: 'Emerald frame' },
  cosName_frame_violet: { ru: 'Фиолетовая рамка', en: 'Violet frame' },
  cosName_frame_silver: { ru: 'Серебряная рамка', en: 'Silver frame' },
  cosDesc_frame_gold: { ru: 'Тёплая янтарная обводка чипа профиля', en: 'Warm amber outline for your profile chip' },
  cosDesc_frame_crimson: { ru: 'Насыщенно-красная обводка — дерзко', en: 'Bold red outline' },
  cosDesc_frame_azure: { ru: 'Ясный голубой контур', en: 'Clear sky-blue outline' },
  cosDesc_frame_emerald: { ru: 'Сочный зелёный контур', en: 'Lush green outline' },
  cosDesc_frame_violet: { ru: 'Мягкий фиолетовый контур', en: 'Soft violet outline' },
  cosDesc_frame_silver: { ru: 'Строгий серебристый контур', en: 'Cool silver outline' },
  cosName_title_focused: { ru: 'Сфокусированный', en: 'Focused' },
  cosName_title_sharp: { ru: 'Острый ум', en: 'Sharp Mind' },
  cosName_title_strategist: { ru: 'Стратег', en: 'Strategist' },
  cosName_title_owl: { ru: 'Сова разума', en: 'Mind Owl' },
  cosName_title_unstoppable: { ru: 'Неудержимый', en: 'Unstoppable' },
  cosName_title_grandmaster: { ru: 'Гроссмейстер', en: 'Grandmaster' },
  cosName_title_legend: { ru: 'Легенда', en: 'Legend' },
  cosName_title_cyberbrain: { ru: 'Кибермозг', en: 'Cyberbrain' },
  cosName_frame_onyx: { ru: 'Оникс', en: 'Onyx' },
  cosDesc_frame_onyx: { ru: 'Глубокая чёрная рамка — статус без крика', en: 'A deep black frame — quiet status' },
  cosName_title_comet: { ru: 'Комета', en: 'Comet' },
  cosName_title_diamond: { ru: 'Бриллиант', en: 'Diamond' },
  cosName_title_infinity: { ru: 'Бесконечный', en: 'Infinite' },
  cosDesc_title_generic: { ru: 'Титул под именем профиля', en: 'Title shown under your profile name' },
  cosDesc_title_cyberbrain: { ru: 'Косметический титул с названием 10-го ранга профиля', en: 'A cosmetic title named after profile rank 10' },
  cosName_avatar_owl: { ru: 'Сова', en: 'Owl' },
  cosName_avatar_fox: { ru: 'Лис', en: 'Fox' },
  cosName_avatar_gem: { ru: 'Кристалл', en: 'Gem' },
  cosName_avatar_lightning: { ru: 'Молния', en: 'Lightning' },
  cosName_avatar_star: { ru: 'Звезда', en: 'Star' },
  cosName_avatar_knight: { ru: 'Конь', en: 'Knight' },
  cosName_avatar_phoenix: { ru: 'Феникс', en: 'Phoenix' },
  cosName_avatar_robot: { ru: 'Робот', en: 'Robot' },
  cosName_avatar_brain: { ru: 'Мозг', en: 'Brain' },
  cosDesc_avatar_generic: { ru: 'Иконка профиля вместо стандартного бейджа', en: 'Profile icon replacing the default badge' },
  cosDesc_avatar_brain: { ru: 'Флагманский аватар — иконка профиля', en: 'Flagship avatar — profile icon' },

  // ── v1.137: хвост инлайн-тернаров `language === 'ru' ? … : …` (warmup-bridge/
  // warmup-complete/assessment-result + конфиг-карточки уровней всех игр).
  // Плейсхолдеры {n}/{w}/{p}/{d}/{r}/{c}/{g}/{o}/{m}/{a}/{b}/{e}/{k}/{l}/{h}/{t}/{max}
  // подставляются через .replace() при рендере.

  // Общие
  msShort: { ru: 'мс', en: 'ms' },
  shuffleBtn: { ru: 'Перемешать', en: 'Shuffle' },
  freePlay: { ru: 'Свободно', en: 'Free play' },
  playLevelN: { ru: 'Уровень {n} — играть', en: 'Play level {n}' },
  lvlTargetBtn: { ru: '🎯 Уровень {n} →', en: '🎯 Level {n} →' },
  leaderboardLabel: { ru: 'Топ игроков', en: 'Leaderboard' },
  // Подпись кнопки в играх с лестницей уровней: в рекорд идёт только партия первого
  // уровня (единственная конфигурация, одинаковая у всех), и подпись обязана это
  // сказать — иначе человек сыграет десятый и не поймёт, почему его нет в таблице.
  leaderboardLevel1: { ru: 'Топ игроков (уровень 1)', en: 'Leaderboard (level 1)' },
  timeIsUp: { ru: 'Время вышло', en: 'Time is up' },
  timeLeftLabel: { ru: 'Осталось', en: 'Time left' },
  themeLabel: { ru: 'Тема', en: 'Theme' },
  wordLangLabel: { ru: 'Язык слов', en: 'Word language' },
  anagramSquare: { ru: 'Слово-квадрат', en: 'Word square' },
  anagramClassicHint: { ru: 'Собери загаданное слово из перемешанных букв', en: 'Unscramble the hidden word' },
  anagramSquareHint: { ru: 'Четыре слова по краям поля из одного банка букв. Углы у соседних слов общие', en: 'Four words around the board from one letter bank. Neighbours share their corners' },
  anagramSquareCount: { ru: 'Раскладок в наборе: {n}', en: 'Puzzles in the set: {n}' },
  anagramSquareSolved: { ru: 'Собрано', en: 'Solved' },
  anagramSquareBank: { ru: 'Банк букв', en: 'Letter bank' },
  fwShowWords: { ru: 'Список слов', en: 'Word list' },
  fwShowWordsHint: { ru: 'Показывать слова рядом с полем — их надо найти, а не придумать', en: 'Show the words beside the grid — find them instead of guessing them' },
  anagramAllWords: { ru: 'Все слова', en: 'All words' },
  anagramAllWordsHint: { ru: 'Из одного набора букв найди все слова. Пустые клетки показывают, сколько букв в каждом', en: 'Find every word hidden in one set of letters. The empty cells show how long each one is' },
  anagramAllWordsLvlParams: { ru: 'Один набор букв · 8–22 слова · без лимита времени', en: 'One set of letters · 8–22 words · no time limit' },
  anagramAllWordsPass: { ru: 'Проход уровня: найдены все слова', en: 'Level passed: every word found' },
  fwDiagonals: { ru: 'Змейка', en: 'Snake' },
  fwStraight: { ru: 'Только прямые', en: 'Straight only' },
  fwLineLabel: { ru: 'Как ведётся линия', en: 'How the line runs' },
  anagramBonus: { ru: 'бонусных', en: 'bonus' },
  anagramSquareLvlParams: { ru: '4 слова по краям · 5 букв каждое · без лимита времени', en: 'Four words around the board · five letters each · no time limit' },
  anagramSquarePass: { ru: 'Проход уровня: собраны все четыре слова, промахов не больше двух', en: 'Level passed: all four words found with two misses or fewer' },
  // «Угадай слово» (19.12.2026) — пятый режим анаграмм, слово дня.
  anagramGuess: { ru: 'Угадай слово', en: 'Guess the Word' },
  anagramGuessIntroDesc: { ru: 'Загадано слово из 5 букв, на разгадку — 6 попыток. После каждой попытки буквы подсказывают: бирюзовая с точкой стоит на своём месте, фиолетовая с кольцом есть в слове, но в другом месте, серой в слове нет.\n\n📅 Слово дня одно для всех и меняется в полночь. Угадывай каждый день — растёт серия.', en: 'A 5-letter word is hidden; you have 6 tries. After each try the letters give hints: teal with a dot is in the right place, violet with a ring is in the word but elsewhere, grey is not in the word.\n\n📅 The word of the day is the same for everyone and changes at midnight. Solve it every day to grow your streak.' },
  anagramGuessHint: { ru: 'Угадай слово из 5 букв за 6 попыток', en: 'Guess the 5-letter word in 6 tries' },
  anagramGuessExact: { ru: 'на месте', en: 'right place' },
  anagramGuessPresent: { ru: 'есть, но не здесь', en: 'in the word, elsewhere' },
  anagramGuessAbsent: { ru: 'нет в слове', en: 'not in the word' },
  anagramGuessWin: { ru: 'Угадано с {n}-й попытки!', en: 'Solved in {n}!' },
  anagramGuessLose: { ru: 'Загадано: {w}', en: 'The word was {w}' },
  anagramGuessUnknown: { ru: 'Такого слова нет в словаре', en: 'Not in the word list' },
  anagramGuessShort: { ru: 'Нужно 5 букв', en: 'Need 5 letters' },
  anagramGuessTries: { ru: 'Попытки', en: 'Tries' },
  anagramGuessTeachOpen: { ru: 'Начни со слова, где много разных частых букв: {w}. Бирюзовая буква — на месте, фиолетовая — есть, но в другом месте, тусклая — её нет. Подходящих слов осталось: {n}', en: 'Start with a word full of different common letters: {w}. Teal — right letter, right spot; violet — in the word, but elsewhere; dim — not in the word. Words still possible: {n}' },
  anagramGuessTeachNarrow: { ru: '{w} — оставь бирюзовые буквы на местах, фиолетовые переставь, тусклые больше не бери. Подходящих слов осталось: {n}', en: '{w}: keep teal letters in place, move violet ones, drop dim ones. Words still possible: {n}' },
  anagramGuessTeachWin: { ru: '{w} — слово найдено. Попыток: {n}', en: '{w} — found it. Tries: {n}' },
  anagramGuessDaily: { ru: 'Слово дня', en: 'Word of the day' },
  anagramGuessTomorrow: { ru: 'Слово дня разгадано — новое завтра', en: 'Today’s word is done — a new one tomorrow' },
  anagramGuessMore: { ru: 'Ещё слово', en: 'Another word' },
  anagramGuessPracticeLabel: { ru: 'Тренировка — серия не меняется', en: 'Practice — streak unchanged' },
  anagramSquareEmpty: { ru: 'Для этого языка раскладок пока нет', en: 'No puzzles for this language yet' },
  passCorrect80Window: { ru: 'Проход уровня: ≥80% верных ответов (не успел в окно = ошибка)', en: 'To pass: ≥80% correct answers (missing the window counts as an error)' },
  trialsWindowParams: { ru: '{n} проб · окно ответа {w} с', en: '{n} trials · {w} s response window' },

  // Warmup bridge (между играми зарядки)
  startingInN: { ru: '⏱ Старт через {n}...', en: '⏱ Starting in {n}...' },
  ctaStartNow: { ru: 'СТАРТ СЕЙЧАС', en: 'START NOW' },

  // Warmup complete (итог зарядки)
  sessionNotFound: { ru: 'Сессия не найдена', en: 'Session not found' },
  warmupDoneTitle: { ru: 'ЗАРЯДКА ЗАВЕРШЕНА', en: 'WARM-UP COMPLETE' },
  warmupBreakdownTitle: { ru: "Разбор по навыкам", en: "Skill breakdown" },
  warmupBreakdownUp: { ru: "Сегодня лучше обычного: {skill}, +{pct}%", en: "Better than usual today: {skill}, +{pct}%" },
  warmupBreakdownDown: { ru: "Просело против обычного: {skill}, −{pct}%", en: "Below your usual: {skill}, −{pct}%" },
  warmupBreakdownFlat: { ru: "Сегодня всё в привычных пределах", en: "Everything is within your usual range today" },
  warmupBreakdownAdvice: { ru: "Стоит вернуться к этому: {skill}", en: "Worth coming back to this: {skill}" },
  warmupBreakdownNoHistory: { ru: "Игр без истории: {n} — их пока не с чем сравнить", en: "Games with no history: {n} — nothing to compare them with yet" },
  warmupStoppedTitle: { ru: 'ЗАРЯДКА ОСТАНОВЛЕНА', en: 'WARM-UP STOPPED' },
  personalBest: { ru: 'Личный рекорд', en: 'Personal best' },
  resultsTitle: { ru: 'Результаты', en: 'Results' },
  skippedGamesN: { ru: 'Пропущено: {n} игр', en: 'Skipped: {n} games' },
  totalScoreLabel: { ru: 'Общий счёт', en: 'Total score' },
  bestInCategory: { ru: '👑 Лучший в этой категории', en: '👑 Best in this category' },
  bestScoreN: { ru: 'Лучший: {n}', en: 'Best: {n}' },
  comboLine: { ru: '🔥 Комбо ×1.5! {n} чистых подряд · +{b}', en: '🔥 Combo ×1.5! {n} clean in a row · +{b}' },
  streakDayOne: { ru: '{n} день подряд', en: '{n} day in a row' },
  streakDaysMany: { ru: '{n} дней подряд', en: '{n} days in a row' },
  dontBreakStreak: { ru: 'Не сломай серию', en: "Don't break the streak" },
  brainTodayTitle: { ru: '🧠 МОЗГ СЕГОДНЯ', en: '🧠 BRAIN TODAY' },
  remindTomorrowQ: { ru: 'Напомнить завтра?', en: 'Remind you tomorrow?' },
  remindTomorrowBody: { ru: 'Одно мягкое напоминание утром в 9:00 — и стрик не сгорит. Время меняется в Settings.', en: 'One gentle reminder at 9:00 AM keeps your streak alive. Change the time in Settings.' },
  ctaEnable: { ru: 'ВКЛЮЧИТЬ', en: 'ENABLE' },
  remindSetMorning: { ru: '✓ Напомню утром в 9:00', en: '✓ Will remind you at 9:00 AM' },
  ctaAgain: { ru: 'ЕЩЁ РАЗ', en: 'AGAIN' },

  // Assessment result (когнитивный профиль)
  calcResults: { ru: 'Считаем результаты...', en: 'Calculating results...' },
  cogProfileTitle: { ru: 'ТВОЙ КОГНИТИВНЫЙ ПРОФИЛЬ', en: 'YOUR COGNITIVE PROFILE' },
  domains12: { ru: '12 доменов', en: '12 domains' },
  byDomain: { ru: 'По доменам', en: 'By domain' },
  percentileN: { ru: '{n}-й перцентиль', en: '{n}th percentile' },
  domainWeak: { ru: 'СЛАБО', en: 'WEAK' },
  domainStrong: { ru: 'СИЛЬНО', en: 'STRONG' },
  domainAvg: { ru: 'СРЕД', en: 'AVG' },
  insightTitle: { ru: 'РАЗБОР', en: 'INSIGHT' },
  recommendedGames: { ru: 'Рекомендованные игры (для слабых доменов)', en: 'Recommended games (for weak domains)' },
  saveProfileBtn: { ru: 'СОХРАНИТЬ ПРОФИЛЬ', en: 'SAVE PROFILE' },
  profileSavedBtn: { ru: 'ПРОФИЛЬ СОХРАНЁН ✓', en: 'PROFILE SAVED ✓' },
  assessRepeatNote: { ru: 'Повторный прогон через 3 месяца покажет реальный прогресс по каждому домену.', en: 'A repeat run in 3 months will show real progress in each domain.' },
  todayPlanTitle: { ru: 'План на сегодня', en: "Today's plan" },
  todayPlanProgress: { ru: "Сделано {n} из {total}", en: "Done {n} of {total}" },
  todayPlanTomorrow: { ru: "Что завтра", en: "Tomorrow" },
  todayPlanDone: { ru: "сделано", en: "done" },
  todayPlanSummary: { ru: "Итог дня", en: "Day summary" },
  todayPlanFirst: { ru: "{game}: {v} очков — первый результат", en: "{game}: {v} points — first result" },
  todayPlanDelta: { ru: "{game}: {a} → {b} очков", en: "{game}: {a} → {b} points" },
  todayPlanCard: { ru: 'План на сегодня: {n} из {total}', en: "Today's plan: {n} of {total}" },
  assessRepeatTitle: { ru: 'Повторный замер: было → стало', en: 'Retest: before → after' },
  assessNotTaken: { ru: 'не пройден — в счёт не идёт', en: 'not taken — not counted' },
  assessMissingBadge: { ru: 'НЕ ПРОЙДЕН', en: 'NOT TAKEN' },
  assessShiftBetter: { ru: 'ЛУЧШЕ', en: 'BETTER' },
  assessShiftWorse: { ru: 'ХУЖЕ', en: 'WORSE' },
  assessShiftSame: { ru: 'ТАК ЖЕ', en: 'SAME' },
  assessShiftNone: { ru: 'НЕТ ПАРЫ', en: 'NO PAIR' },
  assessUnit_maxSpan: { ru: 'цифр в ряду', en: 'digits in a row' },
  assessUnit_span: { ru: 'кубиков в ряду', en: 'blocks in a row' },
  assessUnit_d_prime: { ru: 'd′ (точность)', en: 'd′ (accuracy)' },
  assessUnit_validity_effect_ms: { ru: 'мс потери на ложной подсказке', en: 'ms lost on a false cue' },
  assessUnit_rt_variability: { ru: '% разброс реакции', en: '% reaction spread' },
  assessUnit_rate_per_min: { ru: 'символов в минуту', en: 'symbols per minute' },
  assessUnit_flanker_effect_ms: { ru: 'мс помехи от соседей', en: 'ms of flanker interference' },
  assessUnit_switch_cost_ms: { ru: 'мс на смену правила', en: 'ms per rule switch' },
  assessUnit_hit_rate: { ru: '% верных', en: '% correct' },
  assessUnit_angle_response_slope: { ru: 'мс на градус поворота', en: 'ms per degree of rotation' },
  assessUnit_word_count: { ru: 'слов за минуту', en: 'words per minute' },
  assessUnit_adj_avg_pumps: { ru: 'накачек на шар', en: 'pumps per balloon' },

  // Судоку
  sudokuModeLevels: { ru: 'Уровни', en: 'Levels' },
  sudokuModeFree: { ru: 'Свободно', en: 'Free' },
  samuraiTitle: { ru: 'Самурай', en: 'Samurai' },
  sudokuSamuraiTeaser: { ru: 'Пять сеток 9×9 с общими угловыми блоками.', en: 'Five overlapping 9×9 grids sharing corner blocks.' },
  blanksLabel: { ru: 'пусто', en: 'blanks' },
  hintsLabel: { ru: 'подсказок', en: 'hints' },
  sudokuNextUnlocks: { ru: 'Прошёл — откроется следующий, сложнее.', en: 'Beat it — the next unlocks, harder.' },
  sudokuColorMode: { ru: 'Цвет', en: 'Color' },
  sudokuColorHint: { ru: 'Коснись клетки; повторный тап снимает цвет.', en: 'Tap a cell; tap it again to remove the color.' },
  // Названия приёмов решения — подпись НАСТОЯЩЕЙ сложности сетки во фрактале.
  // Не объявленной уровнем, а измеренной решателем: с уровня 21 сетки берутся из
  // библиотеки заготовок, и «что задумано» с «что вышло» расходятся по построению.
  fracTechSingle: { ru: 'Голый одиночка', en: 'Naked single' },
  fracTechHidden: { ru: 'Скрытый одиночка', en: 'Hidden single' },
  fracTechLocked: { ru: 'Связанные кандидаты', en: 'Locked candidates' },
  fracTechPair: { ru: 'Голая пара', en: 'Naked pair' },
  fracTechHiddenPair: { ru: 'Скрытая пара', en: 'Hidden pair' },
  fracTechXwing: { ru: 'X-wing', en: 'X-wing' },
  sudokuPencilMode: { ru: 'Пометки', en: 'Notes' },
  // «Кошки» (Queens / Star Battle) — новая игра раздела «Судоку», решение Дениса 24.09.2026.
  // Экран рождается сразу нативным, веб-версии у игры нет: ключи заводятся здесь, потому
  // что словарь один на два стека (flutter/tools/embed-l10n.mjs вырезает из него ровно то,
  // что зовут нативные экраны).
  catsTitle: { ru: 'Кошки', en: 'Cats' },
  catsDesc: { ru: 'Поставь по одной кошке в каждую строку, каждый столбец и каждый цвет. Кошки не касаются друг друга — даже углами.', en: 'Place one cat in every row, every column and every colour. Cats may not touch — not even diagonally.' },
  catsType: { ru: 'Цветные области · поле 6–10', en: 'Colour regions · board 6–10' },
  catsRuleColor: { ru: 'На каждый цвет — одна кошка', en: 'One cat per colour' },
  catsRuleLine: { ru: 'В каждой строке и столбце — одна кошка', en: 'One cat per row and column' },
  catsRuleTouch: { ru: 'Кошки не могут соприкасаться, даже углами', en: 'Cats may not touch, not even diagonally' },
  catsHowPress: { ru: 'Долгое нажатие вскрывает кошку, короткое ставит пометку ✕', en: 'Long press reveals a cat; a short tap marks ✕' },
  // Имена приёмов для разбора по шагам: каждый ход в разборе назван словом, иначе
  // разбор превращается в показ ответа (правило проекта, цель Дениса 24.09.2026).
  catsWhyRegion: { ru: 'В этом цвете осталось одно место', en: 'Only one square left in this colour' },
  catsWhyRow: { ru: 'В этой строке осталось одно место', en: 'Only one square left in this row' },
  catsWhyColumn: { ru: 'В этом столбце осталось одно место', en: 'Only one square left in this column' },
  catsWhyTrial: { ru: 'Вынужденного хода нет — дальше перебор', en: 'No forced move — search from here' },
  catsHintBranch: { ru: "Если поставить кота в клетку ({row}, {col}), каждый ход в развилке приводит к тупику.", en: "Putting a cat at ({row}, {col}) leads to a dead end in every branch." },
  catsHintContradiction: { ru: "Если поставить кота в клетку ({row}, {col}), одна из групп останется без места.", en: "Putting a cat at ({row}, {col}) would leave a group with nowhere to place its cat." },
  catsHintTouch: { ru: "Кошка в одной из исключённых клеток оставила бы другую группу без места.", en: "A cat in an eliminated square would leave another group without a place." },
  catsHintLock: { ru: "Распределение кандидатов между группами исключает лишние клетки.", en: "Matching candidate groups rules out the other squares." },
  catsHintNoProof: { ru: "Подсказка пока не нашла доказанный ход.", en: "The hint could not prove a move from here." },
  // Пилот генератора уровней судоку (§10 шаг 3): пункт меню паузы и кнопка после проигрыша.
  sudokuPilotOn: { ru: 'Уровни от генератора (пилот)', en: 'Generated levels (pilot)' },
  sudokuPilotOff: { ru: 'Вернуться к лестнице уровней', en: 'Back to the level ladder' },
  sudokuLadderComplete: { ru: 'Вся лестница уровней пройдена! Дальше — доски от генератора под ваш уровень.', en: 'You have finished the whole level ladder! Next: generated boards matched to your level.' },
  sudokuRepeatSame: { ru: 'Ещё раз эту же', en: 'Same difficulty again' },
  // Значки вместо цифр (задача f1e1ff9c): пункт паузы и спрятанное слово Wordoku после победы.
  sudokuSkinLetters: { ru: 'Буквы вместо цифр', en: 'Letters instead of digits' },
  sudokuSkinAnimals: { ru: 'Звери вместо цифр', en: 'Animals instead of digits' },
  sdkRule_friends: { ru: '🐱 рядом с 🐭', en: '🐱 next to 🐭' },
  digitsCandy: { ru: 'Конфетные', en: 'Candy' },
  sudokuHiddenWord: { ru: 'Спрятанное слово: {w}', en: 'Hidden word: {w}' },
  sudokuPencilHint: { ru: 'Выбери клетку и жми цифры — они встанут в угол мелким. Повторный тап снимает пометку.', en: 'Pick a cell and tap digits — they go into the corner as small marks. Tap again to remove one.' },
  killerCageRule: { ru: 'Цифры в каждой цветной группе в сумме дают число в её углу и не повторяются.', en: 'Digits in each coloured cage add up to the number in its corner and never repeat.' },
  boardSize: { ru: 'Размер поля', en: 'Board size' },
  digitsLabel: { ru: 'Цифры', en: 'Digits' },
  digitsPlain: { ru: 'Обычные', en: 'Plain' },
  digitsDrawn: { ru: 'Рисованные', en: 'Drawn' },
  digitStyle: { ru: 'Стиль цифр', en: 'Digit style' },
  rulesWord: { ru: 'правила', en: 'rules' },
  outOfLives: { ru: 'Жизни закончились', en: 'Out of lives' },
  outOfLivesHint: { ru: 'Ошибок: {n} из {n}. Сыграй заново — поле новое.', en: 'Mistakes: {n} of {n}. Play again — fresh board.' },
  timeErrorsLine: { ru: 'Время {t}с · ошибок {n}', en: 'Time {t}s · errors {n}' },
  sudokuMenu: { ru: 'Меню судоку', en: 'Sudoku menu' },
  sudokuAnimalsRule: { ru: 'Каждый зверь встречается ровно один раз в каждой строке, столбце и блоке. Нажми пустую клетку, потом подходящего зверя.', en: 'Each animal appears exactly once in every row, column and box. Tap an empty cell, then the animal that fits.' },
  sudokuBaseRule: { ru: 'Базово: каждая цифра 1–{n} ровно один раз в строке, столбце и блоке.', en: 'Base: each digit 1–{n} exactly once per row, column and box.' },
  sudokuKillerRule: { ru: 'Киллер: поле разбито на рамки-группы. Цифры группы дают указанную сумму и не повторяются внутри рамки.', en: 'Killer: the board is split into cages. Digits in a cage sum to its clue and don’t repeat inside it.' },
  /**
   * Судоку — справка ТЕКУЩЕГО уровня (services/sudoku-level-help.ts).
   * Правило говорит, ЧТО запрещено; эти строки говорят, КАК искать ход. Живой
   * замер 07.09.2026: на кривых блоках игрок просидел 3 ч 18 мин, ни разу не
   * взяв подсказку, — правило варианта он видел, приёма не знал.
   */
  sudokuHowLabel: { ru: 'Чем берётся эта доска', en: 'How this board cracks' },
  sudokuHowNakedSingle: { ru: 'Голый одиночка. Возьми пустую клетку и вычеркни всё, что уже стоит в её строке, столбце и блоке. Если осталась одна цифра — она туда и идёт.', en: 'Naked single. Take an empty cell and cross out every digit already in its row, column and block. One digit left — that is the answer.' },
  sudokuHowHiddenSingle: { ru: 'Скрытый одиночка. Возьми одну цифру и одну область — строку, столбец или блок. Если в области ей осталось единственное свободное место, она встаёт туда, даже если в ту клетку подходили и другие цифры.', en: 'Hidden single. Take one digit and one region — row, column or block. If only one cell there can still hold it, that is where it goes, even if other digits fit that cell too.' },
  sudokuHowLocked: { ru: 'Связанные кандидаты. Если внутри блока цифра помещается только в клетки одной строки, из остальной части этой строки её можно вычеркнуть. И наоборот: если в строке цифра держится в одном блоке, из остального блока она уходит.', en: 'Locked candidates. If inside a block a digit only fits cells of one row, erase it from the rest of that row — and the other way round.' },
  sudokuHowNakedPair: { ru: 'Голая пара. Две клетки одной области, и в каждой одни и те же две цифры. Значит эти две цифры заняты ими — из остальных клеток области обе вычёркиваем.', en: 'Naked pair. Two cells of one region hold the same two candidates. Those digits belong to them — erase both from every other cell of the region.' },
  sudokuHowHiddenPair: { ru: 'Скрытая пара. Двум цифрам в области осталось всего два общих места. Эти два места принадлежат им — всё лишнее из обеих клеток убираем.', en: 'Hidden pair. Two digits share exactly two possible cells in a region. Those cells belong to them — erase everything else from both.' },
  sudokuHowXWing: { ru: 'X-wing. Одна цифра в двух строках стоит ровно на одних и тех же двух столбцах. Тогда из этих столбцов во всех остальных строках её можно убрать.', en: 'X-wing. One digit in two rows sits in exactly the same two columns. Erase it from those columns in every other row.' },
  sudokuHowUnmeasured: { ru: 'Приём этой доски наш оценщик не называет — она выше его лестницы. Верный вход тот же, что и на простых: возьми одну цифру и пройди с ней все девять блоков. На 114 досках из 115 этого хватает, чтобы найти первый ход.', en: 'Our grader does not name a technique here — the board sits above its ladder. The way in is the same as on easy boards: take one digit and walk it through all nine blocks. On 114 boards out of 115 that finds the first move.' },
  sudokuScanLabel: { ru: 'Как смотреть на этом варианте', en: 'How to scan this variant' },
  sudokuScanJigsaw: { ru: 'Считай не клетки блока, а сколько строк и столбцов он пересекает. Блок, зажатый в два столбца, но растянутый на пять строк, закрывается чужими строками: посмотри, в скольких из них цифра уже стоит. Часто закрыты четыре из пяти — и место остаётся одно.', en: 'Count the rows and columns a block spans, not its cells. A block squeezed into two columns but stretched over five rows is killed by rows: check how many of them already hold the digit. Often four of five are taken — and one cell is left.' },
  sudokuScanDiagonal: { ru: 'Две диагонали — такие же области, как строка и блок, но про них забывают. Пройди цифру по ним отдельно: клеток там девять, а пересечений с блоками много, поэтому места кончаются быстрее всего.', en: 'The two diagonals are regions just like rows and blocks, and they are the ones people forget. Walk a digit along them separately: they run out of room fastest.' },
  sudokuScanHyper: { ru: 'Четыре доп. зоны пересекают обычные блоки. Клетка, попавшая сразу в блок и в зону, видит больше всех остальных — кандидатов в ней меньше всего, с неё и начинай.', en: 'The four extra zones overlap the ordinary blocks. A cell inside both sees more than any other, so it has the fewest candidates — start there.' },
  sudokuScanAntiknight: { ru: 'У каждой поставленной цифры вычеркни её же на всех восьми клетках буквой Г. Это убирает кандидатов там, куда строка, столбец и блок не достают, — обычно именно там и прячется ход.', en: 'For every placed digit, erase it from all eight knight-move cells. That clears candidates where row, column and block cannot reach — usually exactly where the next move hides.' },
  sudokuScanAntiking: { ru: 'Одинаковые цифры не касаются даже углами. У каждой поставленной цифры вычеркни её во всех восьми соседних клетках — вокруг плотных участков доски это сразу режет половину вариантов.', en: 'Equal digits may not touch even at corners. Erase each placed digit from all eight neighbouring cells — around dense areas that halves the options at once.' },
  sudokuScanNonconsec: { ru: 'Соседние по стороне клетки не отличаются на единицу. Поставил 5 — у соседей сверху, снизу, слева и справа нет ни 4, ни 6. Крайние цифры 1 и 9 удобнее всего: у них запрет односторонний.', en: 'Side-adjacent cells never differ by one. Place a 5 and its four neighbours lose both 4 and 6. Start from 1 and 9 — their restriction is one-sided.' },
  sudokuScanEvenodd: { ru: 'Метка режет половину кандидатов ещё до всякого счёта: в чётной клетке возможны только 2, 4, 6, 8, в нечётной — 1, 3, 5, 7, 9. Сначала расставь эти множества по помеченным клеткам, потом смотри строки.', en: 'A mark halves the candidates before you count anything: an even cell allows only 2, 4, 6, 8; an odd one 1, 3, 5, 7, 9. Fill those sets in first, then scan rows.' },
  sudokuScanKropki: { ru: 'Начинай с чёрных точек: пар, где одна цифра вдвое больше другой, всего четыре (1–2, 2–4, 3–6, 4–8). Цепочка из двух чёрных точек почти всегда задаёт клетки однозначно.', en: 'Start with black dots: only four pairs double each other (1–2, 2–4, 3–6, 4–8). A chain of two black dots almost always pins the cells down.' },
  sudokuScanThermo: { ru: 'Длина термометра сама режет диапазон: на пять клеток в колбе не бывает больше 5, а в конце — меньше 5. Сначала подпиши границы у самых длинных термометров, короткие подождут.', en: 'A thermometer’s length limits it by itself: on five cells the bulb cannot exceed 5 and the tip cannot go below 5. Bound the longest thermometers first.' },
  sudokuScanSandwich: { ru: 'Смотри на крайние подсказки. Ноль означает, что 1 и 9 стоят вплотную; большое число — что они разнесены к краям ряда. Именно нули и максимумы ставят 1 и 9 почти без перебора.', en: 'Look at the extreme clues. A zero means 1 and 9 are adjacent; a large number means they sit apart near the ends. Zeros and maxima place 1 and 9 almost without search.' },
  sudokuScanArrow: { ru: 'Длинная стрелка не может начинаться с маленькой суммы: три клетки дают минимум 1+2+3=6. И наоборот, кружок с маленькой цифрой обрубает длину стрелки — начинай с самых длинных и самых коротких.', en: 'A long arrow cannot start from a small sum: three cells give at least 1+2+3=6. A small circle caps the arrow’s length — start from the longest and the shortest.' },
  sudokuScanCages: { ru: 'Начинай с самых маленьких и самых больших сумм: у них мало разложений. Сумма 4 на две клетки — это только 1 и 3, сумма 17 на две — только 8 и 9. Такие рамки ставят цифры почти сразу.', en: 'Start from the smallest and largest cages: they have few decompositions. A 4 across two cells is only 1 and 3; a 17 across two is only 8 and 9.' },
  sudokuRegularLevels: { ru: "К обычным уровням", en: "Play regular levels" },
  sudokuGrowthIrregularRegions: { ru: "Области на поле неровной формы. В каждой области каждый знак встречается ровно один раз.", en: "The regions have irregular shapes. Each symbol appears exactly once in each region." },
  sudokuGrowthNoRectangles: { ru: "Прямоугольных блоков здесь нет. Повторы запрещены в строках и столбцах.", en: "This board has no rectangular blocks. Symbols cannot repeat in a row or column." },
  sudokuScanTowers: { ru: 'Крайние числа читаются с концов: единица у края означает, что там стоит самая высокая башня, а максимум — что башни растут строго по порядку. Эти два случая заполняют целый ряд без перебора.', en: 'Read the edge clues from their extremes: a 1 means the tallest tower stands at that edge, the maximum means the towers rise strictly in order. Both fill a whole line outright.' },
  sudokuScanUnequal: { ru: 'Иди по цепочке знаков целиком, а не по одному. Если четыре клетки связаны как a<b<c<d, то в a не бывает больше 6, а в d — меньше 4. Чем длиннее цепь, тем сильнее она режет концы.', en: 'Follow the whole chain of signs, not one sign at a time. If four cells run a<b<c<d, then a is at most 6 and d at least 4. The longer the chain, the harder it clamps the ends.' },
  sudokuLevelHasLabel: { ru: 'На этом уровне', en: 'On this level' },
  sudokuLevelHas: { ru: 'Подсказок: {h} · ошибок можно: {e}', en: 'Hints: {h} · mistakes allowed: {e}' },
  sudokuLevelHasNoLimit: { ru: "без лимита", en: "no limit" },
  // Судоку — варианты правил (services/sudoku-core.ts, variantLabel/variantRule)
  sudokuVariantDiagonal: { ru: '⟍ диагональ', en: '⟍ diagonal' },
  sudokuVariantAntiknight: { ru: '♞ ход коня', en: '♞ anti-knight' },
  sudokuVariantHyper: { ru: '⊞ доп. зоны', en: '⊞ hyper' },
  sudokuVariantNonconsec: { ru: '≠ не подряд', en: '≠ non-consecutive' },
  sudokuVariantJigsaw: { ru: '⧉ кривые блоки', en: '⧉ jigsaw' },
  sudokuVariantAntiking: { ru: '♚ ход короля', en: '♚ anti-king' },
  sudokuVariantEvenodd: { ru: '◩ чёт/нечёт', en: '◩ even/odd' },
  sudokuVariantKropki: { ru: '⦿ точки', en: '⦿ kropki' },
  sudokuVariantSandwich: { ru: '🥪 сэндвич', en: '🥪 sandwich' },
  sudokuVariantThermo: { ru: '🌡 термометр', en: '🌡 thermo' },
  sudokuVariantWhisper: { ru: '〰 шёпот', en: '〰 whispers' },
  sudokuVariantRenban: { ru: '🟪 ренбан', en: '🟪 renban' },
  sudokuVariantRegionsum: { ru: '🟦 равные суммы', en: '🟦 region sums' },
  sudokuVariantPalindrome: { ru: '⬜ палиндром', en: '⬜ palindrome' },
  sudokuVariantBetween: { ru: '⚪ между концами', en: '⚪ between' },
  sudokuVariantLockout: { ru: '🔷 замок', en: '🔷 lockout' },
  sudokuVariantXv: { ru: '✖ XV', en: '✖ XV' },
  sudokuVariantArgyle: { ru: '◇ аргайл', en: '◇ argyle' },
  sudokuVariantLittlekiller: { ru: '↘ малый киллер', en: '↘ little killer' },
  sudokuVariantXsums: { ru: '∑ X-суммы', en: '∑ X-sums' },
  sudokuVariantCipher: { ru: 'Ⓐ шифр', en: 'Ⓐ cipher' },
  sudokuVariantFog: { ru: '☁ туман', en: '☁ fog' },
  sudokuVariantChaos: { ru: '▦ самосборка', en: '▦ chaos construction' },
  sudokuVariantSchrodinger: { ru: '◐ Шрёдингер', en: '◐ Schrödinger' },
  sudokuVariantDoublers: { ru: '×2 удвоители', en: '×2 doublers' },
  sudokuVariantNegators: { ru: '−1 отрицательные', en: '−1 negators' },
  sudokuVariantArrow: { ru: '➳ стрелка', en: '➳ arrow' },
  sudokuVariantThermocage: { ru: '🌡+ сумма', en: '🌡+ cage' },
  sudokuVariantTowers: { ru: '🏙 небоскрёбы', en: '🏙 towers' },
  // Комбо-пояс 81–92 (X4): имя говорит обе оси
  sudokuVariantSandparity: { ru: '🥪+ чёт/нечет', en: '🥪+ parity' },
  sudokuVariantThermoknight: { ru: '🌡+ конь', en: '🌡+ knight' },
  sudokuVariantKillerdiag: { ru: '➕ суммы + диагонали', en: '➕ cages + diagonals' },
  sudokuModeKiller: { ru: 'Киллер', en: 'Killer' },
  sudokuBeltCombo: { ru: 'комбо: два правила разом', en: 'combo: two rules at once' },
  // Расшифровка пояса — что эти доски требуют. Заведены 12.09.2026 по отчёту Вали:
  // на 58-м она видела термин «Пояс ALS» без объяснения и справку из трёх разделов вместо пяти.
  sudokuBeltAlsHow: { ru: 'Одиночек и пар здесь уже не хватает. Работает поиск почти запертых групп: несколько клеток одной зоны, в которых кандидатов ровно на одного больше, чем самих клеток. Такая группа сама не решается, зато вычёркивает кандидатов у соседей — и доска снова трогается с места.', en: 'Singles and pairs no longer carry you here. What works is spotting almost locked groups: a few cells of one unit holding exactly one candidate more than there are cells. Such a group never solves itself, but it strikes candidates off its neighbours — and the board moves again.' },
  sudokuBeltChainsHow: { ru: 'Ход находится ниточкой, а не взглядом: если сюда 5, то там не 5, значит вот здесь 7… Цепочку ведут до противоречия или до замыкания. Сканировать блоки тут почти бесполезно: смотри на клетки с двумя кандидатами и на связи между ними.', en: 'The move is found along a thread, not at a glance: if 5 goes here, then not there, so this one is 7… You follow the chain to a contradiction or back to its start. Scanning blocks barely helps: look at cells with two candidates and the links between them.' },
  sudokuBeltLegendHow: { ru: 'Самая трудная доска банка — одна на всю лестницу. Первый ход ищут минутами, и это нормально: быстрого входа здесь нет, есть терпеливая цепочка.', en: 'The hardest board in the bank — one for the whole ladder. Finding the first move takes minutes, and that is normal: there is no quick way in, only a patient chain.' },
  sudokuScanHighBelt: { ru: 'Карандаш тут не роскошь, а инструмент: без расставленных кандидатов не видно ни группы, ни цепочки. Начинай с клеток, где кандидатов всего два, — с них начинаются и группы, и цепи.', en: 'Pencil marks are a tool here, not a luxury: with no candidates written in, neither a group nor a chain is visible. Start from cells with only two candidates — both groups and chains begin there.' },
  sudokuRuleThermoknight: { ru: 'Два правила разом: вдоль термометра цифры строго растут от колбы, и одинаковые цифры не стоят на расстоянии хода шахматного коня.', en: 'Two rules at once: digits strictly increase along each thermometer from the bulb, and equal digits never sit a chess knight’s move apart.' },
  sudokuRuleSandparity: { ru: 'Два правила разом: число у края — сумма цифр между 1 и 9 в этом ряду, а метки в клетках задают чётность (квадрат — чётная, круг — нечётная).', en: 'Two rules at once: an edge number is the sum of digits between 1 and 9 in that line, and cell marks fix parity (square — even, circle — odd).' },
  sudokuRuleKillerdiag: { ru: 'Два правила разом: в цветной группе цифры дают сумму из угла и не повторяются, и на обеих диагоналях каждая цифра встречается один раз.', en: 'Two rules at once: inside a tinted cage digits add up to its corner number without repeating, and each digit appears once on both main diagonals.' },
  sudokuVariantUnequal: { ru: '≶ неравенства', en: '≶ futoshiki' },
  sudokuTowersTitle: { ru: "Небоскрёбы", en: "Towers" },
  sudokuUnequalTitle: { ru: "Неравенства", en: "Futoshiki" },
  sudokuTowersHubDesc: { ru: "Подсказки на краях: сколько зданий видно", en: "Edge clues: how many buildings you can see" },
  sudokuUnequalHubDesc: { ru: "Знаки между клетками, цепочки сравнений", en: "Signs between cells, chains of comparisons" },
  sudokuHubDiffClassic: { ru: "Своя лестница готовых досок: старт с 6×6, дальше 9×9", en: "Its own ladder of authored boards: starts 6×6, grows to 9×9" },
  sudokuHubDiffClassicEasy: { ru: "Вход с самого маленького поля: размер растёт 4×4 → 9×9", en: "Starts on the smallest grid: the size grows 4×4 → 9×9" },
  sudokuHubDiffSolo: { ru: "Движок Тэтхэма: новая доска 9×9 каждый раз, ступени по сложности", en: "Tatham engine: a fresh 9×9 board every time, steps by difficulty" },
  sudokuHubDiffTowersNative: { ru: "Готовые доски из веб-набора: поле от 4×4 до 9×9", en: "Authored boards from the web set: grids from 4×4 to 9×9" },
  sudokuHubDiffTowersTatham: { ru: "Движок Тэтхэма: новая доска каждый раз, от 4×4 к 9×9 по сложности", en: "Tatham engine: a fresh board every time, 4×4 to 9×9 by difficulty" },
  sudokuHubDiffUnequalNative: { ru: "Готовые доски 4×4–9×9: расставляй числа по знакам между клетками", en: "Authored 4×4–9×9 boards: place numbers by following the signs between cells" },
  sudokuHubDiffUnequalTatham: { ru: "Тэтхэм создаёт новые цепочки неравенств на каждой доске. Поле растёт от 4×4 до 9×9", en: "Tatham makes fresh chains of inequalities on each board. Grids grow from 4×4 to 9×9" },
  sudokuTowersExampleA11y: { ru: "Пример: ряд 1, 3, 2. Смотрим слева: видны 1 и 3, двойку закрыла тройка — подсказка 2", en: "Example: row 1, 3, 2. Looking from the left: 1 and 3 are visible, the 2 is hidden behind the 3 — the clue is 2" },
  sudokuTypeTowers: { ru: "6×6 · 8 ступеней", en: "6×6 · 8 steps" },
  sudokuTypeUnequal: { ru: "9×9 · 8 ступеней", en: "9×9 · 8 steps" },
  sudokuKillerHubDesc: { ru: 'Суммы в углах групп, цифры внутри не повторяются', en: 'Cage sums in the corners, no repeats inside a cage' },
  sudokuTypeKiller: { ru: '9×9 · 6 ступеней', en: '9×9 · 6 steps' },
  sudokuFreeHubDesc: { ru: 'Классика без вариантов: размер и сложность на выбор', en: 'Classic, no variants: pick size and difficulty' },
  sudokuTypeFree: { ru: '6×6 и 9×9 · 3 сложности', en: '6×6 and 9×9 · 3 levels' },
  sudokuJuniorTitle: { ru: 'Судоку для малышей', en: 'Sudoku for Little Ones' },
  sudokuTypeJunior: { ru: '4×4 и 6×6 · 9 ступеней', en: '4×4 and 6×6 · 9 steps' },
  sudokuRuleDiagonal: { ru: 'Цифры уникальны ещё и по двум диагоналям.', en: 'Digits are also unique along both diagonals.' },
  sudokuRuleAntiknight: { ru: 'Одинаковые цифры не стоят на расстоянии хода коня.', en: 'Equal digits cannot be a knight’s move apart.' },
  sudokuRuleHyper: { ru: 'Четыре доп. зоны 3×3 тоже содержат 1–9 без повторов.', en: 'Four extra 3×3 regions also hold 1–9 with no repeats.' },
  sudokuRuleNonconsec: { ru: 'Соседние по стороне клетки не отличаются на 1.', en: 'Orthogonally adjacent cells cannot differ by 1.' },
  sudokuRuleJigsaw: { ru: 'Блоки кривые, а не квадраты — в каждом тоже 1–9 без повторов.', en: 'Blocks are irregular, not squares — each still holds 1–9.' },
  sudokuRuleAntiking: { ru: 'Одинаковые цифры не касаются даже по диагонали (ход короля).', en: 'Equal digits cannot touch even diagonally (a king’s move).' },
  sudokuRuleEvenodd: { ru: '□ — чётная цифра, ○ — нечётная: форма подсказывает чётность.', en: '□ even, ○ odd — the shape hints each cell’s parity.' },
  sudokuRuleKropki: { ru: 'Белая точка между клетками — соседние ±1, чёрная — одно вдвое больше.', en: 'White dot between cells: consecutive (±1). Black dot: one is double the other.' },
  sudokuRuleSandwich: { ru: "Найди в ряду 1 и 9. Сложи цифры, зажатые МЕЖДУ ними, — это и есть число у края. Сами 1 и 9 не считаются. Ноль у края значит, что 1 и 9 стоят вплотную. Нажми на число у края — объясню именно его.", en: "Find the 1 and the 9 in the line. Add up the digits squeezed BETWEEN them — that is the edge number. The 1 and 9 themselves do not count. A zero means the 1 and 9 sit side by side. Tap an edge number and I will explain that exact one." },
  sudokuWhyNotLocal: { ru: 'Эта цифра не спорит с соседями напрямую — но в этой клетке стоит другая. Смотри строку, столбец и квадрат целиком.', en: 'This digit does not clash with its neighbours directly — but another one belongs here. Look at the whole row, column and box.' },
  sudokuRuleThermo: { ru: 'Вдоль термометра цифры строго растут от колбы.', en: 'Digits strictly increase along each thermometer from the bulb.' },
  sudokuRuleWhisper: { ru: 'Соседние цифры на зелёной линии отличаются минимум на 5.', en: 'Neighbouring digits on a green line differ by at least 5.' },
  sudokuRuleRenban: { ru: 'На фиолетовой линии — цифры подряд в любом порядке, без повторов.', en: 'Digits on a purple line form a consecutive run in any order, with no repeats.' },
  sudokuRuleRegionsum: { ru: 'Синяя линия: в каждом блоке, через который она идёт, сумма её цифр одна и та же.', en: 'Blue line: in every box it passes through, its digits add up to the same total.' },
  sudokuRulePalindrome: { ru: 'Серая линия читается одинаково с обоих концов: цифры на равном расстоянии от концов совпадают.', en: 'A grey line reads the same from both ends: digits at equal distance from the ends match.' },
  sudokuRuleBetween: { ru: 'Цифры на линии лежат строго между цифрами в кружках на её концах.', en: 'Digits on the line lie strictly between the digits in the circles at its ends.' },
  sudokuRuleLockout: { ru: 'Цифры в ромбах на концах линии отличаются минимум на 4, а цифры линии не равны им и не лежат между ними.', en: 'Digits in the diamonds at the ends differ by at least 4; line digits are neither equal to them nor between them.' },
  sudokuRuleXv: { ru: 'X между клетками — сумма 10, V — сумма 5. Показаны все: без знака сумма соседей не 5 и не 10.', en: 'X between cells means they sum to 10, V means 5. All are shown: unmarked neighbours never sum to 5 or 10.' },
  sudokuRuleArgyle: { ru: 'Пунктиром отмечены восемь коротких диагоналей узора «ромб»: ни на одной цифры не повторяются.', en: 'Eight short diagonals of the diamond pattern are dashed: digits never repeat along any of them.' },
  sudokuRuleLittlekiller: { ru: 'Число со стрелкой снаружи доски — сумма цифр на диагонали, куда смотрит стрелка. Цифры на этой диагонали могут повторяться.', en: 'A number with an arrow outside the grid is the sum of the digits along the diagonal it points to. Digits may repeat along that diagonal.' },
  sudokuRuleXsums: { ru: 'Число у края строки или столбца — сумма первых X цифр с этой стороны, где X — первая из них (она тоже входит в сумму).', en: 'A number at the edge of a row or column is the sum of the first X digits from that side, where X is the first of those digits (it counts too).' },
  sudokuRuleCipher: { ru: 'Часть подсказок показана буквами. Одинаковые буквы — одинаковые цифры, разные буквы — разные цифры. Код выводится вместе с доской.', en: 'Some clues are shown as letters. The same letter is always the same digit, different letters are different digits. Work out the code along with the grid.' },
  sudokuRuleFog: { ru: 'Доска под туманом. Верная цифра в открытой клетке — подсказка или ваш ход — расчищает клетки прямо над ней, под ней, слева и справа. Неверная цифра не расчищает ничего.', en: 'The grid is covered in fog. A correct digit in an open cell — a given or yours — clears the cells directly above, below, left and right of it. A wrong digit clears nothing.' },
  sudokuRuleChaos: { ru: 'Блоков нет: доска делится на 9 областей по 9 клеток, связанных сторонами, и в каждой строке, столбце и области цифры 1–9 по разу. Границы областей выведите сами. Маленькое число в клетке — сколько её сторон лежат на границе области (край доски тоже граница). Отмечайте области цветом.', en: 'There are no boxes: the grid splits into 9 regions of 9 cells joined by their sides, and every row, column and region holds 1–9 once. Work out the region borders yourself. The small number in a cell is how many of its sides lie on a region border (the grid edge counts). Mark regions with colours.' },
  sudokuRuleSchrodinger: { ru: 'Цифры от 0 до 9: в каждой строке, столбце и блоке каждая цифра по разу. Поэтому в каждой строке, столбце и блоке ровно одна клетка держит две цифры — клетка Шрёдингера; где она, выведите сами. Нажмите вторую цифру — она встанет в ту же клетку.', en: 'Digits 0 to 9: every row, column and box holds each digit once. So in every row, column and box exactly one cell holds two digits — a Schrödinger cell; work out where it is. Press a second digit to put it in the same cell.' },
  sudokuRuleDoublers: { ru: 'Как в киллере: число в углу группы — сумма её цифр, цифры в группе не повторяются. Но девять клеток — по одной в каждой строке, столбце и блоке, с цифрами от 1 до 9 — удвоители: в сумме группы их цифра считается вдвое. Где они, выведите сами; отметить их можно цветом.', en: 'As in killer: the number in a cage\'s corner is the sum of its digits, and digits don\'t repeat in a cage. But nine cells — one in each row, column and box, holding the digits 1 to 9 — are doublers: their digit counts twice in the cage sum. Work out where they are; you can mark them with colour.' },
  sudokuRuleNegators: { ru: 'Как в киллере: число в углу группы — сумма её цифр, цифры в группе не повторяются. Но девять клеток — по одной в каждой строке, столбце и блоке, с цифрами от 1 до 9 — отрицательные: в сумме группы их цифра считается со знаком минус. Где они, выведите сами; отметить их можно цветом.', en: 'As in killer: the number in a cage\'s corner is the sum of its digits, and digits don\'t repeat in a cage. But nine cells — one in each row, column and box, holding the digits 1 to 9 — are negators: their digit counts as negative in the cage sum. Work out where they are; you can mark them with colour.' },
  // Нативные экраны раздела «Судоку» (Flutter): полоса счётчиков, кнопки, имена правил без значков.
  sdkHudStage: { ru: 'Ступень', en: 'Stage' },
  sdkNextLevel: { ru: 'Следующий уровень', en: 'Next level' },
  levelMapSectorCleared: { ru: 'Сектор пройден', en: 'Sector cleared' },
  levelMapSectorNext: { ru: 'Дальше — {name}', en: 'Up next: {name}' },
  sudokuTrailMeowdoku: { ru: 'Мяудоку', en: 'Meowdoku' },
  sdkNextStage: { ru: 'Следующая ступень', en: 'Next stage' },
  sdkStartOver: { ru: 'Начать заново', en: 'Start over' },
  sdkNewGame: { ru: 'Новая партия', en: 'New game' },
  sdkWholeShape: { ru: 'Вся фигура', en: 'Whole shape' },
  sdkZoomCloser: { ru: 'Крупнее', en: 'Zoom in' },
  sdkToMap: { ru: 'На карту', en: 'To the map' },
  sdkDepth: { ru: 'Глубина', en: 'Depth' },
  sdkNode: { ru: 'Узел', en: 'Node' },
  sdkUp: { ru: 'Наверх', en: 'Up' },
  sdkBoardFailed: { ru: 'Доска не собралась', en: 'The board could not be built' },
  sdkGameFailed: { ru: 'Партия не собралась', en: 'The game could not be prepared' },
  sdkNoBoards: { ru: 'Для этого уровня нет досок', en: 'No boards for this level' },
  sdkRule_none: { ru: 'классика', en: 'classic' },
  sdkRule_diagonal: { ru: 'диагонали', en: 'diagonals' },
  sdkRule_antiknight: { ru: 'ход коня', en: 'anti-knight' },
  sdkRule_hyper: { ru: 'доп. зоны', en: 'hyper' },
  sdkRule_nonconsec: { ru: 'не подряд', en: 'non-consecutive' },
  sdkRule_jigsaw: { ru: 'кривые блоки', en: 'jigsaw' },
  sdkRule_antiking: { ru: 'ход короля', en: 'anti-king' },
  sdkRule_evenodd: { ru: 'чёт-нечет', en: 'even/odd' },
  sdkRule_kropki: { ru: 'точки Кропки', en: 'Kropki dots' },
  sdkRule_sandwich: { ru: 'сэндвич', en: 'sandwich' },
  sdkRule_thermo: { ru: 'термометры', en: 'thermometers' },
  sdkRule_arrow: { ru: 'стрелки', en: 'arrows' },
  sdkRule_thermocage: { ru: 'термометр и суммы', en: 'thermo and cages' },
  sdkRule_killer: { ru: 'клетки-суммы', en: 'killer cages' },
  sdkRule_unequal: { ru: 'неравенства', en: 'inequalities' },
  sdkRule_towers: { ru: 'небоскрёбы', en: 'skyscrapers' },
  sdkRule_thermoknight: { ru: 'термо и конь', en: 'thermo and knight' },
  sdkRule_sandparity: { ru: 'сэндвич и чётность', en: 'sandwich and parity' },
  sdkRule_killerdiag: { ru: 'суммы и диагонали', en: 'cages and diagonals' },
  sdkRule_whisper: { ru: 'шёпот', en: 'whispers' },
  sdkRule_renban: { ru: 'ренбан', en: 'renban' },
  sdkRule_regionsum: { ru: 'равные суммы', en: 'region sums' },
  sdkRule_palindrome: { ru: 'палиндром', en: 'palindrome' },
  sdkRule_between: { ru: 'между концами', en: 'between' },
  sdkRule_lockout: { ru: 'замок', en: 'lockout' },
  sdkRule_xv: { ru: 'XV', en: 'XV' },
  sdkRule_argyle: { ru: 'аргайл', en: 'argyle' },
  sdkRule_littlekiller: { ru: 'малый киллер', en: 'little killer' },
  sdkRule_xsums: { ru: 'X-суммы', en: 'X-sums' },
  sdkRule_cipher: { ru: 'шифр', en: 'cipher' },
  sdkRule_fog: { ru: 'туман', en: 'fog' },
  sdkRule_chaos: { ru: 'самосборка', en: 'chaos construction' },
  sdkRule_schrodinger: { ru: 'клетки Шрёдингера', en: 'Schrödinger cells' },
  sdkRule_doublers: { ru: 'удвоители', en: 'doublers' },
  sdkRule_negators: { ru: 'отрицательные', en: 'negators' },
  // Части имён ступеней Тэтхэма для нативной полосы «Доска» ({n} — число или размер).
  tathamDiffEasy: { ru: 'лёгкая', en: 'easy' },
  tathamDiffNormal: { ru: 'обычная', en: 'normal' },
  tathamDiffMedium: { ru: 'средняя', en: 'medium' },
  tathamDiffHard: { ru: 'трудная', en: 'hard' },
  tathamDiffTricky: { ru: 'хитрая', en: 'tricky' },
  tathamDiffExtreme: { ru: 'крайняя', en: 'extreme' },
  tathamDiffUnreasonable: { ru: 'запредельная', en: 'unreasonable' },
  tathamDiffBasic: { ru: 'начальная', en: 'basic' },
  tathamDiffAdvanced: { ru: 'продвинутая', en: 'advanced' },
  tathamRandom: { ru: 'Случайная {n}', en: 'Random {n}' },
  tathamCross: { ru: 'Крест {n}', en: 'Cross {n}' },
  tathamOctagon: { ru: 'Восьмиугольник', en: 'Octagon' },
  tathamMines: { ru: '{n} мин', en: '{n} mines' },
  tathamColours: { ru: '{n} цв.', en: '{n} colours' },
  tathamPegs: { ru: '{n} мест', en: '{n} pegs' },
  tathamRotation: { ru: 'поворот {n}', en: '{n} rotation' },
  tathamOrientable: { ru: 'с направлением', en: 'with orientation' },
  tathamTiles: { ru: '{n} плиток', en: '{n} tiles' },
  /**
   * ⚠️ Про ПОВТОР сказано прямо, и вот почему. Сообщение из чата обратной связи
   * 01.09.2026 (уровень 48, стрелки): «единица повторяется два раза — в чём ошибка
   * или это нормально? До этого десятки попыток, и ни разу не было, чтобы цифра
   * повторялась». Правило было верным, но неполным: человек достроил недостающее
   * из опыта других вариантов — и решил, что видит поломку.
   */
  sudokuRuleArrow: { ru: 'Цифры вдоль стрелки в сумме равны числу в кружке. Повторяться они могут: стрелка складывает, но не запрещает одинаковые цифры — запрет остаётся только внутри строки, столбца и квадрата.', en: 'Digits along the arrow sum to the number in the circle. They may repeat: an arrow adds up, it does not forbid equal digits — the ban still applies only within a row, column and box.' },
  sudokuRuleThermocage: { ru: 'Два правила разом: вдоль термометра цифры строго растут от колбы, а в цветной группе они дают сумму из угла и не повторяются.', en: 'Two rules at once: digits strictly increase along each thermometer from the bulb, and inside a tinted cage they add up to its corner number without repeating.' },
  sudokuRuleTowers: { ru: 'Цифра — высота здания. Число у края говорит, сколько зданий видно с этой стороны: здание видно, если оно выше всех перед ним.', en: 'Each digit is a building height. An edge number says how many buildings are visible from that side: a building is visible when it is taller than everything before it.' },
  sudokuRuleUnequal: { ru: 'Знак между клетками сравнивает цифры: остриё указывает на меньшую. Знаки складываются в цепочки — цепочка говорит о клетках больше, чем один знак.', en: 'A sign between two cells compares their digits: the point aims at the smaller one. Signs join into chains — a chain tells you more than a single pair.' },
  // Судоку — примеры-подписи в модалке правил (exampleCaption)
  sudokuEx_antiknight: { ru: 'Синяя 3 уже стоит. В красные клетки (буква «Г», как ходит конь) вторую 3 ставить нельзя.', en: 'The blue 3 is placed. Red cells (an “L”, like a knight moves) cannot hold another 3.' },
  sudokuEx_antiking: { ru: 'Синяя 3 стоит. В красные клетки по диагонали вплотную вторую 3 ставить нельзя.', en: 'The blue 3 is placed. Diagonally touching red cells cannot hold another 3.' },
  sudokuEx_nonconsec: { ru: 'Рядом с 3 по стороне не может быть 2 или 4 (соседние цифры). Через клетку — можно.', en: 'Cells next to a 3 cannot hold 2 or 4 (consecutive digits).' },
  sudokuEx_diagonal: { ru: 'Жёлтые клетки — две диагонали. Синяя 3 стоит на диагонали — вторая 3 на той же диагонали (красная) запрещена.', en: 'Yellow cells are the two diagonals. A second 3 on the same diagonal (red) is not allowed.' },
  sudokuEx_hyper: { ru: 'Жёлтый квадрат — доп. зона 3×3 (на настоящем поле их четыре). Внутри зоны цифры тоже не повторяются.', en: 'The yellow square is an extra 3×3 zone (the real board has four). Digits cannot repeat inside it.' },
  sudokuEx_evenodd: { ru: 'Пример: в клетке с □ может стоять 2, 4, 6 или 8. В клетке с ○ — 1, 3, 5, 7 или 9.', en: 'Example: a □ cell holds 2, 4, 6 or 8. A ○ cell holds 1, 3, 5, 7 or 9.' },
  sudokuEx_kropki: { ru: 'Пример: 2 ⚫ 4 — чёрная точка, одно вдвое больше. 4 ⚪ 5 — белая точка, разница 1. Нет точки — ни то, ни другое.', en: 'Example: 2 ⚫ 4 — black dot, one is double. 4 ⚪ 5 — white dot, differ by 1. No dot — neither.' },
  sudokuEx_sandwich: { ru: 'Пример: в ряду 1·3·5·9·… число у края = 8, потому что между 1 и 9 стоят 3+5.', en: 'Example: in a row 1·3·5·9·… the edge clue is 8, because 3+5 sit between the 1 and the 9.' },
  sudokuEx_thermo: { ru: 'Пример: по термометру от колбы 2 → 4 → 7 — каждая следующая цифра строго больше.', en: 'Example: along a thermometer 2 → 4 → 7 — each digit is strictly larger than the previous.' },
  sudokuEx_arrow: { ru: 'Пример: в кружке 8, вдоль стрелки 3 и 5 — их сумма равна числу в кружке.', en: 'Example: the circle shows 8, the arrow holds 3 and 5 — they sum to the circle.' },
  sudokuEx_thermocage: { ru: 'Пример: термометр 2 → 4 → 7 растёт от колбы, а группа с меткой «9» из двух клеток даёт 9 разными цифрами (4 и 5). Клетка может быть и на термометре, и в группе — тогда работают оба правила сразу, и именно это сужает выбор до одной цифры.', en: 'Example: a thermometer runs 2 → 4 → 7 from the bulb, while a 2-cell cage marked “9” holds two different digits summing to 9 (4 and 5). A cell can sit on a thermometer and inside a cage at once — then both rules apply together, and that is what narrows it to a single digit.' },
  sudokuEx_towers: { ru: 'Пример: «1» у края — первое здание самое высокое, оно заслоняет остальные. «6» у края — ряд строго растёт: 1·2·3·4·5·6.', en: 'Example: a “1” at the edge — the first building is the tallest and hides the rest. A “6” — the row strictly rises: 1·2·3·4·5·6.' },
  sudokuEx_unequal: { ru: 'Пример: цепочка a < b < c в ряду. В a не может стоять 8 или 9: за ней должны поместиться две цифры побольше. Цепочка режет варианты ещё до первой заполненной клетки.', en: 'Example: a chain a < b < c in a row. Cell a cannot hold 8 or 9 — two larger digits must fit after it. The chain cuts options before any cell is filled.' },
  sudokuEx_jigsaw: { ru: 'Вместо квадратных блоков — фигурные области. В каждой области цифры 1–9 без повторов.', en: 'Instead of square boxes — irregular regions. Each region holds 1–9 with no repeats.' },
  sudokuEx_killer: { ru: 'Пример: рамка из 2 клеток с меткой «7» — цифры в ней дают в сумме 7 и не повторяются (например 3 и 4).', en: 'Example: a 2-cell cage marked “7” — its digits sum to 7 and don’t repeat (e.g. 3 and 4).' },
  // Судоку — строка-объяснение над доской (services/sudoku-board-hint).
  // Отвечает там, где спрашивают: на доске, а не в окне правил, которое уже закрыли.
  sudokuSandwichZeroNote: { ru: 'Ноль у края — между 1 и 9 нет ни одной клетки: они стоят вплотную.', en: 'A zero at the edge means no cell sits between the 1 and the 9 — they are adjacent.' },
  sudokuSandwichClueRow: { ru: '{n} у края строки — столько в сумме дают цифры, стоящие между 1 и 9 в этой строке.', en: '{n} beside the row — that is the sum of the digits sitting between the 1 and the 9 in this row.' },
  sudokuSandwichClueCol: { ru: '{n} над столбцом — столько в сумме дают цифры, стоящие между 1 и 9 в этом столбце.', en: '{n} above the column — that is the sum of the digits sitting between the 1 and the 9 in this column.' },
  sudokuSandwichClueZero: { ru: 'Ноль — это не сумма: между 1 и 9 здесь нет ни одной клетки, они стоят вплотную.', en: 'A zero is not a sum: no cell sits between the 1 and the 9 here — they are adjacent.' },
  sudokuColorWhy: { ru: 'Цвет ничего не решает — это твоя пометка: помечай клетки, между которыми видишь связь.', en: 'Color decides nothing — it is your own marker: tint the cells you see a link between.' },
  sudokuUndoWhy: { ru: 'Отмена возвращает клетку как было: и перезаписанную цифру, и погашенные ею пометки. Потраченную ошибку не вернёт.', en: 'Undo puts the cell back as it was: the digit you typed over and the marks it hid. It does not give back a spent mistake.' },
  ctaGotIt: { ru: 'ПОНЯТНО', en: 'GOT IT' },

  // Судоку-самурай
  samuraiDesc: { ru: 'Пять сеток 9×9 с общими угловыми блоками. Правила судоку в каждой.', en: 'Five overlapping 9×9 grids sharing corner blocks; standard sudoku in each.' },
  samuraiLvlParams: { ru: 'Закрыто {p}% клеток · лимит {e} ошибок · подсказок {h}', en: '{p}% cells hidden · {e} mistakes limit · {h} hints' },
  // Самурай: экран исчерпанного лимита ошибок.
  samuraiOverTitle: { ru: 'Ошибок слишком много', en: 'Too many mistakes' },
  samuraiOverSub: { ru: 'Лимит {n} ошибок на уровне. Сыграй заново — поле новое.', en: 'Limit of {n} mistakes. Play again — fresh board.' },
  samuraiNextUnlocks: { ru: 'Реши, не превысив лимит ошибок — откроется следующий, сложнее.', en: 'Solve within the mistakes limit — the next unlocks, harder.' },
  samuraiHowTo: { ru: 'Поле 21×21 = пять судоку, перекрытых углами. Заполни каждую клетку так, чтобы в каждой сетке 9×9 строки, столбцы и блоки 3×3 содержали 1–9 без повторов. Кнопкой 🔍 переключай масштаб: «вся фигура» или «крупно со скроллом».', en: 'A 21×21 board = five sudoku overlapping at the corners. Fill every cell so each 9×9 grid has 1–9 with no repeats in rows, columns and 3×3 boxes. Use 🔍 to toggle zoom: whole shape or zoomed-in with scroll.' },
  // --- Ожидание сборки доски (components/BoardBuilding). Общее на все игры, где партию
  // --- собирает решатель. Замер 20.08.2026 в браузере, самурай, уровень 12: 0.4–0.8 с на
  // --- маке и 1.9–4.5 с с тротлингом ×6 (примерно средний телефон).
  boardBuilding: { ru: 'Собираем доску', en: 'Building the board' },
  boardBuildingSlow: { ru: 'Уровень сложный: доска подбирается такой, чтобы её нельзя было взять простым перебором. Это несколько секунд.', en: 'This level is hard: we are picking a board that plain scanning will not crack. It takes a few seconds.' },
  boardBuildingStep: { ru: 'Шаг {n} из {max}', en: 'Step {n} of {max}' },
  errorsOfMax: { ru: 'Ошибок {n}/{max}', en: 'Errors {n}/{max}' },
  zoomIn: { ru: 'Крупно', en: 'Zoom' },
  zoomFit: { ru: 'Всё поле', en: 'Fit' },

  // Шульте
  schulteFreeHint: { ru: 'или настрой свою таблицу ниже и жми «Свободно»', en: 'or customize your table below and tap “Free play”' },
  schulteLeaderboard: { ru: 'Топ игроков (5×5 классика)', en: 'Leaderboard (5×5 classic)' },
  schulteCenterOut: { ru: 'От центра', en: 'Center-out' },
  schulteDivided: { ru: 'Разделённое внимание', en: 'Divided attention' },
  classicLabel: { ru: 'Классика', en: 'Classic' },
  corsiGridLabel: { ru: 'Сетка 3×3', en: '3×3 grid' },
  schulteDividedHint: { ru: 'Несколько своих счётчиков одновременно, различаются цветом — ищи по кругу', en: 'Several independent counters at once, color-coded — find them round-robin' },
  schulteMoving: { ru: 'Убегающая цель', en: 'Moving target' },
  // Имя метода: красно-чёрная таблица Шульте–Горбова, числа и буквы вперемешку (1-А-2-Б).
  schulteGorbov: { ru: 'Шульте–Горбов', en: 'Schulte–Gorbov' },
  schulteMovingHint: { ru: 'После каждого верного клика сетка перемешивается заново — нельзя запомнить позиции', en: 'The whole grid reshuffles after every correct click — no relying on spatial memory' },
  schulteShare: { ru: 'Прошёл таблицу Шульте {g}×{g} за {t}с в PsyGames — обгони!', en: 'I cleared a {g}×{g} Schulte table in {t}s on PsyGames — beat that!' },

  // Числовые ряды (pattern) — классы и правила прогрессий
  patternClassArithmetic: { ru: 'Арифметическая прогрессия', en: 'Arithmetic' },
  patternClassGeometric: { ru: 'Геометрическая прогрессия', en: 'Geometric' },
  patternClassSquares: { ru: 'Квадраты чисел', en: 'Squares' },
  patternClassCubes: { ru: 'Кубы чисел', en: 'Cubes' },
  patternClassSquaresCubes: { ru: 'Квадраты и кубы', en: 'Squares & cubes' },
  patternClassFibonacci: { ru: 'Похоже на Фибоначчи', en: 'Fibonacci-like' },
  patternClassGrowingDiff: { ru: 'Растущая разность', en: 'Growing difference' },
  patternClassLookSay: { ru: '«Посмотри и скажи»', en: 'Look-and-say' },
  patternClassLookSayHint: { ru: '«Посмотри и скажи» (нужна подсказка)', en: 'Look-and-say (use hint)' },
  patternClassInterleaved: { ru: 'Два переплетённых ряда', en: 'Two interleaved series' },
  patternRuleArithmetic: { ru: 'Каждый член больше на {n}', en: 'Each term +{n}' },
  patternRuleGeometric: { ru: 'Каждый член умножается на {n}', en: 'Each term ×{n}' },
  patternRuleSquares: { ru: 'n²: {a}², {b}², {c}², …', en: 'n²: {a}², {b}², {c}², …' },
  patternRuleCubes: { ru: 'n³: {a}³, {b}³, …', en: 'n³: {a}³, {b}³, …' },
  patternRuleFibonacci: { ru: 'Сумма двух предыдущих', en: 'Sum of the previous two' },
  patternRuleGrowingDiff: { ru: 'Разность растёт на 1 каждый шаг ({a}, {b}, …)', en: 'Difference grows by 1 each step ({a}, {b}, …)' },
  patternRuleLookSay: { ru: 'Читай предыдущий вслух: «один 1» → 11, «два 1 один 2» …', en: 'Read the previous term aloud: "one 1" → 11' },
  patternRuleInterleaved: { ru: 'Позиции 1,3,5… растут на {a}; позиции 2,4… на {b}. Нужна следующая нечётная', en: 'Odd positions +{a}, even +{b}' },
  patternClassLinear: { ru: 'Умножь и прибавь', en: 'Multiply, then add' },
  patternRuleLinear: { ru: 'Каждое число — предыдущее × {a}, потом {b}', en: 'Each term is the previous × {a}, then {b}' },
  patternClassTwoOps: { ru: 'Два действия по очереди', en: 'Two operations in turn' },
  patternRuleTwoOps: { ru: 'Действия чередуются: {a}, потом {b}, снова {a}…', en: 'Operations alternate: {a}, then {b}, then {a} again…' },
  patternClassInterMixed: { ru: 'Два разных ряда через один', en: 'Two different interleaved series' },
  patternRuleInterMixed: { ru: 'Позиции 1,3,5…: каждый раз {a}; позиции 2,4…: {b}. Нужна следующая нечётная', en: 'Odd positions {a} each time, even {b}' },
  patternClassSignFlip: { ru: 'Знак меняется каждый шаг', en: 'The sign flips every step' },
  patternClassMixed: { ru: 'Любой из трудных рядов — числа растут с уровнем', en: 'Any hard series — numbers grow with the level' },
  hintMoreRule: { ru: 'Ещё: правило (−1⭐)', en: 'More: rule (−1⭐)' },
  hintUsed: { ru: 'Подсказка использована', en: 'Hint used' },

  // Конфиг-карточки уровней игр: параметры + критерий прохода
  flankerLvlParams: { ru: 'Конфликтных стрелок {p}% · окно ответа {w} с · 20 попыток', en: '{p}% conflict arrows · {w} s response window · 20 trials' },
  flankerPass: { ru: 'Проход уровня: точность ≥80% (не успел ответить в окно = ошибка)', en: 'To pass: ≥80% accuracy (no answer within the window counts as an error)' },
  stopSignalLvlParams: { ru: '{n} проб · стоп-сигналов ~{p}% · стоп через {d} мс · окно {w} с', en: '{n} trials · ~{p}% stop signals · stop at {d} ms · {w} s window' },
  stopSignalPass: { ru: 'Проход уровня: ≥80% верных проб (нажал при ✋ или пропустил GO = ошибка)', en: 'To pass: ≥80% correct trials (pressing on ✋ or missing GO = error)' },
  findDiffLvlParams: { ru: 'Раундов: {r} · отличий: {d} · объектов: {o} · ⏱ {w} с на раунд', en: '{r} rounds · {d} differences · {o} objects · ⏱ {w} s per round' },
  findDiffPass: { ru: 'Проход уровня: найти все отличия в каждом раунде, пока не вышло время', en: 'To pass: find every difference in each round before the time runs out' },
  clozeLvlParams: { ru: '{n} фраз · ⏱ {w} с на фразу', en: '{n} phrases · ⏱ {w} s per phrase' },
  clozePass: { ru: 'Проход уровня: ≥80% верных ответов (не успел в лимит = ошибка)', en: 'To pass: ≥80% correct answers (running out of time counts as an error)' },
  inhibStopLvlParams: { ru: '{n} проб · окно ответа {w} с · стоп-проб ~{p}% · стоп через {d} мс', en: '{n} trials · {w} s window · ~{p}% stop trials · stop at {d} ms' },
  inhibPass: { ru: 'Проход уровня: ≥80% верных (нажал на NO/стоп или пропустил GO = ошибка)', en: 'To pass: ≥80% correct (pressing on NO/stop or missing GO counts as an error)' },
  goNoGoLvlParams: { ru: '{n} проб · NO ~{p}% · окно ответа {w} с', en: '{n} trials · ~{p}% NO · {w} s response window' },
  goNoGoPass: { ru: 'Проход уровня: ≥80% верных проб (пропуск GO и нажатие на NO = ошибки)', en: 'To pass: ≥80% correct trials (missing GO and tapping NO both count as errors)' },
  choiceRtLvlParams: { ru: '{n} проб · {d} направления · окно ответа {w} с', en: '{n} trials · {d} directions · {w} s response window' },
  simonLvlParams: { ru: '{n} проб · конфликтных ~{p}% · окно ответа {w} с', en: '{n} trials · ~{p}% conflict · {w} s response window' },
  stroopLvlParams: { ru: '{n} проб · окно ответа {w} с · конфликтных {p}%', en: '{n} trials · {w} s response window · {p}% conflict trials' },
  // С L5 часть проб идёт по ДРУГОМУ правилу (switchRate, до 40 % на L15) — экран настройки обязан это назвать.
  stroopLvlSwitch: { ru: '{s}% проб — по другому правилу', en: '{s}% of trials use the other rule' },
  stroopPass: { ru: 'Проход уровня: точность ≥85% (не успел ответить = ошибка)', en: 'To pass: ≥85% accuracy (missing the response window counts as an error)' },
  stroopEmoLvlParams: { ru: '{n} слов · окно ответа {w} с · эмоциональных слов {p}%', en: '{n} words · {w} s to answer · {p}% emotional words' },
  stroopEmoPass: { ru: 'Проход уровня: назвать цвет верно в ≥80% слов (не успел — ошибка)', en: 'To pass: name the ink color correctly on ≥80% of words (timeout counts as an error)' },
  stroopEmoLangFallback: { ru: "Заряженные слова есть пока только по-русски и по-английски — проба пойдёт на английских. Если язык вам незнаком, это будет обычный Струп.", en: "Charged words exist only in Russian and English for now — the run will use English. If you do not read it, this becomes a plain Stroop." },
  posnerLvlParams: { ru: '{n} проб · подсказка верна ~{p}% · окно ответа {w} с', en: '{n} trials · cue valid ~{p}% · {w} s response window' },
  antLvlParams: { ru: '{n} проб · конфликтных ~{p}% · окно ответа {w} с · паузы всё непредсказуемее', en: '{n} trials · ~{p}% conflict · {w} s response window · less predictable pauses' },
  switchLvlParams: { ru: '{n} проб · переключений ~{p}% · окно ответа {w} с', en: '{n} trials · ~{p}% switches · {w} s response window' },
  counterLvlParams: { ru: 'сетка {g}×{g} · {r} раундов · {w} с на раунд', en: '{g}×{g} grid · {r} rounds · {w}s per round' },
  counterPass: { ru: 'Проход уровня: собрать сумму в ≥{k} из {r} раундов до конца времени', en: 'To pass: hit the target sum in ≥{k} of {r} rounds before time runs out' },
  semanticLvlParams: { ru: '{r} раундов · {c} категории · порог 80%', en: '{r} rounds · {c} categories · pass 80%' },
  wordPairsLvlParams: { ru: '{n} пар · запомнить за {w}с · ошибок ≤ {e}', en: '{n} pairs · memorize in {w}s · errors ≤ {e}' },
  numberBondsLvlParams: { ru: '{n} задач · числа до {m} · фишек {c} · слагаемых {a}–{b} · {w} с на задачу', en: '{n} puzzles · numbers up to {m} · {c} chips · {a}–{b} addends · {w}s per puzzle' },
  numberBondsPass: { ru: 'Проход уровня: не больше 2 ошибок (неверная сумма или не уложился в окно = ошибка)', en: 'To pass: at most 2 errors (a wrong sum or missing the time window counts as an error)' },
  proofLvlParams: { ru: 'Поле {r}×{c} · лимит {w} с', en: '{r}×{c} grid · {w} s limit' },
  proofPass: { ru: 'Проход уровня: найти ≥{p}% целей до конца времени (ложные нажатия и пропуски снижают звёзды)', en: 'To pass: find ≥{p}% of targets before time runs out (false taps and misses cost stars)' },
  anagramsLvlParamsTimed: { ru: '{n} слов · {l} букв · {w} с на слово', en: '{n} words · {l} letters · {w} s per word' },
  anagramsLvlParamsFree: { ru: '{n} слов · {l} букв · без лимита времени', en: '{n} words · {l} letters · no time limit' },
  anagramsPass: { ru: 'Проход уровня: ≥80% слов собрано верно (не успел по времени = ошибка)', en: 'To pass: ≥80% words solved correctly (running out of time counts as an error)' },

  // ── v1.142: конфиг-карточки уровней sdmt/bart/cpt/prl/trail/wcst — из ru/en-тернаров в словарь ──
  sdmtLvlParams: { ru: '{n} символов · раунд {w} с · цель {g} верных', en: '{n} symbols · {w} s round · goal {g} correct' },
  sdmtPass: { ru: 'Проход уровня: ≥{g} верных за раунд и точность ≥80%', en: 'To pass: ≥{g} correct in the round with ≥80% accuracy' },
  bartLvlParams: { ru: '{n} шаров · разброс взрыва 1–{m}', en: '{n} balloons · burst range 1–{m}' },
  bartPass: { ru: 'Проход: разумный средний накач без частых взрывов', en: 'To pass: reasonable avg pumps without frequent bursts' },
  cptLvlParamsX: { ru: 'X-CPT · жми на каждую X · 90 сек', en: 'X-CPT · tap every X · 90 s' },
  cptLvlParamsAX: { ru: 'AX-CPT · жми на X только после A · 90 сек', en: 'AX-CPT · tap X only after A · 90 s' },
  cptLvlParamsAXHard: { ru: 'AX-CPT · X после A · быстрее + похожие буквы · 90 сек', en: 'AX-CPT · X after A · faster + look-alikes · 90 s' },
  cptPass: { ru: 'Проход уровня: поймать ≥70% целей и ложно нажать ≤30% не-целей', en: 'To pass: catch ≥70% of targets with ≤30% false taps on non-targets' },
  prlLvlParams: { ru: '{n} проб · награда {p}% · реверс каждые {a}-{b} верных подряд', en: '{n} trials · reward {p}% · reversal every {a}-{b} correct in a row' },
  prlPass: { ru: 'Проход: ≥{p}% верных выборов после реверсалов', en: 'To pass: ≥{p}% correct choices after reversals' },
  trailLvlParamsA: { ru: 'Trail-A · числа 1→{n}', en: 'Trail-A · numbers 1→{n}' },
  trailLvlParamsB: { ru: 'Trail-B · чередование 1→А→2→Б…', en: 'Trail-B · alternate 1→A→2→B…' },
  trailNodes: { ru: '{n} узлов', en: '{n} nodes' },
  trailPass: { ru: 'Проход уровня: пройти цепочку за ≤{t} с и сделать не больше {e} ошибок', en: 'To pass: finish the trail within {t}s with at most {e} errors' },
  wcstLvlParams: { ru: '{n} проб · смена правила после {s} подряд', en: '{n} trials · rule switches after {s} in a row' },
  wcstPass: { ru: 'Проход уровня: не больше {c} раз повторить старое правило после смены и ≥55% верных', en: 'To pass: repeat the old rule after a switch no more than {c} times, and ≥55% correct' },

  // ── v1.142: анлок-подсказки «🔒 Следующий …» тематических профилей (formatUnlockHint
  // в level-unlocks.ts; useLevelGate + schulte). Каркас + контент по (game, level);
  // {n} в unlockHint_* = порог threshold из level-progression, подставляется кодом.
  // Ключ = unlock{Label|Hint}_<game_id>_<levelKey без не-алфанумерики> ──
  unlockNextFmt: { ru: '🔒 Следующий {label}: {hint}', en: '🔒 Next {label}: {hint}' },
  unlockProgressFmt: { ru: ' · прогресс {n}/{m}', en: ' · progress {n}/{m}' },
  unlockLabel_schulte_table_10x10: { ru: '10×10 (мастер)', en: '10×10 (master)' },
  unlockHint_schulte_table_6x6: { ru: 'Пройди Шульте 5×5 за ≤{n} сек', en: 'Complete Schulte 5×5 in ≤{n} s' },
  unlockHint_schulte_table_7x7: { ru: 'Пройди Шульте 6×6 за ≤{n} сек два раза подряд', en: 'Complete Schulte 6×6 in ≤{n} s twice in a row' },
  unlockHint_schulte_table_8x8: { ru: 'Пройди Шульте 7×7 за ≤{n} сек два раза подряд', en: 'Complete Schulte 7×7 in ≤{n} s twice in a row' },
  unlockHint_schulte_table_9x9: { ru: 'Пройди Шульте 8×8 за ≤{n} сек два раза подряд', en: 'Complete Schulte 8×8 in ≤{n} s twice in a row' },
  unlockHint_schulte_table_10x10: { ru: 'Пройди Шульте 9×9 за ≤{n} сек два раза подряд', en: 'Complete Schulte 9×9 in ≤{n} s twice in a row' },
  unlockLabel_n_back_4back: { ru: '4-back (продвинутый)', en: '4-back (advanced)' },
  unlockHint_n_back_2back: { ru: 'Достигни d′ ≥ {n} на 1-back', en: 'Reach d′ ≥ {n} on 1-back' },
  unlockHint_n_back_3back: { ru: 'Достигни d′ ≥ {n} на 2-back два раза подряд', en: 'Reach d′ ≥ {n} on 2-back twice in a row' },
  unlockHint_n_back_4back: { ru: 'Достигни d′ ≥ {n} на 3-back два раза подряд', en: 'Reach d′ ≥ {n} on 3-back twice in a row' },
  unlockLabel_digit_span_backward: { ru: 'Обратный', en: 'Backward' },
  unlockHint_digit_span_backward: { ru: 'Достигни span ≥ {n} на прямом', en: 'Reach span ≥ {n} on forward' },
  unlockLabel_corsi_backward: { ru: 'Обратный', en: 'Backward' },
  unlockHint_corsi_backward: { ru: 'Достигни Corsi span ≥ {n} на прямом', en: 'Reach Corsi span ≥ {n} on forward' },
  unlockHint_memory_matrix_4x4: { ru: '{n} правильных подряд на 3×3', en: '{n} correct in a row on 3×3' },
  unlockHint_memory_matrix_5x5: { ru: '{n} правильных на 4×4 два раза', en: '{n} correct on 4×4 twice' },
  unlockHint_memory_matrix_6x6: { ru: '{n} правильных на 5×5 два раза', en: '{n} correct on 5×5 twice' },
  unlockLabel_picture_pairs_8pairs: { ru: '8 пар', en: '8 pairs' },
  unlockLabel_picture_pairs_10pairs: { ru: '10 пар', en: '10 pairs' },
  unlockLabel_picture_pairs_12pairs: { ru: '12 пар', en: '12 pairs' },
  unlockHint_picture_pairs_8pairs: { ru: 'Пройди 6 пар за ≤{n} сек', en: 'Complete 6 pairs in ≤{n} s' },
  unlockHint_picture_pairs_10pairs: { ru: 'Пройди 8 пар за ≤{n} сек', en: 'Complete 8 pairs in ≤{n} s' },
  unlockHint_picture_pairs_12pairs: { ru: 'Пройди 10 пар за ≤{n} сек два раза подряд', en: 'Complete 10 pairs in ≤{n} s twice in a row' },
  unlockLabel_math_sprint_medium: { ru: 'Средний (×/÷, до 100)', en: 'Medium (×/÷, up to 100)' },
  unlockLabel_math_sprint_hard: { ru: 'Тяжёлый (двузначные)', en: 'Hard (two-digit)' },
  unlockHint_math_sprint_medium: { ru: '{n}+ задач за 30 сек на лёгком', en: '{n}+ problems in 30 s on easy' },
  unlockHint_math_sprint_hard: { ru: '{n}+ за 30 сек на среднем два раза', en: '{n}+ in 30 s on medium twice' },

  // Авто-растущие уровни (одна строка на игру)
  corsiLvlAuto: { ru: 'Ур. {n} — растёт сам (span → скорость → обратный порядок)', en: 'Lv {n} — grows with results (span → speed → reverse)' },
  // ОДИН СЛОВАРЬ НА ДВЕ СТОПКИ. Подсказка «Зрительного поиска» жила инлайн-картой
  // на 7 языков в самом экране; нативный экран зовёт ту же фразу через
  // flutter/lib/shell/l10n.dart, и два источника одной строки — это место, где
  // перевод разъезжается молча. Карты убраны, накладки всех 12 языков заполнены.
  vsFindAll: { ru: 'Найди все такие фигуры — в любом повороте', en: 'Find all of these shapes — in any rotation' },
  vsFindConj: { ru: 'Найди фигуру такого цвета и формы', en: 'Find the shape with this colour and form' },
  vsearchLvlAuto: { ru: 'Ур. {n} — растёт сам по результату (объектов и целей больше)', en: 'Lv {n} — grows with results (more items & targets)' },
  ospanLvlAuto: { ru: 'Ур. {n} — растёт сам (набор → сложнее счёт → быстрее показ)', en: 'Lv {n} — grows with results (set size → harder math → faster)' },
  hanoiLvlAuto: { ru: 'Ур. {n} — растёт сам: больше дисков, затем 4 и 5 стержней', en: 'Lv {n} — grows with results: more discs, then 4 and 5 pegs' },
  rspanLvlAuto: { ru: 'Ур. {n} — растёт сам: больше фраз в наборе (держать больше последних слов)', en: 'Lv {n} — grows with results: more sentences per set' },

  // Переключение (switching-task): режимы, метки задач (taskMeta через translateFor)
  stimulusLabel: { ru: 'Что показывать', en: 'Stimulus' },
  switchMode_mix: { ru: 'Цифра+буква', en: 'Digit+letter' },
  switchMode_num2: { ru: 'Двузначные', en: '2-digit' },
  switchMode_num3: { ru: 'Трёхзначные', en: '3-digit' },
  switchMode_letters: { ru: 'Только буквы', en: 'Letters' },
  rulesColon: { ru: 'Правила:', en: 'Rules:' },
  switchTopBadgeHint: { ru: 'Плашка сверху скажет, ЧТО оценивать сейчас. Левая кнопка / правая кнопка.', en: 'The top badge tells WHAT to judge now. Left / right button.' },
  judgeCue: { ru: 'ОЦЕНИ', en: 'JUDGE' },
  cueNumber: { ru: 'ЧИСЛО', en: 'NUMBER' },
  cueLetter: { ru: 'БУКВА', en: 'LETTER' },
  cueParity: { ru: 'ЧЁТНОСТЬ', en: 'PARITY' },
  cueSize: { ru: 'РАЗМЕР', en: 'SIZE' },
  cueVowelQ: { ru: 'ГЛАСНАЯ?', en: 'VOWEL?' },
  cueHalf: { ru: 'ПОЛОВИНА', en: 'HALF' },
  ansOdd: { ru: 'нечёт', en: 'odd' },
  ansEven: { ru: 'чёт', en: 'even' },
  ansVowel: { ru: 'гласная', en: 'vowel' },
  ansConsonant: { ru: 'согласная', en: 'conson.' },

  // Маджонг
  pairsWord: { ru: 'пар', en: 'pairs' },
  layerOne: { ru: 'слой', en: 'layer' },
  layerMany: { ru: 'слоя', en: 'layers' },
  playLevelBtn: { ru: 'Играть — уровень {n}', en: 'Play — level {n}' },

  // Сортировка товаров (goods-sort)
  goodsSetsLabel: { ru: '🛒 Товары', en: '🛒 Goods' },
  goodsSet_drinks: { ru: 'Напитки', en: 'Drinks' },
  goodsSet_food: { ru: 'Еда', en: 'Food' },
  goodsSet_toys: { ru: 'Игрушки', en: 'Toys' },
  goodsSet_pets: { ru: 'Зверята', en: 'Critters' },
  goodsSet_dairy: { ru: 'Молочное', en: 'Dairy' },
  goodsSet_mix: { ru: 'Микс', en: 'Mix' },
  // Пометка на «Молочном»: набор намеренно собран из неразличимых бутылок, и
  // человек имеет право узнать это ДО старта, а не на третьем уровне.
  goodsSetAlike: { ru: 'похожи', en: 'look-alike' },
  // Срок открытия набора. Порог не назначен вкусом — он выведен из размера пула
  // (см. setUnlockLevel в app/games/goods-sort.tsx). Обещание без срока
  // раздражает сильнее, чем отсутствие набора, поэтому {n} обязателен.
  goodsSetFromLevel: { ru: 'с {n}-го уровня', en: 'from level {n}' },
  tooManyMoves: { ru: '🔁 Слишком много ходов', en: '🔁 Too many moves' },

  // Мнемоника / матрица памяти / n-back / анаграммы
  mnemMemorizeWords: { ru: 'Запомните {n} слов', en: 'Memorize {n} words' },
  mnemMemorizeNumbers: { ru: 'Запомните {n} чисел', en: 'Memorize {n} numbers' },
  /*
   * «МНЕМОНИКА», НАСТРОЙКА: ОДИН ПУТЬ ЗАПУСКА ПО УРОВНЮ (задача 1b92333a, вариант A, 30.09.2026).
   * Строка над «Начать» говорит, что именно запустится; свободная тренировка — отдельно и с
   * прямой пометкой, что уровень не меняется.
   */
  mnemLevelLine: { ru: 'Уровень {level}: запомнить {n} по порядку', en: 'Level {level}: remember {n} in order' },
  mnemLevelLinePegs: { ru: 'Уровень {level}: тренировка таблицы опор', en: 'Level {level}: practise the peg table' },
  mnemFreeTraining: { ru: 'Свободная тренировка', en: 'Free practice' },
  mnemFreeTrainingNote: { ru: 'Любое число элементов. Уровень не меняется.', en: 'Any number of items. Your level does not change.' },
  mnemFreeTrainingStart: { ru: 'Тренировка: {n} — без уровня', en: 'Practice: {n} — no level change' },
  mmMemorizeRed: { ru: '🔴 Запомни КРАСНЫЕ', en: '🔴 Memorize RED' },
  mmMemorizePurple: { ru: '🟣 Запомни ФИОЛЕТОВЫЕ', en: '🟣 Memorize PURPLE' },
  mmNowRed: { ru: '🔴 Теперь КРАСНЫЕ', en: '🔴 Now RED' },
  mmPurpleFirst: { ru: '🟣 Сначала ФИОЛЕТОВЫЕ', en: '🟣 Purple first' },
  // Кнопки ответа n-back — ключами suiteModeSimon («Позиция») и label_sound («Звук»): подсказка обязана называть их так же (приёмка 6596a00d, 01.10.2026).
  nBackDualHint: { ru: 'Жми «Позиция», если позиция повторяет {n} назад. Жми «Звук», если буква повторяет {n} назад. Можно жать обе', en: 'Tap Position if the position repeats {n} back. Tap Sound if the letter repeats {n} back. You can tap both' },
  // Смена глубины посреди партии — ось 9 (задача 103cd98d).
  nBackSwitchNow: { ru: 'Теперь {n}-back', en: 'Now {n}-back' },
  nBackStepsBack: { ru: 'Шагов назад: {n}', en: 'Steps back: {n}' },
  nBackMatchWhenSame: { ru: 'Позиция совпала — нажмите «{match}».', en: 'Same position? Tap {match}.' },
  nBackShare: { ru: 'Прошёл {n}-back в PsyGames с точностью {p}% — обгони!', en: 'I reached {n}-back in PsyGames at {p}% accuracy — beat that!' },
  anagramTheme_all: { ru: 'Все', en: 'All' },
  anagramTheme_animals: { ru: 'Животные', en: 'Animals' },
  anagramTheme_food: { ru: 'Еда', en: 'Food' },
  anagramTheme_nature: { ru: 'Природа', en: 'Nature' },
  anagramTheme_home: { ru: 'Предметы', en: 'Objects' },
  anagramTheme_transport: { ru: 'Транспорт', en: 'Transport' },
  // v1.140: подписи выбора скина питомца на /pet
  petSkinCat: { ru: 'Нейро-кот', en: 'Neuro Cat' },
  petSkinRobot: { ru: 'Робот', en: 'Robot' },
  petSkinConstellation: { ru: 'Нейрон', en: 'Neuron' },   // скин ≠ стадия «Созвездие» (коллизия имён, аудит Кодекса)

  // Справка для семи игр, у которых раньше открывалось пустое окно «как играть».
  countingGroupIntroDesc: {
    ru: 'Четыре подхода к одному навыку. «Счётчик» держит число в уме, пока прибавляются новые; «Ползунок» просит прикинуть величину без вычисления; «Спринт» гонит простые примеры на скорость; «Связки» раскладывают число на слагаемые.\n\nСчёт в уме — не про арифметику как таковую. Он держится на рабочей памяти: промежуточный результат надо удержать, пока считаешь следующий шаг. Поэтому счёт проседает от усталости раньше, чем чтение или речь, и по нему заметно, в какой ты форме.',
    en: 'Four takes on one skill. Counter holds a number while new ones are added; Slider asks you to estimate without computing; Sprint pushes simple sums for speed; Bonds split a number into parts.\n\nMental arithmetic is not really about arithmetic. It rests on working memory: you must hold an intermediate result while computing the next step. That is why counting degrades with fatigue earlier than reading or speech — and why it shows what shape you are in.',
  },
  relaxationGroupIntroDesc: {
    ru: 'Три короткие передышки: «Дыхание» задаёт ритм вдоха и выдоха, «Глаза и дыхание» чередует одно с другим, «Гимнастика для глаз» разгружает взгляд после экрана.\n\nЗдесь ничего не меряется. Внимание и рабочая память восстанавливаются в паузах — после короткого перерыва следующая игра идёт ровнее.',
    en: 'Three short breaks: Breathing paces your inhale and exhale, Eyes & breathing alternates the two, Eye Gymnastics rests your eyes after the screen.\n\nNothing is measured here. Attention and working memory recover during pauses — after a short break the next game goes more smoothly.',
  },
  wordsGroupIntroDesc: {
    ru: 'Шесть упражнений на словарь, от узнавания к извлечению. Узнать слово в списке легко: правильный ответ лежит перед глазами. Вспомнить его без подсказки — другая работа, и именно она держит живую речь.\n\nПорядок внутри развилки по нарастанию усилия: словарь с интервальными повторами, сортировка по смыслу, пропущенное слово в фразе, «слово это или не слово», анаграммы и, наконец, беглость — назвать как можно больше слов на букву за минуту.',
    en: 'Six vocabulary exercises, from recognition to retrieval. Spotting a word in a list is easy: the answer is in front of you. Recalling it unaided is different work — and that is what carries fluent speech.\n\nInside the hub they run in order of effort: spaced repetition, sorting by meaning, the missing word in a phrase, word-or-not decisions, anagrams, and finally fluency — as many words with one letter as you can in a minute.',
  },
  hearingGroupIntroDesc: {
    ru: 'Три упражнения, где задание ЗВУЧИТ, а не написано. Минимальные пары учат слышать разницу между близкими звуками чужого языка; тоны китайского — различать мелодию слога, от которой зависит смысл; эхо псевдослов проверяет, сколько звучания вы удерживаете в голове.\n\nРодной язык глушит чужие звуки: тех, которых в нём нет, мозг подгоняет под привычные и со временем перестаёт различать вовсе. Все три возвращают слух к этой разнице.',
    en: 'Three exercises where the task is HEARD, not written. Minimal pairs teach you to hear the difference between close foreign sounds; Chinese tones train the melody of a syllable that carries the meaning; pseudoword echo measures how much sound you can hold in your head.\n\nYour native language mutes foreign sounds: the ones it lacks get bent into familiar shapes until you stop hearing the difference. All three bring that difference back.',
  },
  searchGroupIntroDesc: {
    ru: 'Найти нужное среди похожего — один навык в шести обличьях. Зрительный поиск и корректурная проба ищут заданный знак среди отвлекающих; «Найди отличия» сравнивает две картинки; маджонг ищет пару среди свободных плиток; таблицы Шульте гонят взгляд по сетке чисел; быстрый счёт просит назвать количество без пересчёта.\n\nКорректурная проба здесь не случайно: вычёркивать буквы в тексте — тот же поиск, просто цель задана знаком, а не формой.',
    en: 'Finding the one among the many — one skill in six guises. Visual search and the proofreading test hunt a given symbol among distractors; Spot the Difference compares two pictures; mahjong looks for a pair among free tiles; Schulte tables drive the gaze across a grid; quick count asks for a quantity without counting.\n\nThe proofreading test belongs here: crossing out letters is the same search, with the target set by a symbol rather than a shape.',
  },
  riskGroupIntroDesc: {
    ru: 'Три классические пробы на решения, когда исход неизвестен. В BART надуваешь шар: каждый насос добавляет выигрыш и приближает взрыв. В Iowa четыре колоды, две из которых выгодны только на вид, и понять это можно лишь по опыту. В PRL правило меняется посреди игры, и надо заметить, что выгодный выбор стал невыгодным.\n\nВместе они показывают три разные ошибки: слишком рано остановиться, слишком долго держаться за привычное и слишком поздно заметить перемену.',
    en: 'Three classic paradigms for choosing when the outcome is unknown. In BART you inflate a balloon: each pump adds winnings and brings the burst closer. In Iowa four decks, two of them profitable only in appearance — experience is the only way to tell. In PRL the rule flips mid-game and you must notice that the good choice went bad.\n\nTogether they expose three different errors: stopping too early, clinging to the familiar too long, and noticing the change too late.',
  },
  dictationIntroDesc: {
    ru: 'Фраза звучит, но на экране её нет — ненабранные знаки стоят точками. Вы печатаете услышанное целиком, и опечатка держит курсор на месте, пока не нажата верная клавиша. Прослушать можно сколько угодно раз: это подача задания, а не подсказка.\n\nСмысл не в скорости печати. Чтение и набор идут у человека с разной скоростью, и быстрый канал обгоняет медленный — глаз убегает вперёд, рука отстаёт, внимание рвётся. Диктант сводит их, ПРИТОРМАЖИВАЯ быстрый: голос задаёт темп, и рука обязана успеть, ничего не пропустив. На итоге видно знаки в минуту, точность и слабые клавиши — буквы, на которых вы сбиваетесь чаще всего.',
    en: 'The phrase is spoken but not shown — untyped characters stay dotted. You type what you heard in full, and a typo holds the cursor until the right key is pressed. Replay as often as you like: that is the task being delivered, not a hint.\n\nThe point is not typing speed. Reading and typing run at different speeds, and the fast channel outruns the slow one — the eye races ahead, the hand lags, attention tears. Dictation brings them together by SLOWING the fast one: the voice sets the pace and the hand must keep up without dropping anything. The result shows characters per minute, accuracy, and your weak keys — the letters you stumble on most.',
  },
  chineseTonesIntroDesc: {
    ru: 'Звучит один китайский слог. Ты отвечаешь, каким тоном он произнесён: ровным, восходящим, падающе-восходящим или падающим. Дальше — выбираешь и сам слог из четырёх написаний.\n\nВ китайском тон не украшение, а часть слова: mā — «мама», mà — «ругать», один и тот же слог. Для уха, выросшего на русском, это самая непривычная часть языка: у нас высота голоса несёт интонацию фразы, а не смысл слова, и мозг поначалу просто не слышит разницу. Здесь она разбирается по одному слогу, пока не станет слышна сама.',
    en: 'One Chinese syllable is played. You answer which tone it carried: level, rising, dipping, or falling. Later you also pick the syllable itself from four spellings.\n\nIn Chinese the tone is not decoration but part of the word: mā is “mother”, mà is “to scold” — the same syllable. For an ear raised on a non-tonal language this is the most alien part of the language: pitch there carries the melody of a sentence, not the meaning of a word, and at first the brain simply does not hear the difference. Here it is taken apart one syllable at a time, until it becomes audible on its own.',
  },
  phonemePairsIntroDesc: {
    ru: 'Два слова звучат почти одинаково и различаются одним-единственным звуком: ship или sheep, bad или bed. Слушаешь запись и выбираешь, что прозвучало.\n\nРодной язык глушит чужие звуки: тех, которых в нём нет, мозг подгоняет под привычные и со временем перестаёт их различать вообще. Упражнение возвращает слух к этой разнице — с неё начинается и понимание беглой речи, и собственное произношение.',
    en: 'Two words sound nearly identical and differ by a single sound: ship or sheep, bad or bed. You listen and pick which one was said.\n\nYour native language mutes foreign sounds: the ones it lacks get bent into familiar shapes until you stop hearing the difference at all. This brings that distinction back — and both understanding fast speech and your own pronunciation start there.',
  },
  pseudowordEchoIntroDesc: {
    ru: 'Звучит выдуманное слово — такого нет ни в одном языке. Твоя задача выбрать, как оно пишется.\n\nПочему именно несуществующее: настоящее слово узнаётся целиком, по памяти, и разбирать его на звуки не приходится. С выдуманным этот путь закрыт — надо удержать звучание в голове и разложить на части. Это чистая проверка фонологической памяти, на которой держится запоминание новых слов чужого языка.',
    en: 'You hear an invented word — one that exists in no language. Your task is to pick how it is spelled.\n\nWhy invented: a real word is recognised whole, from memory, and never has to be broken into sounds. An invented one closes that shortcut — you must hold the sound in your head and take it apart. That is a clean measure of phonological memory, the thing new foreign vocabulary rests on.',
  },
  listeningSpanIntroDesc: {
    ru: 'Слушаешь ряд слов и повторяешь их в том же порядке. С каждым уровнем ряд длиннее.\n\nЭто слуховая версия охвата памяти, и она труднее зрительной: картинку можно мысленно «сфотографировать», а звук исчезает в тот же миг, как прозвучал. Тренирует рабочую память в том виде, в каком она работает на совещании, на лекции и в разговоре на чужом языке.',
    en: 'You hear a list of words and repeat it in the same order. Each level makes the list longer.\n\nThis is the auditory version of memory span, and it is harder than the visual one: a picture can be "photographed" in the mind, sound is gone the instant it ends. It trains working memory in the form it actually works in — in meetings, in lectures, in a conversation in a foreign language.',
  },
  spanGroupIntroDesc: {
    ru: 'Это не отдельное упражнение, а развилка: карточка открывает группу тестов на охват памяти. Внутри — цифры и пространство, прямой порядок и обратный.\n\nПрямой порядок показывает, сколько элементов удаётся удержать. Обратный требует ещё и вертеть их в уме, ничего не потеряв, — потому и даётся заметно хуже. Выбери нужный вариант внутри.',
    en: 'This is not an exercise but a hub: the card opens a group of memory-span tests. Inside — digits and space, forward order and backward.\n\nForward order shows how many items you can hold. Backward also demands turning them over in your mind without dropping any — which is why it comes out noticeably worse. Pick the variant you want inside.',
  },
  samuraiTitleIntroDesc: {
    ru: 'Пять сеток 9×9, сцепленных углами: каждый угловой блок принадлежит сразу двум сеткам. Правила обычной судоку действуют в каждой сетке отдельно.\n\nВся трудность в общих блоках. Цифра, поставленная в углу, меняет расклад сразу в двух сетках, поэтому решать их по очереди не выйдет — приходится держать в голове обе.',
    en: 'Five 9×9 grids locked together at the corners: every corner block belongs to two grids at once. Ordinary sudoku rules apply within each grid separately.\n\nAll the difficulty lives in the shared blocks. A digit placed in a corner changes the picture in two grids at once, so solving them one after another does not work — you have to hold both in your head.',
  },
  fractalTitleIntroDesc: {
    ru: 'За каждой клеткой верхней сетки спрятана целая судоку. Решаешь вложенную — её ответ становится цифрой в клетке верхней.\n\nРешение идёт на двух уровнях сразу. Верхняя сетка говорит, какая цифра нужна внизу, а вложенная — можно ли её там вообще получить. Когда эти два ответа расходятся, придётся возвращаться и переигрывать нижнюю.',
    en: 'Behind every cell of the top grid hides a whole sudoku. Solve the nested one and its answer becomes the digit in that cell above.\n\nYou are solving on two levels at once. The top grid tells you which digit is needed below; the nested one tells you whether that digit can be reached there at all. When those two answers disagree, you go back and redo the lower grid.',
  },
  attentionConflictIntroDesc: {
    ru: 'Это не отдельное упражнение, а развилка: карточка открывает группу тестов на подавление автоматической реакции.\n\nОбщее у них одно — правильный ответ спорит с тем, который просится сам. Прочитать слово легче, чем назвать цвет, которым оно написано. Нажать на всё подряд легче, чем вовремя удержаться. Тренируется именно этот зазор между «хочется» и «надо». Выбери нужный тест внутри.',
    en: 'This is not an exercise but a hub: the card opens a group of tests on suppressing an automatic response.\n\nThey share one thing — the correct answer competes with the one that suggests itself. Reading a word is easier than naming the colour it is printed in. Pressing everything is easier than holding back at the right moment. What gets trained is exactly that gap between the easy move and the right one. Pick the test you want inside.',
  },

  // ── Подписи чисел в шапке игры (v1.176). Каждая цифра в HUD обязана иметь
  // рядом СЛОВО: «✗c3» и «VE 34» человек не расшифровывает, а по этим числам
  // его судят. Слова короткие — шапка обязана влезать в телефон 390 pt.
  hud_correct: { ru: 'Верно', en: 'Correct' },
  hud_errors: { ru: 'Ошибок', en: 'Errors' },
  hud_missed: { ru: 'Пропуск', en: 'Missed' },
  hud_false: { ru: 'Ложных', en: 'False' },
  hud_held: { ru: 'Удержано', en: 'Held' },
  hud_trials: { ru: 'Проб', en: 'Trials' },
  hud_span: { ru: 'Охват', en: 'Span' },
  hud_entered: { ru: 'Введено', en: 'Entered' },
  hud_bank: { ru: 'Банк', en: 'Bank' },
  hud_atRisk: { ru: 'В игре', en: 'At risk' },
  hud_pops: { ru: 'Взрывов', en: 'Pops' },
  hud_avgPumps: { ru: 'Ср. накачек', en: 'Avg pumps' },
  hud_cueGain: { ru: 'Подсказка', en: 'Cue gain' },
  hud_interference: { ru: 'Помеха', en: 'Interference' },
  hud_reversals: { ru: 'Смен', en: 'Switches' },
  hud_inBlock: { ru: 'В блоке', en: 'In block' },
  hud_goodDecks: { ru: 'Выгодных', en: 'Good decks' },
  hud_badDecks: { ru: 'Рисковых', en: 'Risky decks' },
  hud_card: { ru: 'Карта', en: 'Card' },
  hud_moves: { ru: 'Ходов', en: 'Moves' },
  hud_linked: { ru: 'Связано', en: 'Linked' },
  hud_puzzle: { ru: 'Задача', en: 'Puzzle' },
  hud_streak: { ru: 'Серия', en: 'Streak' },
  /**
   * Слово похвалы у места действия. Три ступени по длине серии: короткая —
   * сдержанно, длинная — громко. Одно слово на всё обесценивается к третьему
   * разу, поэтому их три (приём снят с эталона жанра, §30.3 карты геймификации).
   */
  praise_good:    { ru: 'Точно!', en: 'Nice!' },
  praise_great:   { ru: 'Отлично!', en: 'Great!' },
  praise_perfect: { ru: 'Великолепно!', en: 'Superb!' },
  // Личный рекорд серии — самореферентная цель вместо абсолютного счёта
  // (решение Дениса 30.08.2026, обоснование в `services/streak.ts`).
  hud_best: { ru: 'Рекорд', en: 'Best' },
  hud_repeats: { ru: 'Повторов', en: 'Repeats' },
  hud_words: { ru: 'Слов', en: 'Words' },
  hud_solved: { ru: 'Решено', en: 'Solved' },
  hud_step: { ru: 'Шаг', en: 'Step' },
  hud_point: { ru: 'Точка', en: 'Point' },
  hud_letter: { ru: 'Буква', en: 'Letter' },
  hud_netAlerting: { ru: 'Бдительность', en: 'Alerting' },
  hud_netOrienting: { ru: 'Ориентир', en: 'Orienting' },
  hud_netExecutive: { ru: 'Контроль', en: 'Executive' },
  hud_cycle: { ru: 'Цикл', en: 'Cycle' },
  // <<< LEVEL_RULES

  // ── ПРАВИЛА УРОВНЯ (v1.130.0). Текст всплывашки «что изменилось на этом уровне».
  // Раньше жил инлайном в играх на ДВУХ языках (`ru ? .ru : .en`) — десять локалей
  // читали объяснение механики по-английски. Ключ собирается кодом:
  // levelRuleKey(gameId, rule.key, field) → lr_<игра>_<правило>_<title|rule|example>.
  // ⚠️ Правило без ключей здесь = правило без перевода: гейт level-rules-i18n красный.
  lr_chess_blind_moves_title: { ru: 'Фигуры начали ходить', en: 'The pieces start moving' },
  lr_chess_blind_moves_rule: { ru: 'До пятого уровня позиция замирала, и достаточно было запомнить картинку. С шестого после показа фигуры делают ходы вслепую — и держать надо не картинку, а то, как она изменилась.', en: 'Up to level 5 the position froze and remembering the picture was enough. From level 6 the pieces make blind moves after the display — and what you must hold is not the picture but how it changed.' },
  lr_chess_blind_moves_example: { ru: 'Пример: «конь b1 — c3». Двигай его в голове и запоминай новое место, старое больше не считается.', en: 'Example: "knight b1 to c3". Move it in your head and remember the new square; the old one no longer counts.' },
  lr_chess_blind_locate_title: { ru: 'Вопрос перевернулся', en: 'The question flips' },
  lr_chess_blind_locate_rule: { ru: 'Раньше спрашивали «что стоит на этой клетке» — ты проверял одно место. Теперь спрашивают «где стоит эта фигура», и искать приходится по всей доске.', en: 'It used to ask "what stands on this square" — you checked one place. Now it asks "where does this piece stand", and you have to search the whole board.' },
  lr_chess_blind_locate_example: { ru: 'Держать позицию списком «клетка → фигура» больше не выйдет. Нужен обратный список: «фигура → клетка».', en: 'Holding the position as "square → piece" stops working. You need the reverse list: "piece → square".' },
  lr_corsi_reverse_title: { ru: 'Обратный порядок', en: 'Reverse order' },
  lr_corsi_reverse_rule: { ru: 'С этого уровня повторяй последовательность В ОБРАТНОМ порядке — от последнего блока к первому.', en: 'From this level on, reproduce the sequence in REVERSE — from the last block back to the first.' },
  lr_corsi_reverse_example: { ru: 'Пример: загорелись блоки 1 → 2 → 3 — нажимай 3, 2, 1.', en: 'Example: blocks flash 1 → 2 → 3 — tap 3, 2, 1.' },
  lr_stroop_noise_title: { ru: 'Знаки вокруг стимула', en: 'Symbols around the stimulus' },
  lr_stroop_noise_rule: { ru: 'Вокруг стимула появляются посторонние знаки. Они ничего не значат — задача та же самая, просто найти нужное труднее.', en: 'Extra symbols appear around the stimulus. They mean nothing — the task is exactly the same, it is just harder to find what matters.' },
  lr_stroop_noise_example: { ru: 'Пример: к заданию они не относятся. Смотри только на сам стимул.', en: 'Example: they are not part of the task. Look only at the stimulus itself.' },
  lr_stroop_switch_title: { ru: 'Правило может смениться', en: 'The rule can switch' },
  lr_stroop_switch_rule: { ru: 'Иногда посреди партии задание меняется: вместо цвета чернил нужно ответить по значению слова — или наоборот. Какое правило действует сейчас, написано строкой под словом. Читай её перед каждым ответом: чем выше уровень, тем чаще смена.', en: 'Sometimes the task changes mid-game: instead of the INK colour you answer by the word MEANING, or the other way round. The line under the word tells you which rule applies right now. Read it before every answer: the higher the level, the more often it switches.' },
  lr_stroop_switch_example: { ru: 'Пример: слово «КРАСНЫЙ» написано синими чернилами. Если строка говорит про цвет ЧЕРНИЛ — жми синюю плашку, если про ЗНАЧЕНИЕ слова — красную.', en: 'Example: the word "RED" is written in blue ink. If the line mentions INK colour, tap the blue swatch; if it mentions word MEANING, tap the red one.' },
  lr_switching_task_noise_title: { ru: 'Значки вокруг задания', en: 'Shapes around the task' },
  lr_switching_task_noise_rule: { ru: 'Вокруг цифры и буквы появляются посторонние значки. Оценивать по-прежнему надо только то, что просит плашка сверху.', en: 'Extra shapes appear around the digit and the letter. Judge only what the cue at the top asks for.' },
  lr_switching_task_noise_example: { ru: 'Пример: значки не цифра и не буква — их не оценивают.', en: 'Example: a shape is neither a digit nor a letter — it is not judged.' },
  lr_corsi_hold_title: { ru: 'Пауза перед ответом', en: 'A pause before you answer' },
  lr_corsi_hold_rule: { ru: 'С этого уровня между последней вспышкой и вводом появляется пауза, и дальше она растёт. Последовательность придётся удерживать в уме дольше — длина и темп показа при этом прежние.', en: 'From this level a pause appears between the last flash and your input, and it grows further on. You have to hold the sequence in mind for longer — the length and the pace of the flashes stay the same.' },
  lr_corsi_hold_example: { ru: 'Блоки отгорели, поле молчит пару секунд — и только потом можно нажимать.', en: 'The blocks have finished flashing, the board stays quiet for a couple of seconds — only then can you tap.' },
  lr_cpt_lookalike_title: { ru: 'Буквы-ловушки', en: 'Look-alike traps' },
  lr_cpt_lookalike_rule: { ru: 'Среди букв всё чаще попадаются похожие на X: K, Y, V, W, N, M. Не жми на них — жди настоящую X (после A).', en: 'Letters that resemble X now appear more often: K, Y, V, W, N, M. Don\'t tap them — wait for a real X (after A).' },
  lr_cpt_lookalike_example: { ru: 'Пример: мелькнула K — руки прочь, это не X.', en: 'Example: a K flashes by — hands off, it\'s not an X.' },
  lr_cpt_newtarget_title: { ru: 'Мишень сменилась', en: 'The target changed' },
  lr_cpt_newtarget_rule: { ru: 'С этого уровня ждать надо НЕ X. Нужная буква названа в подсказке над полем — и меняется от уровня к уровню.', en: 'From this level the target is no longer X. The letter you need is named in the hint above the field, and it changes from level to level.' },
  lr_cpt_newtarget_example: { ru: 'Пример: сказано «жми на K» — значит X теперь обычная буква, мимо неё.', en: 'Example: if the hint says tap K, then X is just another letter — let it pass.' },
  lr_cpt_colorrule_title: { ru: 'Цвет тоже правило', en: 'Colour is part of the rule' },
  lr_cpt_colorrule_rule: { ru: 'Теперь мишень засчитывается только КРАСНАЯ. Та же буква другого цвета — ловушка, жать нельзя.', en: 'Now only a RED target counts. The same letter in another colour is a trap — don\'t tap it.' },
  lr_cpt_colorrule_example: { ru: 'Пример: мишень красная — жми. Та же буква синей — мимо.', en: 'Example: the target in red — tap. The same letter in blue — let it pass.' },
  lr_digit_span_reverse_title: { ru: 'Ввод с конца', en: 'Type backwards' },
  lr_digit_span_reverse_rule: { ru: 'С этого уровня вводи цифры В ОБРАТНОМ порядке — от последней к первой.', en: 'From this level on, enter the digits in REVERSE order — last digit first.' },
  lr_digit_span_reverse_example: { ru: 'Пример: показано 4 9 2 — вводи 294.', en: 'Example: shown 4 9 2 — type 294.' },
  lr_find_differences_subtle_title: { ru: 'Отличия тоньше', en: 'Subtler differences' },
  lr_find_differences_subtle_rule: { ru: 'Теперь отличия чаще в размере и повороте зверя, и с каждым уровнем они меньше, но не исчезают. Сравнивай каждую пару внимательно — подмена зверя стала редкой. Раундов в среднем на один больше каждые 8 уровней, и закрыть надо все.', en: 'Differences are now mostly in a creature’s size and rotation, and they get smaller every level, but never vanish. Compare each pair carefully — swapped creatures are rare now. Every 8 levels there is one more round on average, and you must clear them all.' },
  lr_find_differences_subtle_example: { ru: 'Пример: L34 — поворот на 85° вместо 90°, L50 — уже на 39°; на L57 раундов 6 вместо 3.', en: 'Example: L34 — a turn of 85° instead of 90°; L50 — just 39°; at L57 there are 6 rounds instead of 3.' },
  lr_goods_sort_goalpick_title: { ru: 'Цель: собрать названные', en: 'Goal: gather the named' },
  lr_goods_sort_goalpick_rule: { ru: 'Теперь у уровня бывает своя цель, и она написана над шкафом. «Собрать тройки» — значит убрать именно те товары, что показаны картинками; остальное можно оставить на полках.', en: 'Levels now carry their own goal, written above the cabinet. “Gather triples” means clearing exactly the goods shown — the rest may stay on the shelves.' },
  lr_goods_sort_goalpick_example: { ru: 'Пример: 🚩 Собрать тройки: молоко, кола. Собрал обе — уровень пройден, даже если кефир ещё стоит.', en: 'Example: 🚩 Gather triples of: milk, cola. Clear both and the level is done, even with kefir still there.' },
  lr_goods_sort_strict_title: { ru: "Строгая укладка", en: "Strict placing" },
  lr_goods_sort_strict_rule: { ru: "На этом уровне товар можно класть только в ПУСТУЮ нишу или поверх ТАКОГО ЖЕ. Положить что попало куда попало больше нельзя — думай на ход вперёд, иначе перекроешь себе дорогу.", en: "On this level a good goes only into an EMPTY niche or on top of the SAME good. No more dropping anything anywhere — think a move ahead or you will block your own way." },
  lr_goods_sort_strict_example: { ru: "Пример: в нише стоит кола — сверху можно только колу. Кефир туда не встанет, ему нужна пустая ниша или другой кефир.", en: "Example: a niche holds cola — only cola goes on top. Kefir will not fit there; it needs an empty niche or another kefir." },
  lr_goods_sort_blocked_title: { ru: 'Запертая ниша', en: 'Locked niche' },
  lr_goods_sort_blocked_rule: { ru: 'Ниша с замком закрыта: класть в неё нельзя. Откроется сама, когда рядом соберётся тройка — освобождай соседей.', en: 'A niche with a padlock is shut — nothing goes in. It opens by itself once a triple clears next to it, so free the neighbours.' },
  lr_goods_sort_blocked_example: { ru: 'Пример: 🔒 в углу. Собери тройку в соседней нише — замок спадёт.', en: 'Example: 🔒 in the corner. Clear a triple in the adjacent niche and the lock falls off.' },
  lr_goods_sort_goalfree_title: { ru: 'Цель: освободить ниши', en: 'Goal: free the niches' },
  lr_goods_sort_goalfree_rule: { ru: 'Ниши с флажком должны опустеть — выложи из них всё. Что лежит в остальных, для этой цели неважно.', en: 'Flagged niches must end up empty — move everything out of them. Whatever sits elsewhere does not matter for this goal.' },
  lr_goods_sort_goalfree_example: { ru: 'Пример: 🚩 два флажка. Опустошил обе ниши — уровень пройден.', en: 'Example: 🚩 two flags. Empty both niches and the level is done.' },
  lr_goods_sort_covered_title: { ru: 'Накрытый товар', en: 'Covered good' },
  lr_goods_sort_covered_rule: { ru: 'Тёмный силуэт — товар, который не видно. Он всегда лежит НЕ первым: сними тот, что перед ним, и узнаешь, что это.', en: 'A dark silhouette is a good you cannot see yet. It is never the front one: take the item in front of it and you will find out what it is.' },
  lr_goods_sort_covered_example: { ru: 'Пример: за колой чёрный силуэт. Убрал колу — стало видно кефир.', en: 'Example: a black shape behind the cola. Move the cola and kefir appears.' },
  lr_goods_sort_movelimit_title: { ru: 'Лимит ходов', en: 'Move limit' },
  lr_goods_sort_movelimit_rule: { ru: 'Теперь на уровень даётся ограниченное число перестановок — трать ходы с умом. Превысил лимит — уровень заново. Счётчик ходов в шапке: сделано/лимит.', en: 'Each level now allows a limited number of moves — spend them wisely. Exceed the limit and the level restarts. The header counter shows used/limit.' },
  lr_goods_sort_movelimit_example: { ru: 'Пример: ⇄ 12/18 — сделано 12 ходов из 18. С каждым уровнем лимит жмёт сильнее.', en: 'Example: ⇄ 12/18 — 12 of 18 moves used. The limit tightens every level.' },
  lr_goods_sort_mixedcap_title: { ru: 'Ниши разной вместимости', en: 'Niches of different sizes' },
  lr_goods_sort_mixedcap_rule: { ru: 'Теперь ниши вмещают по-разному: в одну влезет два товара, в другую — четыре, в остальные по три. Насечки под нишей показывают, сколько в неё поместится и сколько уже занято. Смотри на них ДО хода: узкая ниша кончится раньше, чем кажется.', en: 'Niches no longer hold the same amount: one takes two goods, another four, the rest three. The notches under a niche show how many fit and how many are taken. Check them BEFORE you move — a narrow niche fills up sooner than it looks.' },
  lr_goods_sort_mixedcap_example: { ru: 'Пример: под нишей две насечки — места всего на два товара. Третий туда не встанет, даже если он такой же.', en: 'Example: two notches under a niche means room for two goods only. A third will not go in, even if it matches.' },
  lr_goods_sort_singlecap_title: { ru: 'Ниша на один товар', en: 'A niche for one good' },
  lr_goods_sort_singlecap_rule: { ru: 'Под некоторыми нишами одна насечка — в такую влезает РОВНО ОДИН товар. Положил, и место кончилось: снять оттуда можно только этот же товар, никого к нему не подставишь. Это не маленькая полка, а замок: думай на ход вперёд, что туда класть.', en: 'Some niches have a single notch — exactly ONE good fits there. Put something in and the space is gone: only that same good can come back out, and nothing can join it. This is not a small shelf but a lock: think a move ahead about what goes in.' },
  lr_goods_sort_singlecap_example: { ru: 'Пример: под нишей одна насечка. Поставил туда колу — ниша занята до тех пор, пока ты колу не заберёшь.', en: 'Example: one notch under a niche. Put the cola there and the niche is taken until you take the cola back.' },
  lr_goods_sort_locked_title: { ru: 'Замок по ходам', en: 'Timed lock' },
  lr_goods_sort_locked_rule: { ru: 'Ниша с часами откроется сама через столько ходов, сколько показывает счётчик. Ждать не обязательно — просто считай её занятой, пока идёт отсчёт.', en: 'A niche with a clock opens by itself after as many moves as the counter shows. No need to wait for it — just treat it as taken while it counts down.' },
  lr_goods_sort_locked_example: { ru: 'Пример: ⏱ 5 — откроется через пять твоих ходов. Каждый ход счётчик убывает.', en: 'Example: ⏱ 5 — opens in five of your moves. Every move takes one off.' },
  ballSort: { ru: 'Сортировка шариков', en: 'Ball Sort' },
  ballSortDesc: { ru: 'Разложить шарики по трубкам: один цвет — одна трубка', en: 'Sort balls into tubes: one colour per tube' },
  nutSort: { ru: 'Сортировка гаек', en: 'Nut Sort' },
  nutSortDesc: { ru: 'Разложить гайки по стержням: один цвет — один стержень', en: 'Sort nuts onto bolts: one colour per bolt' },
  lr_water_sort_hidden_title: { ru: 'Скрытый слой', en: 'Hidden layer' },
  lr_water_sort_hidden_rule: { ru: 'Один слой в пробирке закрыт знаком вопроса — цвет там есть, но неизвестен. Он открывается сам, когда над ним ничего не останется. Минимума ходов у такого уровня нет: разведка стоит ходов, и счёт ими не меряется. Лей, узнавай и перестраивай план — отмена бесплатна.', en: 'One layer in a tube is covered by a question mark — there is a colour there, but you cannot see it. It opens by itself once nothing remains above it. Such a level has no move minimum: scouting costs moves, and the count is not judged by them. Pour, find out, replan — undo is free.' },
  lr_water_sort_hidden_example: { ru: 'Пример: под синим стоит «?». Перелил синий — открылось: там был жёлтый.', en: 'Example: a “?” sits under the blue. Pour the blue away and it opens: yellow was hiding there.' },
  /* Лимит ходов переливалки (L14+, = ХОДЫ_С). Ключи мои новые. */
  lr_water_sort_movelimit_title: { ru: 'Ходы теперь считаются', en: 'Moves are counted now' },
  lr_water_sort_movelimit_rule: { ru: 'С этого уровня у партии есть предел ходов — он показан сверху. Считается не «сколько получится», а с запасом: примерно четверть ходов сверх безошибочной игры остаётся на передумки. Отмена ход НЕ возвращает: передумал — значит потратил. Под скрытым слоем предела нет, там разведка стоит ходов и мерить их нечем.', en: 'From this level the round has a move limit — it is shown at the top. It is not «as many as it takes»: it leaves roughly a quarter of the moves above flawless play for changing your mind. Undo does NOT give a move back: you changed your mind, you spent it. On hidden-layer levels there is no limit — scouting costs moves and there is nothing to measure them against.' },
  lr_water_sort_movelimit_example: { ru: 'Пример: предел 40, потрачено 38 — два хода на то, чтобы доразобрать. Не хватило — уровень начинается заново, доска та же.', en: 'Example: the limit is 40 and you have spent 38 — two moves left to finish. Not enough means the level restarts with the same board.' },
  lr_water_sort_short_title: { ru: 'Низкий сосуд', en: 'Short vessel' },
  lr_water_sort_short_rule: { ru: 'Один сосуд ниже остальных — порций в него влезает меньше. Он полноправный: собранный в нём цвет засчитывается, как и везде. Но цвет из пяти порций в сосуд на четыре целиком не убрать — его придётся вести в другой или разделить и собрать потом.', en: 'One vessel is lower than the rest — it holds fewer portions. It still counts as a full home: a colour completed there is finished like anywhere else. But a colour of five portions will not fit into a vessel of four — take it elsewhere, or split it and gather it later.' },
  lr_water_sort_short_example: { ru: 'Пример: сосуд на три порции. Красного пять — значит домом ему этот сосуд не станет.', en: 'Example: a vessel holding three. Red has five portions, so this vessel cannot be its home.' },
  lr_water_sort_stones_title: { ru: 'Камни на дне', en: 'Stones at the bottom' },
  lr_water_sort_stones_rule: { ru: 'В одном сосуде дно занято камнями — сдвинуть их нельзя. Наливать в него можно, и в этом весь его смысл: это временное хранилище. Но домом цвета он не станет никогда, и партия сходится только тогда, когда он снова пуст.', en: 'One vessel has stones on its floor — they cannot be moved. You may pour into it, and that is exactly its purpose: temporary storage. But it will never become a colour’s home, and the level only comes together once it is empty again.' },
  lr_water_sort_stones_example: { ru: 'Пример: слил туда синий, чтобы добраться до жёлтого. Прежде чем закончить, синий придётся забрать обратно.', en: 'Example: you park blue there to reach the yellow underneath. Before you finish, that blue has to come back out.' },
  lr_water_sort_strict_title: { ru: "Строгий налив", en: "One pour at a time" },
  lr_water_sort_strict_rule: { ru: "Теперь за ход переливается ОДНА порция, а не весь верхний столбик сразу. Три синие уйдут тремя ходами — и каждую можно отправить в свой сосуд. Планировать приходится дальше вперёд: разделить столбик стало можно, а значит иногда и нужно.", en: "A move now pours ONE portion, not the whole top run at once. Three blues take three moves — and each can go to a different vessel. You have to plan further ahead: splitting a run is now possible, so sometimes it is necessary." },
  lr_water_sort_strict_example: { ru: "Пример: сверху три красные. Раньше они уезжали вместе; теперь две можно долить к красным, а третью отложить в буфер.", en: "Example: three reds on top. They used to leave together; now two can top up the reds and the third can wait in the buffer." },
  lr_water_sort_sealed_title: { ru: 'Запечатанный сосуд', en: 'Sealed vessel' },
  lr_water_sort_sealed_rule: { ru: 'Один сосуд закрыт замком: он не берёт и не отдаёт, пока не соберёшь нужное число цветов. Замок снимается сам — считаются собранные ЦВЕТА, а не ходы. До этого придётся обходиться остальными сосудами.', en: 'One vessel is locked: it neither takes nor gives until you have completed enough colours. The lock lifts by itself — it counts finished COLOURS, not moves. Until then you have to manage with the rest.' },
  lr_water_sort_sealed_example: { ru: 'Пример: замок снимется, когда будет собран первый цвет. Значит первый цвет надо дожать без этого сосуда.', en: 'Example: the lock lifts once the first colour is done. So the first colour must be finished without this vessel.' },
  lr_nut_sort_movelimit_title: { ru: "Предел ходов у гаек", en: "A move limit for the nuts" },
  lr_nut_sort_movelimit_rule: { ru: "С этого уровня у партии есть предел ходов — он показан сверху. Он с запасом: примерно четверть ходов сверх безошибочной игры остаётся на передумки. Отмена ход НЕ возвращает: передумал — значит потратил. На уровнях со скрытыми гайками предела нет — там разведка стоит ходов.", en: "From this level the round has a move limit, shown at the top. It has slack: roughly a quarter of the moves above flawless play is left for changing your mind. Undo does NOT give a move back: change your mind and you have spent it. Levels with hidden nuts have no limit — scouting costs moves there." },
  lr_nut_sort_movelimit_example: { ru: "Пример: предел 40, потрачено 38 — два хода, чтобы докрутить. Не хватило — уровень начинается заново, стержни те же.", en: "Example: the limit is 40 and you have used 38 — two moves left to finish screwing. Not enough means the level restarts with the same bolts." },
  lr_nut_sort_hidden_title: { ru: "Скрытая гайка", en: "A hidden nut" },
  lr_nut_sort_hidden_rule: { ru: "Одна гайка на стержне закрыта знаком вопроса — цвет у неё есть, но неизвестен. Она открывается сама, когда над ней ничего не останется. Минимума ходов у такого уровня нет: разведка стоит ходов. Перекручивай, узнавай и перестраивай план — отмена бесплатна.", en: "One nut on a bolt is covered by a question mark — it has a colour, but you cannot see it. It opens by itself once nothing is left above it. Such a level has no move minimum: scouting costs moves. Screw across, find out and replan — undo is free." },
  lr_nut_sort_hidden_example: { ru: "Пример: под синей гайкой «?». Перекрутил синюю — открылось: там была жёлтая.", en: "Example: a “?” sits under the blue nut. Screw the blue one away and it opens: a yellow nut was hiding there." },
  lr_nut_sort_short_title: { ru: "Короткий стержень", en: "A short bolt" },
  lr_nut_sort_short_rule: { ru: "Один стержень короче остальных — гаек на него помещается меньше. Он полноправный: собранный на нём цвет засчитывается, как и везде. Но цвет из пяти гаек на стержень на четыре целиком не накрутить — его придётся вести на другой или разделить и собрать потом.", en: "One bolt is shorter than the rest — it holds fewer nuts. It still counts as a full home: a colour completed there is finished like anywhere else. But a colour of five nuts will not fit on a bolt for four — take it elsewhere, or split it and gather it later." },
  lr_nut_sort_short_example: { ru: "Пример: стержень на три гайки. Красных пять — значит домом для красных этот стержень не станет.", en: "Example: a bolt that holds three nuts. There are five red ones, so this bolt cannot be their home." },
  lr_nut_sort_stones_title: { ru: "Втулка внизу", en: "A sleeve at the bottom" },
  lr_nut_sort_stones_rule: { ru: "На одном стержне внизу сидит втулка — снять её нельзя. Накручивать на этот стержень можно, и в этом весь его смысл: это временное хранилище. Но домом цвета он не станет никогда, и уровень сходится только тогда, когда он снова пуст.", en: "One bolt has a sleeve stuck at its base — it cannot be removed. You may screw nuts onto it, and that is its whole purpose: temporary storage. But it will never become a colour’s home, and the level only comes together once it is empty again." },
  lr_nut_sort_stones_example: { ru: "Пример: перекрутил туда синие, чтобы добраться до жёлтых. Прежде чем закончить, синие придётся снять обратно.", en: "Example: you park the blue nuts there to reach the yellow ones below. Before you finish, those blue nuts have to come back off." },
  lr_nut_sort_sealed_title: { ru: "Запертый стержень", en: "A locked bolt" },
  lr_nut_sort_sealed_rule: { ru: "Один стержень закрыт замком: гайки на него не накрутить и не снять, пока не соберёшь нужное число цветов. Замок снимается сам — считаются собранные ЦВЕТА, а не ходы. До этого придётся обходиться остальными стержнями.", en: "One bolt is locked: nuts can neither go on nor come off until you have completed enough colours. The lock lifts by itself — it counts finished COLOURS, not moves. Until then you have to manage with the other bolts." },
  lr_nut_sort_sealed_example: { ru: "Пример: замок снимется, когда будет собран первый цвет. Значит первый цвет надо докрутить без этого стержня.", en: "Example: the lock lifts once the first colour is done. So the first colour must be finished without this bolt." },
  lr_ball_sort_movelimit_title: { ru: "Предел ходов у шариков", en: "A move limit for the balls" },
  lr_ball_sort_movelimit_rule: { ru: "С этого уровня у партии есть предел ходов — он показан сверху. Он с запасом: примерно четверть ходов сверх безошибочной игры остаётся на передумки. Отмена ход НЕ возвращает: передумал — значит потратил. На уровнях со скрытыми шариками предела нет — там разведка стоит ходов.", en: "From this level the round has a move limit, shown at the top. It has slack: roughly a quarter of the moves above flawless play is left for changing your mind. Undo does NOT give a move back: change your mind and you have spent it. Levels with hidden balls have no limit — scouting costs moves there." },
  lr_ball_sort_movelimit_example: { ru: "Пример: предел 40, потрачено 38 — два хода, чтобы докатить. Не хватило — уровень начинается заново, трубки те же.", en: "Example: the limit is 40 and you have used 38 — two moves left to roll the rest home. Not enough means the level restarts with the same tubes." },
  lr_ball_sort_hidden_title: { ru: "Скрытый шарик", en: "A hidden ball" },
  lr_ball_sort_hidden_rule: { ru: "Один шарик в трубке закрыт знаком вопроса — цвет у него есть, но неизвестен. Он открывается сам, когда над ним ничего не останется. Минимума ходов у такого уровня нет: разведка стоит ходов. Перекатывай, узнавай и перестраивай план — отмена бесплатна.", en: "One ball in a tube is covered by a question mark — it has a colour, but you cannot see it. It opens by itself once nothing is left above it. Such a level has no move minimum: scouting costs moves. Roll, find out and replan — undo is free." },
  lr_ball_sort_hidden_example: { ru: "Пример: под синим шариком «?». Перекатил синий — открылось: там был жёлтый.", en: "Example: a “?” sits under the blue ball. Roll the blue one away and it opens: a yellow ball was hiding there." },
  lr_ball_sort_short_title: { ru: "Низкая трубка", en: "A short tube" },
  lr_ball_sort_short_rule: { ru: "Одна трубка ниже остальных — шариков в неё помещается меньше. Она полноправная: собранный в ней цвет засчитывается, как и везде. Но цвет из пяти шариков в трубку на четыре целиком не убрать — его придётся вести в другую или разделить и собрать потом.", en: "One tube is shorter than the rest — it holds fewer balls. It still counts as a full home: a colour completed there is finished like anywhere else. But a colour of five balls will not fit into a tube for four — take it elsewhere, or split it and gather it later." },
  lr_ball_sort_short_example: { ru: "Пример: трубка на три шарика. Красных пять — значит домом для красных эта трубка не станет.", en: "Example: a tube that holds three balls. There are five red ones, so this tube cannot be their home." },
  lr_ball_sort_stones_title: { ru: "Камни на дне трубки", en: "Stones in the tube" },
  lr_ball_sort_stones_rule: { ru: "В одной трубке дно занято камнями — сдвинуть их нельзя. Закатывать в неё шарики можно, и в этом весь её смысл: это временное хранилище. Но домом цвета она не станет никогда, и уровень сходится только тогда, когда она снова пуста.", en: "One tube has stones on its floor — they cannot be moved. You may roll balls into it, and that is its whole purpose: temporary storage. But it will never become a colour’s home, and the level only comes together once it is empty again." },
  lr_ball_sort_stones_example: { ru: "Пример: закатил туда синие, чтобы добраться до жёлтых. Прежде чем закончить, синие придётся выкатить обратно.", en: "Example: you park the blue balls there to reach the yellow ones below. Before you finish, those blue balls have to roll back out." },
  lr_ball_sort_sealed_title: { ru: "Запертая трубка", en: "A locked tube" },
  lr_ball_sort_sealed_rule: { ru: "Одна трубка закрыта замком: шарики в неё не закатить и не выкатить, пока не соберёшь нужное число цветов. Замок снимается сам — считаются собранные ЦВЕТА, а не ходы. До этого придётся обходиться остальными трубками.", en: "One tube is locked: balls can neither roll in nor roll out until you have completed enough colours. The lock lifts by itself — it counts finished COLOURS, not moves. Until then you have to manage with the other tubes." },
  lr_ball_sort_sealed_example: { ru: "Пример: замок снимется, когда будет собран первый цвет. Значит первый цвет надо докатить без этой трубки.", en: "Example: the lock lifts once the first colour is done. So the first colour must be finished without this tube." },
  lr_goods_sort_hidden_title: { ru: 'Скрытая информация', en: 'Hidden information' },
  lr_goods_sort_hidden_rule: { ru: 'Что в глубине ниши — не видно: там стоит «?». Товар открывается, когда перед ним никого не останется. Минимума ходов у такого уровня нет, счёт ходов ни с чем не сравнивается — вскрывай, узнавай и перестраивай план.', en: 'What sits deep in a niche is unknown — it shows as “?”. A good opens up once nothing stands in front of it. No move minimum exists here, so the move count is not judged — uncover, learn, replan.' },
  lr_goods_sort_hidden_example: { ru: 'Пример: в нише «?» и кола. Убрал колу — «?» открылся: там кефир.', en: 'Example: a niche holds “?” and a cola. Move the cola and the “?” opens: it was kefir.' },
  lr_goods_sort_joker_title: { ru: 'Ниша-джокер', en: 'The wildcard niche' },
  lr_goods_sort_joker_rule: { ru: 'Одна ниша помечена звездой: в неё можно класть любой товар, даже когда на уровне действует строгая укладка. Места она не добавляет — вмещает столько же, сколько остальные; она снимает не тесноту, а запрет. Держи её пустой, пока не упрёшься: это единственный ход в сторону.', en: 'One niche is marked with a star: any good may go into it, even while strict stacking is in force. It adds no room — it holds as much as the others; what it lifts is the ban, not the crowding. Keep it empty until you are stuck: it is your only sideways move.' },
  lr_goods_sort_joker_example: { ru: 'Пример: ★ пустая, наверху лежит кола, а колы больше нет нигде. Убери её в джокер — освободишь нишу под тройку кефира.', en: 'Example: ★ is empty, a cola sits on top and no other cola is left. Park it in the wildcard and you free the niche for a triple of kefir.' },
  lr_goods_sort_moving_title: { ru: 'Полка едет', en: 'The shelf rolls' },
  lr_goods_sort_moving_rule: { ru: 'После каждого хода полка со стрелкой сдвигается на одну нишу вправо, а крайняя переезжает в начало. Ниши под замком и другой вместимости стоят на месте. Клади товар туда, откуда он приедет к своим.', en: 'After every move the shelf with the arrow shifts one niche to the right, and the last one comes round to the front. Locked niches and niches of another size stay put. Place a good where it will ride to its match.' },
  lr_goods_sort_moving_example: { ru: 'Пример: йогурт положен в первую нишу такой полки — после хода он уже во второй.', en: 'Example: you put a yogurt in the first niche of that shelf — after the move it is already in the second.' },
  lr_goods_sort_sticky_title: { ru: 'Липкий товар', en: 'Sticky good' },
  lr_goods_sort_sticky_rule: { ru: 'Товар с кнопкой приклеен к полке: взять его нельзя. Освободи место в его нише и принеси к нему два таких же.', en: 'A good with a pin is glued to the shelf and cannot be picked up. Clear room in its niche and bring two more of the same.' },
  lr_goods_sort_sticky_example: { ru: 'Пример: приклеено яблоко — собрать яблоки получится только в его нише.', en: 'Example: the apple is glued — apples can only be gathered in its niche.' },
  /* Витрина выше экрана (L46+, = SCROLL_FROM). Ключи мои, чужих строк не трогаю. */
  lr_goods_sort_showcase_title: { ru: 'Витрина выше экрана', en: 'The shelf runs taller than the screen' },
  lr_goods_sort_showcase_rule: { ru: 'С этого уровня шкаф не влезает в экран целиком — его можно прокручивать вверх и вниз. Товар при этом НЕ мельчает: вместо того чтобы ужиматься, витрина растёт вниз. Справа появляется полоска-карта: точка на нишу, светлые — свободные, а рамка показывает, какая часть витрины сейчас перед глазами.', en: 'From this level the cabinet no longer fits on one screen — you can scroll it up and down. The goods do NOT get smaller: instead of shrinking, the shelf grows downwards. A map strip appears on the right: one dot per niche, light dots are free, and the frame shows which part of the shelf you are looking at.' },
  lr_goods_sort_showcase_example: { ru: 'Пример: свободной ниши не видно — взгляни на карту справа: светлая точка ниже, значит прокрути витрину вниз.', en: 'Example: you cannot see a free niche — check the map on the right: a light dot sits lower, so scroll the shelf down.' },
  /* Схлопывание полки (L56+, = COLLAPSE_FROM). Ключи мои новые. */
  lr_goods_sort_collapse_title: { ru: 'Собранная полка уезжает', en: 'A finished shelf leaves' },
  lr_goods_sort_collapse_rule: { ru: 'Сложил тройку в нише на три — полка закрывается и уходит со шкафа. Всё, что было над ней в этом столбце, оседает вниз, а сверху приходит новая полка из очереди. Очередь конечная: сколько полок в ней, столько и придёт, и всё, что в них лежит, посчитано в задаче с самого начала. Ниша на четыре не закрывается — там тройка складывается рядом с четвёртым товаром, и он никуда не денется.', en: 'Complete a triple in a three-slot niche and the shelf closes and leaves the cabinet. Everything above it in that column settles down, and a new shelf arrives from the queue at the top. The queue is finite: as many shelves as it holds will arrive, and everything on them was counted into the task from the start. A four-slot niche does not close — there the triple forms next to a fourth item, and that item is not going anywhere.' },
  lr_goods_sort_collapse_example: { ru: 'Пример: наметил отнести колу в нишу над собранной — полка уехала, и то, что было выше, встало на её место. Товар не пропал, поменялся адрес.', en: 'Example: you lined up a cola for the niche above the finished one — the shelf left and what stood higher took its place. Nothing vanished; the address changed.' },
  /* Задние ряды (L52+, = BACK_FROM). Ключи мои новые. */
  lr_goods_sort_backrow_title: { ru: 'За полкой стоит второй ряд', en: 'A second row stands behind' },
  lr_goods_sort_backrow_rule: { ru: 'У некоторых ниш есть задний ряд: товары, которых на доске ещё нет. Ниша выглядит короче, чем она есть, и второй ряд не занимает места, пока не выйдет вперёд. Разобрал передний ряд до конца — задний сам встаёт на его место. Всё, что там стоит, посчитано в задаче с самого начала: лишнего не появится.', en: 'Some niches have a back row: goods that are not on the board yet. The niche looks shorter than it is, and the back row takes no space until it comes forward. Clear the front row completely and the back one steps into its place. Everything there was counted into the task from the start — nothing extra appears.' },
  lr_goods_sort_backrow_example: { ru: 'Пример: ниша выглядела пустой после последнего товара — а из-за спины вышли ещё три. Они были там всё время, просто их не было видно.', en: 'Example: the niche looked empty after the last item — and three more stepped out from behind. They were there all along, just out of sight.' },
  /** Название игры «Пицца» — та же механика, другая шкурка. */
  pizzaSort: { ru: "Пицца", en: "Pizza" },
  cakeSort: { ru: 'Торты', en: 'Cake Sort' },
  cakeSortDesc: { ru: 'Собирайте круг из шести одинаковых кусков', en: 'Gather a circle of six matching slices' },
  tolWonPreset: { ru: 'Партия взята: лишних ходов {e} из {r}', en: 'Round cleared: {e} extra moves out of {r}' },
  puzzleOutOfMoves: { ru: 'Не уложился в ходы: потрачено {m} из {n}. Тут важно не залить поле, а залить его за отведённые ходы.', en: 'Out of moves: {m} used of {n}. The aim is not just to flood the board, but to flood it within the move budget.' },
  cakeSortSlice: { ru: 'Кусок', en: 'Slice' },
  cakePlace: { ru: 'Расстановка', en: 'Plate Placement' },
  cakePlaceDesc: { ru: 'Ставь тарелки рядом — одинаковые куски съедутся', en: 'Place plates side by side and matching slices gather' },
  cakePlaceIntroDesc: { ru: 'Поставь тарелку из руки на свободное место стола: перетащи её или нажми на тарелку, потом на клетку. Одинаковые куски соседних тарелок сами съезжаются на ту, где их больше. Шесть одинаковых — торт готов, место свободно. Собери нужное число тортов, пока стол не заполнился и тарелки не кончились.', en: 'Put a plate from your hand on a free spot: drag it, or tap the plate and then the spot. Matching slices on neighbouring plates move by themselves to the plate that has more of them. Six alike make a cake and free the spot. Make enough cakes before the table fills up or the plates run out.' },
  teachCakePlacePut: { ru: 'Поставь тарелку из руки на свободное место стола: перетащи её или нажми на тарелку, потом на клетку.', en: 'Put a plate from your hand on a free spot: drag it, or tap the plate and then the spot.' },
  teachCakePlaceGather: { ru: 'Одинаковые куски соседних тарелок сами съезжаются на ту, где их больше.', en: 'Matching slices on neighbouring plates move by themselves to the plate that has more of them.' },
  teachCakePlaceSix: { ru: 'Шесть одинаковых — торт готов, место свободно.', en: 'Six alike make a cake and free the spot.' },
  teachCakePlaceGoal: { ru: 'Собери нужное число тортов, пока стол не заполнился и тарелки не кончились.', en: 'Make enough cakes before the table fills up or the plates run out.' },
  cakePlaceGoal: { ru: 'Торты', en: 'Cakes' },
  cakePlaceLeft: { ru: 'Тарелки', en: 'Plates' },
  cakePlaceFull: { ru: 'Ставить некуда', en: 'No room left' },
  cakeSortPickSlice: { ru: 'Выбери кусок, который переложить', en: 'Pick the slice to move' },
  // Текст дословно тот же, что у тортов: правило игры одно, разная только еда.
  pizzaSortDesc: { ru: 'Собирайте круг из шести одинаковых кусков', en: 'Gather a circle of six matching slices' },
  // MindLab в «Сортировках» (решение Дениса 30.09.2026): «Очередь зверей» и «Цвета и формы» — только нативные экраны.
  animalQueue: { ru: 'Очередь зверей', en: 'Animal Queue' },
  animalQueueDesc: { ru: 'Поставь зверей в очередь по подсказкам, начиная от двери 🚪. 🦁 ➜ 🦊 — лев стоит где-то раньше лисы; 🦁 🔗 🦊 — лиса стоит сразу за львом', en: 'Line the animals up by the clues, starting from the door 🚪. 🦁 ➜ 🦊: the lion is somewhere ahead of the fox; 🦁 🔗 🦊: the fox is right behind the lion' },
  kidsSort: { ru: 'Цвета и формы', en: 'Colours and Shapes' },
  kidsSortDesc: { ru: 'Клади карточку в подходящую коробку. Сначала — по цвету; потом правило сменится без предупреждения — угадай новое по ✓ и ✗', en: 'Put each card in the matching box. First by colour; then the rule changes without warning — find the new one from ✓ and ✗' },
  // «Косынка» (19.12.2026) — карточный пасьянс в «Сортировке», только нативный экран.
  cardSolitaire: { ru: 'Косынка', en: 'Klondike Solitaire' },
  cardSolitaireDesc: { ru: 'Разложи колоду по мастям от туза до короля. В столбцах — по убыванию, чередуя красные и чёрные. Нажми на карту — она сама встанет, куда можно', en: 'Build each suit from ace to king. In the columns go down, alternating red and black. Tap a card and it moves wherever it fits' },
  cardSolitaireHome: { ru: 'В домах', en: 'Home' },
  cardSolitaireTeachDraw: { ru: 'Ходов на столе нет — открой карту из колоды', en: 'No moves on the table — turn a card from the deck' },
  cardSolitaireTeachHome: { ru: '{c} — в дом: дома собираются по масти, от туза к королю', en: '{c} goes home: each home builds one suit, ace up to king' },
  cardSolitaireTeachColumn: { ru: '{c} — на {t}: в столбце карта на одну младше и другого цвета', en: '{c} onto {t}: in a column each card is one lower and the other colour' },
  cardSolitaireTeachKing: { ru: '{c} — в пустой столбец: туда встаёт только король', en: '{c} into the empty column: only a king can start one' },
  cardSolitaireTeachEnd: { ru: 'Дальше — сам. Цель: все 52 карты в домах. Застрял — отмени ход или возьми подсказку', en: 'Your turn now. Goal: all 52 cards home. Stuck? Undo a move or take a hint' },
  kidsSortCards: { ru: 'Карточки', en: 'Cards' },
  kidsSortPersev: { ru: 'По старому правилу', en: 'By the old rule' },
  teachQueueFirst: { ru: 'Первым встаёт тот, на кого не указывает ни одна стрелка: раньше него никто стоять не должен.', en: 'First in the queue is the animal no arrow points to: nobody has to be ahead of it.' },
  teachQueueNext: { ru: 'Дальше — зверь, чьи подсказки выполнены: все, кто должен стоять раньше него, уже в очереди.', en: 'Next comes an animal whose clues are all met: everyone who must be ahead of it is already in the queue.' },
  teachKidsSortRule: { ru: 'Сначала клади по цвету: красную карточку — к красному кругу, синюю — к синему квадрату. Форма пока не важна.', en: 'First sort by colour: a red card goes to the red circle, a blue one to the blue square. Shape does not matter yet.' },
  teachKidsSortSwitch: { ru: 'Правило может смениться без предупреждения. Признак — ✗ там, где такая же карточка только что была верной.', en: 'The rule can change without warning. The sign: a ✗ where the same kind of card was right a moment ago.' },
  teachKidsSortShape: { ru: 'Тогда попробуй другой признак — форму: круг к кругу, квадрат к квадрату. Пошли ✓ — правило найдено, держись его.', en: 'Then try sorting by shape: circle to circle, square to square. When the ✓ come back, you have found the rule — stick to it.' },
  // «Сортировки» на Flutter: подписи семи нативных экранов (задача 48ca6466, 02.10.2026; EN основной).
  a11yNiche: { ru: 'Ниша', en: 'Niche' },
  sortRefuseEmpty: { ru: 'Тут пусто — брать нечего', en: 'Nothing to take here' },
  sortRefuseNo: { ru: 'Так нельзя', en: 'That move isn’t allowed' },
  hud_sorted: { ru: 'Собрано', en: 'Sorted' },
  waterSortHiddenHint: { ru: 'Скрытый слой: «?» узнаётся ходом', en: 'Hidden layer: a “?” is revealed by a move' },
  sortGoalOneColour: { ru: 'Собери цвет в один сосуд', en: 'Gather each colour into one vessel' },
  levelWonNext: { ru: 'Уровень взят · {s}★ — дальше', en: 'Level cleared · {s}★ — next' },
  outOfMovesRetry: { ru: 'Ходы кончились — ещё раз', en: 'Out of moves — try again' },
  a11yVessel: { ru: 'Сосуд', en: 'Vessel' },
  a11yNicheRoom: { ru: 'пусто, место {c}', en: 'empty, room for {c}' },
  a11yNicheGoods: { ru: 'товаров {n} из {c}', en: '{n} of {c} goods' },
  nextLevelBtn: { ru: 'Дальше — уровень {n}', en: 'Next — level {n}' },
  tolFailedPreset: { ru: 'Лишних ходов {e} при пороге {r} — партия не взята', en: '{e} extra moves with a limit of {r} — round not cleared' },
  a11yPegRoom: { ru: 'мест {c}', en: 'room for {c}' },
  hanoiWonMin: { ru: 'Собрано за минимум: {m} ходов · {s}★', en: 'Solved in the minimum: {m} moves · {s}★' },
  hanoiWon: { ru: 'Собрано за {m} ходов (минимум {min}) · {s}★', en: 'Solved in {m} moves (minimum {min}) · {s}★' },
  a11yHanoiPeg: { ru: 'дисков {n}, верхний {t}', en: '{n} discs, top {t}' },
  hud_slices: { ru: 'Кусков', en: 'Slices' },
  hud_queue: { ru: 'Очередь', en: 'Queue' },
  noMovesRestart: { ru: 'Ходов нет — начать заново', en: 'No moves left — start over' },
  noMovesUndo: { ru: 'Ходов нет — отменить ход', en: 'No moves left — undo a move' },
  goalShortPick: { ru: 'Убрать названные', en: 'Clear the named goods' },
  goalShortFree: { ru: 'Освободить ниши', en: 'Free the niches' },
  goalShortMoves: { ru: 'Уложиться в ходы', en: 'Stay within the moves' },
  goalShortAll: { ru: 'Убрать всё', en: 'Clear everything' },
  // MindLab «Сортировок»: доработка 02.10.2026 (задача e95b7e2f) — пять видов подсказок у «Очереди», смены правила у «Цветов и форм».
  teachQueueDoor: { ru: '🚪 — голова очереди: зверь у двери стоит первым.', en: '🚪 marks the front of the queue: the animal at the door stands first.' },
  teachQueueGlued: { ru: '🔗: этот зверь встаёт сразу за тем, кто только что занял место.', en: '🔗: this animal stands right behind the one that has just taken its place.' },
  teachQueueThink: { ru: 'Этому месту по его подсказкам подходят несколько зверей. Примерь каждого в уме: неверный упрётся в подсказку дальше по очереди.', en: 'Several animals fit this spot by its clues. Try each in your head: the wrong one runs into a clue further down the queue.' },
  teachKidsSortAgain: { ru: 'Правило меняется не один раз: после череды ✓ новый ✗ значит — снова смена. Назад к цвету, потом опять к форме.', en: 'The rule changes more than once: after a run of ✓, a new ✗ means it has switched again. Back to colour, then to shape again.' },
  aqDoor: { ru: 'Голова очереди', en: 'Front of the queue' },
  aqClueFirst: { ru: '{a} стоит первым, у двери', en: '{a} stands first, at the door' },
  aqClueLast: { ru: '{a} стоит последним', en: '{a} stands last' },
  aqClueNext: { ru: '{b} стоит сразу за {a}', en: '{b} stands right behind {a}' },
  aqClueBefore: { ru: '{a} стоит где-то раньше {b}', en: '{a} stands somewhere ahead of {b}' },
  aqClueApart: { ru: '{a} и {b} не стоят рядом', en: '{a} and {b} do not stand side by side' },
  lr_animal_queue_glued_title: { ru: 'Дверь и сцепка', en: 'The door and the link' },
  lr_animal_queue_glued_rule: { ru: 'Очередь начинается у двери 🚪. Подсказка 🚪 🦁 значит: лев стоит первым. 🦁 🔗 🦊 — лиса стоит сразу за львом, между ними никого. 🦁 ➜ 🦊 — только то, что лев где-то раньше.', en: 'The queue starts at the door 🚪. The clue 🚪 🦁 means the lion stands first. 🦁 🔗 🦊 means the fox stands right behind the lion, with nobody in between. 🦁 ➜ 🦊 means only that the lion is somewhere ahead.' },
  lr_animal_queue_glued_example: { ru: 'Пример: 🚪 🦉 и 🦉 🔗 🐻 — сова первая, медведь второй.', en: 'Example: 🚪 🦉 and 🦉 🔗 🐻: the owl is first, the bear second.' },
  lr_animal_queue_last_title: { ru: 'Последний в очереди', en: 'Last in the queue' },
  lr_animal_queue_last_rule: { ru: 'Новая подсказка: 🦊 🏁 значит, лиса стоит в самом конце очереди. До последнего места её не ставь.', en: 'A new clue: 🦊 🏁 means the fox stands at the very end of the queue. Do not place it before the last spot.' },
  lr_animal_queue_last_example: { ru: 'Пример: зверей четверо и 🐟 🏁 — рыба встаёт на четвёртое место.', en: 'Example: four animals and 🐟 🏁: the fish takes spot 4.' },
  lr_animal_queue_apart_title: { ru: 'Не рядом', en: 'Not side by side' },
  lr_animal_queue_apart_rule: { ru: 'Новая подсказка: 🦁 🚫 🐻 значит, лев и медведь не стоят рядом — между ними кто-то есть. Кто из них раньше, не сказано.', en: 'A new clue: 🦁 🚫 🐻 means the lion and the bear do not stand next to each other: someone stands between them. Which of them is ahead is not said.' },
  lr_animal_queue_apart_example: { ru: 'Пример: лев только что встал на второе место — медведю на третье нельзя.', en: 'Example: the lion has just taken spot 2, so the bear cannot take spot 3.' },
  lr_kids_sort_switches_title: { ru: 'Правило возвращается', en: 'The rule comes back' },
  lr_kids_sort_switches_rule: { ru: 'Теперь правило меняется не один раз: цвет, потом форма, потом снова цвет. Признак каждый раз один — ✗ там, где только что было верно.', en: 'From now on the rule changes more than once: colour, then shape, then colour again. Each time the only sign is a ✗ where you were right a moment ago.' },
  lr_kids_sort_switches_example: { ru: 'Пример: раскладываешь по форме — ✓ ✓ ✓, и вдруг ✗: возвращайся к цвету.', en: 'Example: you sort by shape and get ✓ ✓ ✓, then a ✗: go back to colour.' },
  // MindLab у координатора (задача f5034811, решение Дениса 30.09.2026): четыре игры только нативно.
  trafficJam: { ru: 'Освободи путь', en: 'Clear the Road' },
  trafficJamDesc: { ru: 'Двигай машины вдоль их оси и выведи красную машину к выезду справа. Сквозь другие машины проехать нельзя. Ход — проезд одной машины на любое число клеток; счётчик показывает «ходы / минимум».', en: 'Slide the cars along their own axis and get the red car to the exit on the right. Cars cannot pass through each other. One move is one car sliding any number of cells; the counter shows moves / minimum.' },
  trafficJamMoves: { ru: 'Ходы', en: 'Moves' },
  teachTrafficFirst: { ru: 'Посмотри, какие машины стоят между красной и выездом: их надо убрать. Для каждой спроси, что мешает уехать ей самой, — и распутывай цепочку с конца.', en: 'Look at the cars between the red car and the exit: they must go. For each, ask what stops it from moving — and untangle the chain from its far end.' },
  teachTrafficNext: { ru: 'Следующий ход освобождает клетку тому, кто держит выезд. Двигай машину ровно настолько, насколько нужно, и не закрывай дорогу другим.', en: 'The next move frees a cell for whoever blocks the exit. Move a car exactly as far as needed, without blocking the others.' },
  searchGroupMonsters: { ru: 'Монстры', en: 'Monsters' },
  monsterTraits: { ru: 'Найди признак', en: 'Find the Trait' },
  monsterTraitsDesc: { ru: 'Отметь всех монстров с названным признаком — цветом, формой тела или числом глаз — и нажми «Проверить». Засчитывается только точный набор: без пропущенных и без лишних.', en: 'Mark every monster with the named trait — colour, body shape or number of eyes — and press Check. Only the exact set counts: none missed, none extra.' },
  kidsFind: { ru: 'Найди другую', en: 'Find the Odd One' },
  kidsFindDesc: { ru: 'На поле одна фигура не как все — нажми её. Образца нет: другую находишь, сравнивая фигуры между собой. Сначала она отличается цветом, потом формой, потом размером; дальше остальные фигуры тоже пёстрые, а потом другая отличается только сочетанием цвета и формы. Пять полей на уровень, можно ошибиться один раз.', en: 'One shape on the board is not like the others — tap it. There is no sample: you find it by comparing the shapes with each other. First it differs in colour, then in shape, then in size; later the other shapes are mixed too, and then the odd one differs only by a combination of colour and shape. Five boards per level, one mistake is allowed.' },
  teachFindPopout: { ru: 'Не ищи по одной: окинь поле целиком. Если другая отличается цветом, она «выскакивает» сама — глаз находит её раньше, чем ты начнёшь перебирать.', en: 'Don’t search one by one: take in the whole board. If the odd one differs in colour, it pops out by itself — your eye finds it before you start checking.' },
  teachFindOneTrait: { ru: 'Пестрота мешает: выбери ОДИН признак — форму или размер — и сравнивай только по нему, остальное не читай. Другая — та, что не совпадает по этому признаку ни с кем.', en: 'The mix gets in the way: pick ONE trait — shape or size — and compare only by it, ignore the rest. The odd one is the one that matches nobody in that trait.' },
  teachFindConjunction: { ru: 'Помех два вида — назови их про себя («синие звёзды, жёлтые круги»). Другая — та, что не подходит ни под одно имя: у неё цвет одного вида и форма другого.', en: 'There are two kinds of distractors — name them silently (“blue stars, yellow circles”). The odd one fits neither name: it has the colour of one kind and the shape of the other.' },
  submarines: { ru: 'Морской бой', en: 'Sea Battle' },
  submarinesDesc: { ru: 'Потопи флот за ограниченное число выстрелов. Нажми на клетку: кружок — мимо, красный крест — попадание, силуэт — корабль потоплен. Корабли прямые, не пересекаются, но могут стоять вплотную. С каждым уровнем поле растёт, а запас выстрелов становится строже.', en: 'Sink the fleet before you run out of shots. Tap a cell to fire: a ring is a miss, a red cross is a hit, and a silhouette marks a sunk ship. Ships are straight and may touch without overlapping. As you level up, the board grows and the shot limit gets tighter.' },
  subShots: { ru: 'Выстрелы', en: 'Shots' },
  subFleet: { ru: 'Флот', en: 'Fleet' },
  subMiss: { ru: 'Промах', en: 'Miss' },
  subHit: { ru: 'Попадание', en: 'Hit' },
  subSunk: { ru: 'Потоплено', en: 'Sunk' },
  teachSubParity: { ru: 'Стреляй шахматкой — через клетку. Самый короткий корабль занимает две клетки, и шахматка его не пропустит: вдвое меньше выстрелов на поиск.', en: 'Fire in a checkerboard pattern — every other cell. The shortest ship covers two cells, so the checkerboard cannot miss it: half the shots for the search.' },
  teachSubFinish: { ru: 'Попал — добивай: сначала четыре соседа, а когда второе попадание покажет направление — только вдоль этой линии. Корабль прямой, в стороны от линии он не уходит.', en: 'Hit? Finish it: first the four neighbours, and once a second hit shows the direction — only along that line. A ship is straight and never turns off its line.' },
  teachSubHeat: { ru: 'Где больше всего способов поставить живой корабль — туда и стреляй. На рисунке так видит поле бот: чем краснее клетка, тем больше кораблей в ней может стоять.', en: 'Fire where a living ship can stand in the most ways. The picture shows the board as the bot sees it: the redder the cell, the more ships could be there.' },
  searchRunner: { ru: 'Поиск на ходу', en: 'Search on the Run' },
  searchRunnerDesc: { ru: 'Упражнения раздела на дороге. Над дорогой — вопрос станции: что идёт следующим по порядку, какая фигура нужна или за какой меткой ты следил. Въезжай в арку с ответом — тап по левой или правой половине дороги. Уровень взят, если найдено не меньше 70 % станций.', en: 'The section’s drills on the road. Above the road is the station’s question: what comes next in order, which shape you need, or which mark you tracked. Drive into the arch with the answer — tap the left or right half of the road. The level counts when you find at least 70% of the stations.' },
  teachRunnerGates: { ru: 'Смотри на ОБА показанных знака: по ним видно и направление — вверх или вниз, — и чередование «число — буква». Следующий продолжает именно эту пару, а не привычное «плюс один».', en: 'Look at BOTH shown signs: they tell the direction — up or down — and the number–letter alternation. The next one continues exactly that pair, not the habitual “plus one”.' },
  teachRunnerWindows: { ru: 'Не пересчитывай фигуры: держи в голове ОДНУ примету цели — форму, а если цель задана парой, форму И цвет — и пробегай окна взглядом по этой примете. Фигура с красной точкой — приманка.', en: 'Don’t count the shapes: keep ONE feature of the target in mind — the shape, or the shape AND the colour when the target is a pair — and sweep the windows for that feature. A shape with a red dot is a decoy.' },
  mtFind: { ru: 'Отметь всех, у кого:', en: 'Mark everyone with:' },
  mtColorRed: { ru: 'красный цвет', en: 'red colour' },
  mtColorBlue: { ru: 'синий цвет', en: 'blue colour' },
  mtColorYellow: { ru: 'жёлтый цвет', en: 'yellow colour' },
  mtBodyRound: { ru: 'круглое тело', en: 'a round body' },
  mtBodySquare: { ru: 'квадратное тело', en: 'a square body' },
  mtBodySpiky: { ru: 'колючее тело', en: 'a spiky body' },
  mtEyes1: { ru: 'один глаз', en: 'one eye' },
  mtEyes2: { ru: 'два глаза', en: 'two eyes' },
  mtEyes3: { ru: 'три глаза', en: 'three eyes' },
  mtMissed: { ru: 'Пропущено', en: 'Missed' },
  mtExtra: { ru: 'Лишние', en: 'Extra' },
  mtClear: { ru: 'Снять отметки', en: 'Clear marks' },
  teachTraitScan: { ru: 'Смотри только на один признак — {trait}. Остальное не читай: цвет, форма и глаза сбивают, если держать в голове всё сразу.', en: 'Look at one trait only — {trait}. Ignore the rest: colour, shape and eyes get in the way if you track everything at once.' },
  teachTraitMark: { ru: 'Есть {trait} — отмечаем и идём дальше по ряду.', en: 'Has {trait} — mark it and move along the row.' },
  teachTraitCheck: { ru: 'Перед проверкой пройди поле ещё раз по рядам: не пропустил ли кого и нет ли лишнего.', en: 'Before checking, scan the field again row by row: did you miss anyone or mark someone extra?' },
  mtAnd: { ru: 'и', en: 'and' },
  mtButNot: { ru: 'но не', en: 'but not' },
  teachTraitPair: { ru: 'Два признака сразу: сперва найди всех, у кого {trait}, а уже среди них отметь тех, у кого {trait2}. Держать в голове оба признака разом — медленнее и с ошибками.', en: 'Two traits at once: first find everyone with {trait}, then among them mark those with {trait2}. Holding both traits in mind at once is slower and error-prone.' },
  teachTraitNot: { ru: 'Сперва найди всех, у кого {trait}, потом ОТБРОСЬ из них тех, у кого {trait2}. Отмечай только оставшихся.', en: 'First find everyone with {trait}, then DROP those with {trait2}. Mark only the ones left.' },
  monsterMissing: { ru: 'Кого не хватает', en: 'Who’s Missing' },
  monsterMissingDesc: { ru: 'Запомни всех монстров, пока они на столе. Потом одного уберут — выбери его среди вариантов. Варианты похожи на пропавшего: отличить можно, только если запомнил и цвет, и тело, и глаза. Три пробы на уровень, нужно две верные.', en: 'Remember every monster while they are on the table. Then one is removed — pick it from the options. The options look like the missing one: you can tell them apart only if you remembered its colour, body and eyes. Three tries per level, two must be right.' },
  mtRemember: { ru: 'Запомни всех', en: 'Remember them all' },
  mtMissingAsk: { ru: 'Кого не хватает?', en: 'Who’s missing?' },
  mtMissingAsk2: { ru: 'Кого двоих не хватает?', en: 'Which two are missing?' },
  teachMissingName: { ru: 'Называй каждого про себя тремя признаками: «красный, круглый, два глаза». Картинку целиком память держит плохо, а тройку слов — хорошо.', en: 'Name each one silently by three traits: “red, round, two eyes”. Memory holds a whole picture badly, but three words well.' },
  teachMissingCheck: { ru: 'Пройди по столу и сверь свои тройки: чьей тройки нет — тот и пропал. Выбирай по тройке, а не по «похоже».', en: 'Go over the table and check your triples: whose triple is absent is the missing one. Choose by the triple, not by “looks like”.' },
  rollAndBank: { ru: 'Рискни и сохрани', en: 'Roll and Bank' },
  rollAndBankDesc: { ru: 'Бросай кубик и иди вперёд. Можно бросать ещё или сохранить пройденное. Выпала единица — всё несохранённое сгорает и ход переходит к боту. Кто первым дошёл до финиша — победил.', en: 'Roll the die and move forward. Roll again or bank your progress. A one burns everything unbanked and the turn passes to the bot. First to the finish wins.' },
  rbRoll: { ru: 'Бросить', en: 'Roll' },
  rbBank: { ru: 'Сохранить', en: 'Bank' },
  rbYou: { ru: 'Ты', en: 'You' },
  rbBot: { ru: 'Бот', en: 'Bot' },
  rbHeadStart: { ru: 'фора {n}', en: 'head start {n}' },
  rbGoal: { ru: 'Финиш', en: 'Finish' },
  rbBusts: { ru: 'Сгорело', en: 'Burnt' },
  rbYourTurn: { ru: 'Твой ход', en: 'Your turn' },
  rbBotTurn: { ru: 'Ходит бот…', en: 'Bot’s turn…' },
  rbBust: { ru: 'Единица! Несохранённое сгорело', en: 'A one! Unbanked progress is lost' },
  rbBotBust: { ru: 'У бота единица — его несохранённое сгорело', en: 'The bot rolled a one — its unbanked progress is lost' },
  rbWin: { ru: 'Ты первый на финише!', en: 'You reached the finish first!' },
  rbLose: { ru: 'Бот успел первым', en: 'The bot got there first' },
  rbAgain: { ru: 'Ещё партия', en: 'Another game' },
  teachBankAverage: { ru: 'Бросок в среднем приносит три-четыре клетки. Но единица — один шанс из шести — сжигает всё несохранённое.', en: 'A roll brings three or four cells on average. But a one — one chance in six — burns everything unbanked.' },
  teachBankRule: { ru: 'Считай риск: бросок в среднем прибавляет больше трёх клеток, а единица в среднем отнимает шестую часть несохранённого. На длинной трассе при равном счёте они сходятся около 20 — сохранять выгодно с 21 в ходу.', en: 'Weigh the risk: a roll adds a bit over three cells on average, while a one costs a sixth of your unbanked progress on average. On a long track with the score level, they meet around 20 — bank once you have 21 this turn.' },
  teachBankShort: { ru: 'В гонке до 30 сохранять почти никогда не выгодно: сохранив, ты отдаёшь ход, а соперник за ход проходит заметную часть короткой трассы. Бросай, пока не дойдёшь.', en: 'In a race to 30, banking almost never pays: when you bank you hand over the turn, and your opponent covers a good part of such a short track in one go. Keep rolling until you finish.' },
  teachBankRace: { ru: 'Смотри и на соперника: если он почти у финиша, осторожность не спасёт — рискуй больше. Если ты далеко впереди — сохраняй чаще.', en: 'Watch your opponent too: if they are almost home, caution will not save you — take more risk. If you are far ahead, bank more often.' },
  hiddenCharacter: { ru: 'Кто спрятался?', en: 'Who Is Hidden?' },
  hiddenCharacterDesc: { ru: 'Один из персонажей спрятался. Задавай вопросы о признаках — «Шляпа?», «Очки?» — неподходящие гаснут сами. Когда уверен, выбери персонажа и нажми «Это он!». Чем меньше вопросов, тем лучше.', en: 'One of the characters is hiding. Ask about features — “Hat?”, “Glasses?” — and those who do not match fade out. When you are sure, pick a character and press “That’s the one!”. The fewer questions, the better.' },
  hcAskHat: { ru: 'Шляпа?', en: 'Hat?' },
  hcAskGlasses: { ru: 'Очки?', en: 'Glasses?' },
  hcAskBeard: { ru: 'Борода?', en: 'Beard?' },
  hcAskRedShirt: { ru: 'Красная кофта?', en: 'Red top?' },
  hcAskSmile: { ru: 'Улыбается?', en: 'Smiling?' },
  hcAskEarring: { ru: 'Серёжка?', en: 'Earring?' },
  hcOrMode: { ru: 'или…', en: 'or…' },
  hcEither: { ru: '{a} или {b~}?', en: '{a} or {b~}?' },
  hcYes: { ru: 'да', en: 'yes' },
  hcNo: { ru: 'нет', en: 'no' },
  hcQuestions: { ru: 'Вопросы', en: 'Questions' },
  hcLeft: { ru: 'Осталось', en: 'Left' },
  hcStart: { ru: 'Задай вопрос — неподходящие погаснут', en: 'Ask a question — those who do not match will fade' },
  hcConfirm: { ru: 'Это он!', en: 'That’s the one!' },
  hcRight: { ru: 'Нашёл!', en: 'Found!' },
  hcWrong: { ru: 'Не он — спрятавшийся обведён зелёным', en: 'Not them — the hidden one is outlined in green' },
  hcAgain: { ru: 'Ещё раз', en: 'Try again' },
  teachHiddenHalf: { ru: 'Спроси «{q}»: да — у {yes}, нет — у {no}. Лучший вопрос делит оставшихся ближе всего пополам: любой ответ убирает половину.', en: 'Ask “{q}”: yes for {yes}, no for {no}. The best question splits those left closest to half: either answer removes half of them.' },
  teachHiddenLast: { ru: 'Остался один — это он. Выбери его и нажми «Это он!».', en: 'One is left — that is the hidden one. Pick them and press “That’s the one!”.' },
  cakePlate: { ru: 'Тарелка', en: 'Plate' },
  cakeQueue: { ru: 'В очереди', en: 'In queue' },
  cakeProven: { ru: 'Проверен', en: 'Verified' },
  cakeStuck: { ru: 'Ходов больше нет — стол встал', en: 'No moves left — the table is stuck' },
  lr_cake_sort_queue_title: { ru: 'Очередь входящих', en: 'The incoming queue' },
  lr_cake_sort_queue_rule: { ru: 'Часть тарелок ждёт своей очереди и выходит на стол сама — как только освободится место, то есть когда ты замкнёшь круг. Очередь конечна и видна в шапке: это не бесконечный поток, а отложенная часть того же уровня. Значит место надо освобождать вовремя, а не копить смесь по всем тарелкам.', en: 'Some plates wait their turn and come out by themselves — as soon as a spot frees up, that is, when you complete a circle. The queue is finite and shown in the header: it is not an endless stream but a delayed part of this very level. So free up space in good time instead of piling a mix onto every plate.' },
  lr_cake_sort_queue_example: { ru: 'Пример: в очереди 2. Собрал круг — тарелка ушла, и на её место сразу встала первая из очереди.', en: 'Example: the queue shows 2. You complete a circle, the plate leaves, and the first one from the queue takes its place at once.' },
  lr_pizza_sort_queue_title: { ru: "Доски в очереди", en: "Boards in the queue" },
  lr_pizza_sort_queue_rule: { ru: "Часть досок ждёт своей очереди и выходит на стол сама — как только освободится место, то есть когда ты соберёшь целую пиццу. Очередь конечна и видна в шапке: это не бесконечный поток, а отложенная часть того же уровня. Значит место надо освобождать вовремя, а не копить смесь по всем доскам.", en: "Some boards wait their turn and come out by themselves — as soon as a spot frees up, that is, when you complete a whole pizza. The queue is finite and shown in the header: it is not an endless stream but a delayed part of this very level. So free up space in good time instead of piling a mix onto every board." },
  lr_pizza_sort_queue_example: { ru: "Пример: в очереди 2. Собрал пиццу — доска ушла, и на её место сразу встала первая из очереди.", en: "Example: the queue shows 2. You complete a pizza, the board leaves, and the first one from the queue takes its place at once." },
  lr_goods_sort_mono_title: { ru: 'Уровень в одном цвете', en: 'A level in one colour' },
  lr_goods_sort_mono_rule: { ru: 'Здесь весь товар в одной цветовой семье, и цвет больше не подсказывает. Обычно пару находишь боковым зрением — по жёлтому пятну; сейчас так не выйдет, придётся смотреть на форму: силуэт, крышку, пропорции. Правила не меняются, меняется то, чем ты различаешь.', en: 'Here every good sits in one colour family, and colour stops helping. Usually you spot a pair with the corner of your eye — by a yellow patch; not now. You will have to look at shape: the outline, the cap, the proportions. The rules are the same; what changes is what you tell them apart by.' },
  lr_goods_sort_mono_example: { ru: 'Пример: банан, батон и мишка — все тёплые и похожи пятном. Различаются формой: длинный, широкий, с ушами.', en: 'Example: a banana, a loaf and a teddy — all warm, all alike as a blob. They differ in shape: long, wide, with ears.' },
  lr_goods_sort_frozen_title: { ru: 'Примёрзший ряд', en: 'Frozen row' },
  lr_goods_sort_frozen_rule: { ru: 'Синий ряд не работает: ни взять, ни положить. Оттает, когда ты соберёшь тройку того товара, что примёрз — он показан снежинкой.', en: 'A blue row is out of action — nothing in, nothing out. It thaws when you clear a triple of the frozen good, shown by the snowflake.' },
  lr_goods_sort_frozen_example: { ru: 'Пример: ❄ ряд внизу примёрз на соке. Собери тройку сока где угодно — ряд оттает.', en: 'Example: ❄ the bottom row is frozen on juice. Clear a triple of juice anywhere and it thaws.' },
  lr_hanoi_pegs4_title: { ru: '4 стержня', en: '4 pegs' },
  lr_hanoi_pegs4_rule: { ru: 'Теперь стержней четыре. Больше простора для манёвра — но оптимальный путь другой, старые привычки трёх стержней не работают. Цель прежняя: собрать башню на последнем (правом) стержне.', en: 'There are now four pegs. More room to maneuver — but the optimal path is different, old 3-peg habits won\'t work. The goal stays the same: rebuild the tower on the last (rightmost) peg.' },
  lr_hanoi_pegs4_example: { ru: 'Пример: лишний стержень = два «буфера» для мелких дисков.', en: 'Example: the extra peg gives you two "buffers" for small discs.' },
  lr_hanoi_pegs5_title: { ru: '5 стержней', en: '5 pegs' },
  lr_hanoi_pegs5_rule: { ru: 'Стержней уже пять — ещё больше простора для манёвра, но и дисков больше, а оптимальный путь снова другой. Цель прежняя: вся башня на последнем (правом) стержне.', en: 'Five pegs now — even more room to maneuver, but more discs too, and the optimal path changes again. The goal stays the same: the whole tower on the last (rightmost) peg.' },
  lr_hanoi_pegs5_example: { ru: 'Пример: три «буфера» — раскладывай мелкие диски параллельно.', en: 'Example: three "buffers" — park small discs in parallel.' },
  lr_hanoi_scatter_title: { ru: 'Диски вразброс', en: 'Scattered discs' },
  lr_hanoi_scatter_rule: { ru: 'Диски уже разложены по стержням. Цель прежняя: вся башня на последнем (правом) стержне.', en: 'The discs are already spread across the pegs. The goal stays the same: the whole tower on the last (rightmost) peg.' },
  lr_hanoi_scatter_example: { ru: 'Пример: начни с самого большого диска, который лежит не на месте, — освободи ему дорогу.', en: 'Example: start with the largest disc that is out of place and clear its way.' },
  lr_listening_span_span8_title: { ru: 'Восемь слов — предел ряда', en: 'Eight words is the ceiling' },
  lr_listening_span_span8_rule: { ru: 'Длиннее ряд не станет: восемь это потолок слуховой памяти почти у всех. Дальше сокращается пауза между словами — с 0,7 секунды до 0,5.', en: 'The list stops growing here: eight is the limit of auditory span for almost everyone. What shrinks from now on is the gap between words — from 0.7 seconds down to 0.5.' },
  lr_listening_span_span8_example: { ru: 'Меньше паузы — меньше времени повторить услышанное про себя, а именно повтор и держит ряд.', en: 'A shorter gap means less time to repeat what you heard in your head — and that repetition is what holds the list.' },
  lr_mahjong_timelimit_title: { ru: 'Время на доску', en: 'Time per board' },
  lr_mahjong_timelimit_rule: { ru: 'Теперь на доску даётся время — часы сверху, рядом с перетасовками. Они пойдут с первого нажатия. Не успел разобрать — уровень не засчитан. С каждым уровнем времени на 4 % меньше.', en: 'The board now has a time limit — the clock is at the top, next to the shuffles. It starts with your first tap. Not cleared in time — the level does not count. Each level gives 4% less time.' },
  lr_mahjong_timelimit_example: { ru: 'Пример: L29 — 15:00 на доску, L40 — 9:34, L50 — 6:22.', en: 'Example: L29 — 15:00 per board, L40 — 9:34, L50 — 6:22.' },
  lr_mahjong_layers2_title: { ru: 'Два слоя', en: 'Two layers' },
  lr_mahjong_layers2_rule: { ru: 'Плитки теперь лежат в 2 слоя. Брать можно только СВОБОДНУЮ плитку: на ней никто не лежит И у неё открыт левый или правый край. Тусклые плитки заблокированы.', en: 'Tiles now stack in 2 layers. You can only pick a FREE tile: nothing lies on it AND its left or right side is open. Dimmed tiles are blocked.' },
  lr_mahjong_layers2_example: { ru: 'Пример: плитка под другой плиткой или зажатая соседями с обоих боков — не нажимается, сначала освободи её.', en: 'Example: a tile under another tile, or squeezed by neighbors on both sides, cannot be tapped — free it first.' },
  lr_mahjong_layers3_title: { ru: 'Три слоя', en: 'Three layers' },
  lr_mahjong_layers3_rule: { ru: 'Пирамида теперь в 3 слоя. Правило то же: свободна плитка, на которой НИЧЕГО не лежит и у которой открыт левый ИЛИ правый край. Разбирай пирамиду сверху вниз.', en: 'The pyramid now has 3 layers. Same rule: a tile is free when NOTHING lies on it and its left OR right side is open. Dismantle the pyramid top-down.' },
  lr_mahjong_layers3_example: { ru: 'Пример: нижняя плитка станет доступна, когда снимешь всё, что её накрывает, и один её бок открыт.', en: 'Example: a bottom tile becomes available once everything covering it is removed and one of its sides is open.' },
  lr_mahjong_layers4_title: { ru: 'Четыре слоя', en: 'Four layers' },
  lr_mahjong_layers4_rule: { ru: 'Слоёв стало 4, и перетасовка теперь одна на уровень. Правило свободной плитки не меняется — меняется цена ошибки: снимать надо сверху и с краёв, иначе запрёшь низ.', en: 'Four layers now, and you get one shuffle per level. The free-tile rule is unchanged — what changes is the cost of a mistake: clear from the top and the edges, or you will lock the bottom.' },
  lr_mahjong_layers4_example: { ru: 'Пример: пара в самом низу может стать недоступной, если разобрать середину не с того края. Смотри на два хода вперёд.', en: 'Example: a bottom pair can become unreachable if you open the middle from the wrong side. Think two moves ahead.' },
  lr_mahjong_hidden_title: { ru: "Скрытые лица", en: "Hidden faces" },
  lr_mahjong_hidden_rule: { ru: "На этом уровне лица накрытых плиток скрыты — вместо рисунка «?». Что лежит ниже, узнаёшь, только сняв то, что сверху. План приходится строить под неизвестность и пересматривать по ходу. Такой уровень будет попадаться каждый третий.", en: "On this level the faces of covered tiles are hidden — a “?” instead of the picture. You learn what lies below only by removing what is on top. You have to plan under uncertainty and revise as you go. Every third level will be like this." },
  lr_mahjong_hidden_example: { ru: "Пример: под верхней плиткой стоит «?» — там может оказаться и нужная тебе пара, и плитка, которая запрёт низ. Реши, вскрывать или зайти с другого края.", en: "Example: a “?” sits under a top tile — it may hide the pair you need, or a tile that locks the bottom. Decide: reveal it, or approach from another edge." },
  lr_mahjong_layers5_title: { ru: 'Пять слоёв', en: 'Five layers' },
  lr_mahjong_layers5_rule: { ru: 'Пять слоёв — верх пирамиды узкий, низ широкий. Перетасовка одна. Здесь уже нельзя брать любую доступную пару: почти каждый снятый тайл открывает или запирает что-то ниже.', en: 'Five layers — a narrow top over a wide base. One shuffle. You can no longer take just any available pair: almost every tile you remove opens or locks something below.' },
  lr_mahjong_layers5_example: { ru: 'Пример: две одинаковые плитки свободны, но одна из них держит крышку над последней парой — бери ту, что не держит.', en: 'Example: two identical tiles are free, but one of them caps the last pair — take the other one.' },
  lr_math_sprint_mult_title: { ru: 'Умножение', en: 'Multiplication' },
  lr_math_sprint_mult_rule: { ru: 'Полоса умножения: от таблицы к двузначным множителям.', en: 'Multiplication band: from times tables to two-digit factors.' },
  lr_math_sprint_mult_example: { ru: 'Пример: 7 × 6 = 42.', en: 'Example: 7 × 6 = 42.' },
  lr_math_sprint_div_title: { ru: 'Деление', en: 'Division' },
  lr_math_sprint_div_rule: { ru: 'Полоса деления (÷) — всегда нацело, без остатка.', en: 'Division band (÷) — always exact, no remainder.' },
  lr_math_sprint_div_example: { ru: 'Пример: 42 ÷ 6 = 7.', en: 'Example: 42 ÷ 6 = 7.' },
  lr_math_sprint_chain_title: { ru: 'Цепочки', en: 'Chains' },
  lr_math_sprint_chain_rule: { ru: 'Два действия подряд: сначала умножь, потом прибавь или вычти.', en: 'Two steps in one: multiply first, then add or subtract.' },
  lr_math_sprint_chain_example: { ru: 'Пример: 6 × 4 + 13 = 37.', en: 'Example: 6 × 4 + 13 = 37.' },
  lr_math_sprint_square_title: { ru: 'Квадраты', en: 'Squares' },
  lr_math_sprint_square_rule: { ru: 'Число во второй степени: умножь его само на себя.', en: 'A number squared: multiply it by itself.' },
  lr_math_sprint_square_example: { ru: 'Пример: 13² = 169.', en: 'Example: 13² = 169.' },
  lr_math_sprint_root_title: { ru: 'Корни', en: 'Roots' },
  lr_math_sprint_root_rule: { ru: 'Квадратный корень — ответ всегда целый: какое число в квадрате даёт это?', en: 'Square roots — the answer is always whole: which number squared gives this?' },
  lr_math_sprint_root_example: { ru: 'Пример: √144 = 12.', en: 'Example: √144 = 12.' },
  lr_math_sprint_equation_title: { ru: 'Уравнения', en: 'Equations' },
  lr_math_sprint_equation_rule: { ru: 'Найди x: посчитай в голове и введи его. Дальше уравнения будут встречаться вперемешку с другими темами.', en: 'Solve for x: work it out in your head and type it. From here on, equations mix with other topics.' },
  lr_math_sprint_equation_example: { ru: 'Пример: 3x + 7 = 25 → x = 6.', en: 'Example: 3x + 7 = 25 → x = 6.' },
  lr_memory_matrix_grid6_title: { ru: 'Сетка дошла до предела', en: 'The grid has hit its limit' },
  lr_memory_matrix_grid6_rule: { ru: 'Поле выросло до 6×6 и больше расти не будет. Дальше добавляются клетки, которые надо запомнить, и укорачивается показ.', en: 'The board has grown to 6×6 and stops there. What grows from now on is the number of cells to remember, and the display gets shorter.' },
  lr_memory_matrix_grid6_example: { ru: 'На большом поле клетки удобнее запоминать не поштучно, а фигурой: «уголок слева», «диагональ».', en: 'On a big board it is easier to remember cells as a shape — "corner on the left", "diagonal" — than one by one.' },
  // ── Раздел «Объём памяти»: механики, объявленные 07.09.2026 по долгу гейта
  // level-step-explained. Заводились ПОСЛЕ того, как молчаливая ось уронила main
  // на выпуске 2.49.0 — поэтому здесь же правило для оси 5, вышедшей одновременно.
  lr_digit_span_surprise_dir_title: { ru: 'Направление скажут потом', en: 'Direction comes after' },
  lr_digit_span_surprise_dir_rule: { ru: 'С этого уровня вы узнаёте, КАК отдавать ряд, только после показа: прямо, задом наперёд или по возрастанию. Держите ряд как увидели — пока не спросят.', en: 'From this level you learn HOW to give the row back only after it is shown: forward, backward or in ascending order. Hold it as you saw it until you are asked.' },
  lr_digit_span_surprise_dir_example: { ru: 'Показали 5-2-8-1, и только теперь написано «по возрастанию» — ответ 1-2-5-8.', en: 'You saw 5-2-8-1, and only now it says "ascending" — the answer is 1-2-5-8.' },
  lr_listening_span_similar_title: { ru: 'Слова станут похожими', en: 'The words start to rhyme' },
  lr_listening_span_similar_rule: { ru: 'С этого уровня лишние слова в сетке подбираются ПОХОЖИМИ на те, что вы слышали. Спутать их легко, поэтому держите не только сами слова, но и их порядок.', en: 'From this level the extra words in the grid are picked to SOUND LIKE the ones you heard. They are easy to confuse, so hold not just the words but their order.' },
  lr_listening_span_similar_example: { ru: 'Слышали «casa» — в сетке рядом окажется «cama». Выбирать надо услышанное, а не похожее.', en: 'You heard "casa" — and "cama" will sit right next to it in the grid. Pick what you heard, not what looks close.' },
  lr_memory_matrix_two_series_title: { ru: 'Два набора подряд', en: 'Two sets in a row' },
  lr_memory_matrix_two_series_rule: { ru: 'Теперь загораются два набора клеток разного цвета, один за другим. Повторять их надо по очереди: сначала фиолетовый набор, потом красный.', en: 'Two sets of cells now light up in different colours, one after the other. Repeat them in turn: the purple set first, then the red one.' },
  lr_memory_matrix_two_series_example: { ru: 'Сперва мигнули три фиолетовых клетки, потом три красных — начинайте с фиолетовых.', en: 'First three purple cells flashed, then three red ones — start with the purple.' },
  lr_memory_matrix_decoys_title: { ru: 'Перечёркнутые не запоминать', en: 'Ignore the crossed ones' },
  lr_memory_matrix_decoys_rule: { ru: 'Часть клеток загорается с косым крестом — это помехи. Их не надо запоминать, и нажимать их нельзя: это ошибка.', en: 'Some cells light up with a cross — these are distractors. Do not memorise them, and do not tap them: that counts as a mistake.' },
  lr_memory_matrix_decoys_example: { ru: 'Мигнули четыре клетки, одна из них с крестом — запоминайте три.', en: 'Four cells flashed, one of them crossed — memorise three.' },
  // Подсказка прямо на поле: карточку правил читают один раз, а крест виден каждый показ.
  mmIgnoreCrossed: { ru: 'Перечёркнутые — мимо', en: 'Skip the crossed' },
  lr_memory_matrix_fast_title: { ru: 'Показ короче секунды', en: 'The flash is under a second' },
  lr_memory_matrix_fast_rule: { ru: 'Времени на разглядывание почти не осталось: вспышка длится меньше секунды. Успевает не тот, кто смотрит внимательнее, а тот, кто смотрит в центр и берёт поле целиком.', en: 'There is almost no time to look: the flash lasts less than a second. It is not the closer look that works but the wider one — centre your gaze and take the board in at once.' },
  lr_memory_matrix_fast_example: { ru: 'Не води взглядом по клеткам — не успеешь. Смотри в середину и лови рисунок боковым зрением.', en: 'Do not scan cell by cell, you will not make it. Look at the middle and catch the pattern with peripheral vision.' },
  lr_mental_rotation_cubes_title: { ru: 'Фигура растёт', en: 'The shape grows' },
  lr_mental_rotation_cubes_rule: { ru: 'С 6-го уровня в фигуре пять кубиков, и каждые пять уровней добавляется ещё один — до тринадцати на 46-м. Узор поворота внутри пятёрки идёт по кругу: одна ось, две четверти, две оси, четыре варианта, подделки с переставленным кубиком.', en: 'From level 6 the shape has five cubes, and one more is added every five levels — up to thirteen at level 46. Within each five the rotation pattern cycles: one axis, two quarter-turns, two axes, four options, foils with one cube moved.' },
  lr_mental_rotation_cubes_example: { ru: 'Пример: на 6-м уровне та же задача, что на 1-м, но фигура из пяти кубиков — держать в голове надо на один блок больше.', en: 'Example: level 6 is the same task as level 1, but the shape has five cubes — one more block to hold in mind.' },
  lr_mental_rotation_axes2_title: { ru: 'Две оси вращения', en: 'Two rotation axes' },
  lr_mental_rotation_axes2_rule: { ru: 'Фигуру теперь крутят по ДВУМ осям (X и Y): она может быть наклонена вперёд/назад и вбок, а не просто повёрнута в плоскости экрана.', en: 'The shape is now rotated around TWO axes (X and Y): it can be tilted forward/back and sideways, not just spun flat in the screen plane.' },
  lr_mental_rotation_axes2_example: { ru: 'Пример: та же фигура, но «завалена» на бок — мысленно наклони её обратно и сравни с эталоном.', en: 'Example: the same shape but "tipped over" — mentally tilt it back and compare with the reference.' },
  lr_mental_rotation_axes3_title: { ru: 'Три оси и составные повороты', en: 'Three axes & compound turns' },
  lr_mental_rotation_axes3_rule: { ru: 'Вращение идёт по всем ТРЁМ осям (X+Y+Z), а с 13-го уровня повороты складываются в косые ракурсы. Зеркальная копия по-прежнему НЕ считается поворотом.', en: 'Rotation now uses all THREE axes (X+Y+Z), and from level 13 turns combine into oblique views. A mirrored copy still does NOT count as a rotation.' },
  lr_mental_rotation_axes3_example: { ru: 'Пример: фигура повёрнута сразу по X, Y и Z — прокручивай её в голове пошагово, ось за осью.', en: 'Example: the shape is turned around X, Y and Z at once — rotate it in your head step by step, axis by axis.' },
  lr_mnemonics_method_title: { ru: 'Повтор в уме перестал справляться', en: 'Repeating in your head stops working' },
  lr_mnemonics_method_rule: { ru: 'С семи-восьми элементов простое проговаривание ряд уже не держит — это предел, он у всех примерно одинаковый. Дальше работает только метод.', en: 'From seven or eight items, plain repetition no longer holds the list — that is the limit, and it is about the same for everyone. Past it, only a method works.' },
  lr_mnemonics_method_example: { ru: 'Два рабочих: цепочка — связать каждое слово со следующим нелепой картинкой; комната — расставить слова по знакомым местам и потом пройти по ним взглядом.', en: 'Two that work: the chain — link each word to the next with an absurd image; the room — place the words around a familiar space and walk it in your mind.' },
  lr_n_back_dual_title: { ru: 'Два потока', en: 'Two streams' },
  lr_n_back_dual_rule: { ru: 'Теперь ДВА потока сразу: позиция на поле и буква (звук). Совпадение позиции отмечай кнопкой «Позиция», совпадение буквы — «Звук». Можно нажать обе.', en: 'Now TWO streams at once: the position on the grid and a letter (sound). Mark a position match with the "Position" button, a letter match with "Sound". You can tap both.' },
  lr_n_back_dual_example: { ru: 'Пример (2-back): позиция как 2 шага назад → «Позиция»; буква как 2 шага назад → «Звук».', en: 'Example (2-back): position same as 2 steps ago → "Position"; letter same as 2 steps ago → "Sound".' },
  lr_n_back_switch_title: { ru: 'Глубина меняется', en: 'Depth changes' },
  lr_n_back_switch_rule: { ru: 'Теперь глубина меняется прямо в партии: N и N − 1 чередуются отрезками. При смене появится «Теперь N-back», а N в шапке покажет текущую глубину. Сравнивай с тем шагом, который действует сейчас.', en: 'Now the depth changes during the round: N and N − 1 take turns in stretches. When it switches, you\'ll see “Now N-back”, and N in the header shows the current depth. Compare with the step that applies right now.' },
  lr_n_back_switch_example: { ru: 'Пример: 6-back сменился на 5-back — повтор позиции 6 шагов назад теперь не совпадение, а приманка; совпадение — 5 шагов назад.', en: 'Example: 6-back switched to 5-back — a repeat from 6 steps ago is now a lure, not a match; a match is 5 steps back.' },
  lr_counter_triples_title: { ru: 'Сумма из трёх', en: 'Sum of three' },
  lr_counter_triples_rule: { ru: 'С этого уровня цель может собираться не из двух, а из ТРЁХ клеток. Не находится пара — ищи тройку.', en: 'From this level the target may be built from THREE cells, not just two. No pair works — look for a triple.' },
  lr_counter_triples_example: { ru: 'Пример: цель 24 = 9 + 8 + 7.', en: 'Example: target 24 = 9 + 8 + 7.' },
  lr_ospan_hardmath_title: { ru: 'Счёт сложнее', en: 'Harder math' },
  lr_ospan_hardmath_rule: { ru: 'В уравнениях появляется умножение и числа крупнее. Считай внимательно — это отвлекающая задача, буквы между уравнениями всё равно запоминай.', en: 'Equations now include multiplication and bigger numbers. Solve carefully — it is the distractor task; keep memorizing the letters in between.' },
  lr_ospan_hardmath_example: { ru: 'Пример: 7 × 12 = 84 — верно.', en: 'Example: 7 × 12 = 84 — correct.' },
  lr_picture_pairs_triple_title: { ru: 'Тройки', en: 'Triples' },
  lr_picture_pairs_triple_rule: { ru: 'С этого уровня совпадение — не пара, а ТРИ одинаковые картинки. Открывай три подряд: две одинаковые — ещё не матч.', en: 'From this level a match is not a pair but THREE identical pictures. Open three in a row: two of a kind is not a match yet.' },
  lr_picture_pairs_triple_example: { ru: 'Пример: 🐱🐱 — мало, группа снимется только с третьей 🐱.', en: 'Example: 🐱🐱 is not enough — the group clears only with a third 🐱.' },
  lr_picture_pairs_quad_title: { ru: 'Четвёрки', en: 'Quads' },
  lr_picture_pairs_quad_rule: { ru: 'Теперь совпадение — ЧЕТЫРЕ одинаковые картинки. Открой все четыре подряд, чтобы снять группу.', en: 'Now a match is FOUR identical pictures. Open all four in a row to clear the group.' },
  lr_picture_pairs_quad_example: { ru: 'Пример: 🐱🐱🐱 — мало, нужна четвёртая 🐱.', en: 'Example: 🐱🐱🐱 is not enough — you need a fourth 🐱.' },
  lr_picture_pairs_swap_title: { ru: 'Карты меняются местами', en: 'Cards swap places' },
  lr_picture_pairs_swap_rule: { ru: 'С этого уровня после каждой ошибки закрытые карты меняются местами — по паре за раз, и пара подсвечивается. Чем выше уровень, тем больше обменов. Следи за подсветкой: запомненная карта могла переехать.', en: 'From this level, after every mistake face-down cards swap places — one pair at a time, and the pair lights up. The higher the level, the more swaps. Watch the highlight: a card you remembered may have moved.' },
  lr_picture_pairs_swap_example: { ru: 'Пример: ты помнишь 🐱 в углу, и угол подсветился вместе с серединой — теперь 🐱 в середине.', en: 'Example: you remember 🐱 in the corner, and the corner lights up together with the middle — now 🐱 is in the middle.' },
  lr_prl_reversal_title: { ru: 'Угадывать не нужно — нужно замечать', en: 'Not a guessing game — a noticing game' },
  lr_prl_reversal_rule: { ru: 'Один из двух кругов чаще приносит выигрыш. Какой именно — в начале неизвестно, это выясняется пробами. Через несколько верных выборов подряд стороны МОЛЧА меняются местами: тот, что был хорошим, становится плохим. Никакого сигнала об этом не будет.', en: 'One of the two circles pays off more often. Which one is unknown at first — you find out by trying. After a few correct choices in a row the sides SILENTLY swap: the good one becomes the bad one. You will get no warning.' },
  lr_prl_reversal_example: { ru: 'Поэтому две ошибки подряд после долгой удачной серии — это почти наверняка не невезение, а смена правила. Меняйте выбор. Одна ошибка ещё ничего не значит: даже хороший круг иногда обманывает.', en: 'So two errors in a row after a long good streak is almost never bad luck — it is the rule changing. Switch. A single error means nothing: even the good circle misleads sometimes.' },
  lr_prl_noisy_title: { ru: 'Обратная связь стала обманчивее', en: 'The feedback got trickier' },
  lr_prl_noisy_rule: { ru: 'Хороший круг перестал быть надёжным: раньше он выигрывал почти всегда, теперь — заметно реже. И смена сторон происходит чаще.', en: 'The good circle is no longer reliable: it used to win almost always, now noticeably less often. And the sides swap more frequently.' },
  lr_prl_noisy_example: { ru: 'На таком шуме решать по одному ответу нельзя вообще. Держите в голове последние три-четыре: если проигрышей стало больше, чем выигрышей, — правило сменилось.', en: 'At this noise level a single answer tells you nothing. Hold the last three or four in mind: once losses outnumber wins, the rule has flipped.' },
  lr_pseudoword_echo_longer6_title: { ru: 'Слова стали длиннее', en: 'Longer words now' },
  lr_pseudoword_echo_longer6_rule: { ru: 'Было четыре-пять букв, стало шесть-семь. Целиком такое слово в голове уже не удержать — его придётся разбить на слоги.', en: 'It was four or five letters, now it is six or seven. A word this long no longer fits whole — you have to break it into syllables.' },
  lr_pseudoword_echo_longer6_example: { ru: 'Пример: было «нолап», стало «вирунтек». Второе держится только по частям.', en: 'Example: it was "nolap", now it is "viruntek". The second one only holds in pieces.' },
  lr_pseudoword_echo_longer8_title: { ru: 'Восемь-девять букв', en: 'Eight or nine letters' },
  lr_pseudoword_echo_longer8_rule: { ru: 'Предельная длина. На таком слове решает не память, а то, насколько точно ты расслышал каждый звук.', en: 'Maximum length. At this size it is not memory that decides but how precisely you heard every sound.' },
  lr_pseudoword_echo_longer8_example: { ru: 'Варианты ответа теперь различаются одной буквой в середине — там, где слух подводит чаще всего.', en: 'The answer options now differ by one letter in the middle — exactly where hearing fails most often.' },
  lr_quick_count_decoys_title: { ru: 'Вспышки-приманки', en: 'Decoy flashes' },
  lr_quick_count_decoys_rule: { ru: 'Теперь точки вспыхивают серией: одна вспышка твоего цвета, остальные — приманки другого цвета, твоя может быть любой по счёту. Считай только свои — образец цвета стоит рядом с подсказкой. Дальше приманок больше, а их цвет ближе к твоему.', en: 'Dots now flash in a series: one flash is your color, the others are decoys in another color, and yours can come at any point. Count only yours — the color sample is next to the hint. Further on there are more decoys, and their color gets closer to yours.' },
  lr_quick_count_decoys_example: { ru: 'Пример: на L42 приманка одна, оранжевая; к L66 их в среднем четыре, и цвет у них заметно ближе к твоему.', en: 'Example: at L42 there is one orange decoy; by L66 there are four on average, and their color is noticeably closer to yours.' },
  lr_reading_span_load_title: { ru: 'Предложений больше, чем удержишь подряд', en: 'More sentences than you can hold in a row' },
  lr_reading_span_load_rule: { ru: 'С этого уровня набор длиннее, чем помещается в голове списком. Смысл теста в этом и есть: проверить предложение и НЕ потерять слова из предыдущих.', en: 'From this level the set is longer than fits in your head as a list. That is exactly what the test measures: judge the sentence and do NOT lose the words from the previous ones.' },
  lr_reading_span_load_example: { ru: 'Не повторяй слова по кругу — на проверке следующего предложения повтор собьётся. Связывай слова в одну фразу, пусть нелепую.', en: 'Do not loop the words in your head — judging the next sentence will break the loop. Tie the words into one phrase, however absurd.' },
  lr_semantic_sort_three_title: { ru: 'Категорий стало три', en: 'Three categories now' },
  lr_semantic_sort_three_rule: { ru: 'До этого выбор был из двух корзин, теперь из трёх. Угадать наугад стало втрое труднее, и слово придётся действительно понять.', en: 'Until now you chose between two baskets, now there are three. Guessing blindly got three times harder — you actually have to know the word.' },
  lr_semantic_sort_three_example: { ru: 'Пример: было «еда или животное», стало «фрукт, овощ или животное».', en: 'Example: it was "food or animal", now it is "fruit, vegetable or animal".' },
  lr_semantic_sort_four_title: { ru: 'Категорий стало четыре', en: 'Four categories now' },
  lr_semantic_sort_four_rule: { ru: 'Четвёртая корзина. Здесь уже не хватит общего смысла — нужен точный признак слова.', en: 'A fourth basket. General meaning is no longer enough — you need the precise feature of the word.' },
  lr_semantic_sort_four_example: { ru: 'Разница между «фруктом» и «ягодой» на этом уровне решает.', en: 'The difference between "fruit" and "berry" starts to matter here.' },
  lr_schulte_table_timelimit_title: { ru: 'Время на таблицу', en: 'Time per table' },
  lr_schulte_table_timelimit_rule: { ru: 'Теперь на таблицу даётся время — оно показано сверху рядом с часами. Не уложился — уровень не засчитан. С каждым уровнем времени на 4 % меньше.', en: 'The table now has a time limit — it is shown at the top next to the clock. Run out — the level does not count. Each level gives 4% less time.' },
  lr_schulte_table_timelimit_example: { ru: 'Пример: L19 — 150 с на таблицу, L20 — 144 с, L30 — 95,7 с.', en: 'Example: L19 — 150 s per table, L20 — 144 s, L30 — 95.7 s.' },
  lr_set_game_faster_title: { ru: 'Время на SET всё короче', en: 'Less time for each SET' },
  lr_set_game_faster_rule: { ru: 'Раньше лимит останавливался на 8 секундах. Теперь с каждым уровнем времени на SET на 5 % меньше — нижнего предела больше нет.', en: 'The limit used to stop at 8 seconds. Now every level gives 5% less time per SET — there is no minimum anymore.' },
  lr_set_game_faster_example: { ru: 'Пример: L17 — 7,6 с на SET, L20 — 6,5 с, L30 — 3,9 с.', en: 'Example: L17 — 7.6 s per SET, L20 — 6.5 s, L30 — 3.9 s.' },
  lr_set_game_timelimit_title: { ru: 'Лимит времени', en: 'Time limit' },
  lr_set_game_timelimit_rule: { ru: 'Теперь на поиск SET даётся ограниченное время. Не успел — штраф ✗ и новая раскладка. С каждым уровнем лимит жмёт сильнее.', en: 'You now have limited time to find a SET. Run out — penalty ✗ and a fresh board. The limit tightens every level.' },
  lr_set_game_timelimit_example: { ru: 'Пример: L11 — 26 с на SET, дальше −4 с за уровень (минимум 8 с).', en: 'Example: L11 — 26 s per SET, then −4 s per level (8 s minimum).' },
  lr_spatial_span_grid5_title: { ru: 'Сетка 5×5', en: '5×5 grid' },
  lr_spatial_span_grid5_rule: { ru: 'Поле выросло до 5×5 — клеток больше, а сами они мельче. Порядок по-прежнему обратный.', en: 'The board grew to 5×5 — more cells, each one smaller. The order is still reversed.' },
  /**
   * ⚠️ ЗАГОЛОВОК НАРОЧНО НЕ ТАКОЙ, КАК У corsi. Сначала я скопировал туда и сюда
   * одну строку, и гейт dictionary-duplicates справедливо назвал это дублем:
   * совпадение было от копипасты, а не от языка. Свёл по существу — у этой игры
   * порядок ответа обратный ВСЕГДА (сама игра называется «Пространственный ряд (обратный)»),
   * у corsi он приходит только с L10. Храповик исключений остался на 29.
   */
  lr_spatial_span_hold_title: { ru: 'Пауза перед обратным ответом', en: 'A pause before the reverse answer' },
  lr_spatial_span_hold_rule: { ru: 'С этого уровня между последней вспышкой и вводом появляется пауза, и дальше она растёт. Порядок по-прежнему обратный, а держать его в уме нужно дольше — сетка и темп показа не менялись.', en: 'From this level a pause appears between the last flash and your input, and it grows further on. The order is still reversed, and you have to hold it in mind for longer — the grid and the pace stay the same.' },
  lr_spatial_span_hold_example: { ru: 'Клетки отгорели, поле молчит пару секунд — и только потом отвечаешь, с конца к началу.', en: 'The cells have finished flashing, the board stays quiet for a couple of seconds — only then you answer, from the last one back to the first.' },
  lr_visual_search_closer_title: { ru: 'Цвета ближе', en: 'Closer colors' },
  lr_visual_search_closer_rule: { ru: 'Теперь цвета фигур с каждым уровнем ближе друг к другу, но не сливаются. Цель — та же форма и тот же оттенок: присматривайся к цвету, а не только к форме. Раундов в партии в среднем на один больше каждые 8 уровней, а ошибок можно столько же.', en: 'The shapes’ colors now get closer to each other every level, but never merge. The target is the same shape AND the same shade — look closely at the color, not just the shape. Every 8 levels a game has one more round on average, with the same number of mistakes allowed.' },
  lr_visual_search_closer_example: { ru: 'Пример: на L32 голубой и розовый различить легко, к L50 они заметно ближе; на L47 раундов 10 вместо 8.', en: 'Example: at L32 blue and pink are easy to tell apart; by L50 they are noticeably closer; at L47 there are 10 rounds instead of 8.' },
  lr_visual_search_multi_title: { ru: 'Несколько целей', en: 'Multiple targets' },
  lr_visual_search_multi_rule: { ru: 'Теперь в раунде может быть несколько целей — найди ВСЕ, счётчик 🎯 покажет прогресс.', en: 'A round can now hold several targets — find ALL of them, the 🎯 counter shows progress.' },
  lr_visual_search_multi_example: { ru: 'Пример: 🎯 1/3 — найдена одна цель из трёх.', en: 'Example: 🎯 1/3 — one of three targets found.' },
  lr_visual_search_conj_title: { ru: 'Цвет + форма', en: 'Color + shape' },
  lr_visual_search_conj_rule: { ru: 'Цель теперь задаётся ДВУМЯ признаками: нужная форма нужного цвета. Та же форма другого цвета — НЕ цель.', en: 'The target is now defined by TWO features: the right shape in the right color. Same shape in another color is NOT a target.' },
  lr_visual_search_conj_example: { ru: 'Пример: ищем синюю T. Жёлтая T и синяя L — ловушки.', en: 'Example: find the blue T. A yellow T and a blue L are decoys.' },
  lr_word_pairs_faster_title: { ru: 'Времени на пару меньше', en: 'Less time per pair' },
  lr_word_pairs_faster_rule: { ru: 'Пар с каждым уровнем больше, а секунд на каждую — меньше. На первом уровне пара висит 7 секунд, к десятому около 4, дальше 2,5.', en: 'Every level adds pairs and takes away seconds. A pair is shown for 7 seconds at level 1, about 4 by level 10, then 2.5.' },
  lr_word_pairs_faster_example: { ru: 'Проговаривать вслух перестаёт хватать примерно с восьмого уровня — связывай пару образом, это быстрее.', en: 'Saying them out loud stops fitting around level 8 — link the pair with an image instead, it is faster.' },
  lr_word_pairs_fifteen_title: { ru: 'Пятнадцать пар', en: 'Fifteen pairs' },
  lr_word_pairs_fifteen_rule: { ru: 'Список дорос до предела — пятнадцать пар. Дальше растёт только скорость показа.', en: 'The list has hit its ceiling — fifteen pairs. From here only the pace keeps rising.' },
  lr_word_pairs_fifteen_example: { ru: 'На таком объёме держать пары по отдельности уже нельзя: собирай их в цепочку, где каждая тянет следующую.', en: 'At this size you cannot hold pairs separately: chain them so each one pulls the next.' },
  // >>> LEVEL_RULES
  // <<< SCREEN_STRINGS

  // ── Экраны игр, снятые с `language === 'ru' ? … : …` (v1.130.0). Строка, выбранная
  // тернарником прямо в экране, знает два языка из двенадцати — остальным десяти
  // доставался английский. Гейт ci-i18n-hardcode-guard держит остаток долга.
  sspanLvlAuto: { ru: 'Ур. {n} — растёт сам (span → скорость показа → сетка 5×5)', en: 'Lv {n} — grows with results (span → show speed → 5×5 grid)' },
  cptTapAX: { ru: 'Жми только на X, если ПЕРЕД ней была A', en: 'Tap X only if it followed A' },
  cptTapX: { ru: 'Жми на каждую X. Не пропускай!', en: 'Tap every X. Don\'t miss!' },
  // 10.09.2026: мишень с L9 уже не X, а правило с L12 составное (буква И цвет).
  // Подсказка обязана называть ТЕКУЩУЮ мишень — иначе механика неиграбельна.
  // {letter} подставляет сама игра (пакет переводов подстановки не делает).
  cptTapLetter: { ru: 'Жми на каждую {letter}. Не пропускай!', en: 'Tap every {letter}. Don\'t miss!' },
  cptTapAXLetter: { ru: 'Жми только на {letter}, если ПЕРЕД ней была A', en: 'Tap {letter} only if it followed A' },
  // Короткая подпись кнопки ответа: полное правило стоит в подсказке над полем,
  // дублировать его на кнопке незачем — одна и та же фраза дважды на экране.
  cptTapBtn: { ru: 'Мишень', en: 'Target' },
  cptTapColor: { ru: 'Только КРАСНАЯ {letter} после A. Другой цвет — не трогай', en: 'Only a RED {letter} after A. Ignore other colours' },
  cptLvlParamsColor: { ru: 'AX-CPT · только КРАСНАЯ {letter} после A · похожие буквы · 90 сек', en: 'AX-CPT · only a RED {letter} after A · look-alikes · 90 s' },
  cptLvlParamsLetter: { ru: 'AX-CPT · жми на {letter} только после A · похожие буквы · 90 сек', en: 'AX-CPT · tap {letter} only after A · look-alikes · 90 s' },
  prlModeLevels: { ru: 'Уровни — прогрессия', en: 'Levels — progression' },
  prlModeClassic: { ru: 'Классический — диагностика', en: 'Classic — diagnostic' },
  modeLevels: { ru: 'Уровни', en: 'Levels' },
  modeClassic: { ru: 'Классический', en: 'Classic' },
  wcstModeClassicDesc: { ru: 'Стандартные параметры: правило меняется после 10 подряд. Для чистой метрики.', en: 'Standard params: rule switches after 10 in a row. For a clean metric.' },
  wcstModeLevelsDesc: { ru: 'Правило меняется всё чаще с уровнем. Главное — не упрямиться со старым, когда ответы перестали подходить.', en: 'The rule switches more often each level. The trick is not to stick with the old one once the answers stop fitting.' },
  mrAxisZ: { ru: 'ось Z (плоско)', en: 'Z axis' },
  mrAxisXY: { ru: 'оси X+Y (наклоны)', en: 'X+Y axes' },
  mrAxisXYZ: { ru: 'оси X+Y+Z (3D)', en: 'X+Y+Z axes' },
  mrCubes: { ru: 'кубиков', en: 'cubes' },
  mrOblique: { ru: 'косые ракурсы', en: 'oblique' },
  // Итог партии и подпись эталона у нативного «Вращения» (flutter/lib/games/mental_rotation/screen.dart).
  // Веб эти числа пишет только в статистику, на экран не выводит, — в словаре модуля им нет места:
  // его проба требует, чтобы каждый ключ звался кодом веб-игры (mental-rotation-tasks.test.ts).
  mrReference: { ru: 'Эталон', en: 'Reference' },
  mrSlopeLabel: { ru: 'Наклон RT по углу', en: 'RT slope by angle' },
  mrSlopeValue: { ru: '{v} мс/град (проб: {n})', en: '{v} ms/deg ({n} trials)' },
  mrSlopeTooFew: { ru: 'проб мало', en: 'too few trials' },
  mrMeanRotationRt: { ru: 'Среднее время поворотных', en: 'Mean time on rotation tasks' },
  mrRunTasks: { ru: 'Задания партии', en: 'Tasks this round' },
  bartClassicTitle: { ru: 'Классический замер (диагностика)', en: 'Classic run (diagnostic)' },
  bartClassicDesc: { ru: 'Фиксированные параметры — чистая метрика склонности к риску.', en: 'Fixed parameters — a clean risk-propensity metric.' },
  bartClassicBtn: { ru: 'Классический замер', en: 'Classic run' },
  bartRiskSafe: { ru: '🟢 Безопасно — копи дальше', en: '🟢 Safe — keep banking' },
  bartRiskCaution: { ru: '🟡 Осторожно — копилка растёт, а она ещё не твоя', en: '🟡 Careful — the pot is growing, and it is not yours yet' },
  bartRiskRisky: { ru: '🟠 Рискованно — может стоит cash?', en: '🟠 Risky — maybe cash out?' },
  bartRiskDanger: { ru: '🔴 Очень опасно — почти гарантированный взрыв', en: '🔴 Very dangerous — burst almost guaranteed' },
  chessPcWK: { ru: 'белый король', en: 'white king' },
  chessPcWQ: { ru: 'белый ферзь', en: 'white queen' },
  chessPcWR: { ru: 'белая ладья', en: 'white rook' },
  chessPcWB: { ru: 'белый слон', en: 'white bishop' },
  chessPcWN: { ru: 'белый конь', en: 'white knight' },
  chessPcWP: { ru: 'белая пешка', en: 'white pawn' },
  chessPcBK: { ru: 'чёрный король', en: 'black king' },
  chessPcBQ: { ru: 'чёрный ферзь', en: 'black queen' },
  chessPcBR: { ru: 'чёрная ладья', en: 'black rook' },
  chessPcBB: { ru: 'чёрный слон', en: 'black bishop' },
  chessPcBN: { ru: 'чёрный конь', en: 'black knight' },
  chessPcBP: { ru: 'чёрная пешка', en: 'black pawn' },
  chessStageFlash: { ru: 'Вспышка', en: 'Flash' },
  chessStageBlind: { ru: 'Слепые ходы', en: 'Blind moves' },
  chessStageLocate: { ru: 'Розыск', en: 'Locate' },
  chessQuestionShort: { ru: 'Вопрос', en: 'Q' },
  chessHintMemorize: { ru: 'Запомни позицию', en: 'Memorize the position' },
  chessHintBlindMoves: { ru: 'Фигуры ходят вслепую', en: 'Blind moves' },
  chessHintHidden: { ru: 'Фигуры скрыты…', en: 'Pieces are hidden…' },
  chessHintWhatSquare: { ru: 'Что стоит на подсвеченной клетке?', en: 'What is on the highlighted square?' },
  /**
   * Вопрос с ИМЕНЕМ поля. Подсветка остаётся, но вопрос на неё больше не
   * опирается: на скриншоте Дениса 03.09.2026 рамки не было ни одной, и понять,
   * про какую клетку спрашивают, было нельзя. Поле дописывается кодом сразу за
   * строкой, поэтому она кончается пробелом.
   */
  chessHintWhatSquareAt: { ru: 'Что стоит на клетке ', en: 'What is on square ' },
  chessHintWhereIs: { ru: 'Где {piece} {glyph}? Тапни клетку', en: 'Where is the {piece} {glyph}? Tap the square' },
  chessCfgPieces: { ru: 'фигур', en: 'pieces' },
  chessCfgExpose: { ru: 'показ', en: 'expose' },
  chessCfgBlindMoves: { ru: 'ходов вслепую', en: 'blind moves' },
  chessCfgQuizPick: { ru: 'вопрос «что здесь?»', en: '“what is here?” quiz' },
  chessCfgQuizLocate: { ru: 'вопрос «где фигура?»', en: '“where is it?” quiz' },
  yes: { ru: 'Да', en: 'Yes' },
  no: { ru: 'Нет', en: 'No' },
  teachChessBlindChunks: { ru: 'Запоминай связками, а не по клетке: пешечная цепь, король за своими пешками, ладья на открытой линии. Позиции из живых партий — связки в них есть всегда.', en: 'Remember in chunks, not square by square: a pawn chain, a king behind its pawns, a rook on an open file. The positions come from real games, so chunks are always there.' },
  teachChessBlindMove: { ru: 'Ход {n}: {piece} {from} → {to}. Обнови картинку в голове: на {from} теперь пусто, фигура стоит на {to}.', en: 'Move {n}: {piece} {from} → {to}. Update the picture in your head: {from} is now empty, the piece stands on {to}.' },
  teachChessBlindStayed: { ru: 'На {sq} — {piece}: фигура стоит здесь с самого показа, ходы её не трогали.', en: 'On {sq}: {piece}. It has stood there since the position was shown; no move touched it.' },
  teachChessBlindMoved: { ru: 'На {sq} — {piece}: фигура пришла сюда ходом {n}. Отвечай по последнему ходу фигуры, а не по первой картинке.', en: 'On {sq}: {piece}. It arrived with move {n}. Answer by the piece’s last move, not by the first picture.' },
  teachChessBlindCount: { ru: 'Сначала пример на счёт. Позицию держи картинкой, а не проговором — голова занята числами.', en: 'First a sum to check. Hold the position as a picture, not by reciting it: your head is busy with numbers.' },
  // «Найди ход» (шахматы, задача 04e0a67e): 12 приёмов Lichess, разбор по шагам
  findMove: { ru: 'Найди ход', en: 'Find the Move' },
  findMoveDesc: { ru: 'Позиция из живой партии: найдите ход, который выигрывает, — мат, фигуру или решающий удар. Двенадцать тактических приёмов, от незащищённой фигуры до мата в два хода.', en: 'A position from a real game: find the move that wins — a mate, a piece or a decisive blow. Twelve tactical motifs, from a hanging piece to mate in two.' },
  findMoveSeek: { ru: 'Найдите выигрыш', en: 'Find the win' },
  findMoveNewThemes: { ru: 'Новые приёмы', en: 'New motifs' },
  findMoveThemesOpen: { ru: 'Приём не назван — узнайте его сами', en: 'The motif is not named — recognise it yourself' },
  findMoveClean: { ru: 'Без подсказки: {n}', en: 'Without a hint: {n}' },
  fmHangingPiece: { ru: 'Незащищённая фигура', en: 'Hanging piece' },
  fmMateIn1: { ru: 'Мат в один ход', en: 'Mate in one' },
  fmFork: { ru: 'Вилка', en: 'Fork' },
  fmPin: { ru: 'Связка', en: 'Pin' },
  fmSkewer: { ru: 'Сквозной удар', en: 'Skewer' },
  fmDiscoveredAttack: { ru: 'Вскрытое нападение', en: 'Discovered attack' },
  fmDoubleCheck: { ru: 'Двойной шах', en: 'Double check' },
  fmTrappedPiece: { ru: 'Пойманная фигура', en: 'Trapped piece' },
  fmDeflection: { ru: 'Отвлечение', en: 'Deflection' },
  fmAttraction: { ru: 'Завлечение', en: 'Attraction' },
  fmMateIn2: { ru: 'Мат в два хода', en: 'Mate in two' },
  teachFmHangingPiece: { ru: 'Ищи фигуру соперника, которую никто не защищает: её можно просто забрать. Проверь каждое взятие — что бьёт и кто защищает.', en: 'Look for an enemy piece that nobody defends: you can simply take it. Check every capture — what attacks and who defends.' },
  teachFmMateIn1: { ru: 'Смотри на короля соперника: какие поля вокруг него свободны и кто их держит. Мат — шах, от которого не уйти, не закрыться и который не взять.', en: 'Look at the enemy king: which squares around it are free and who controls them. Mate is a check that cannot be escaped, blocked or captured.' },
  teachFmBackRankMate: { ru: 'Король за своими пешками заперт на последней горизонтали. Ладья или ферзь на эту горизонталь — и уйти некуда.', en: 'The king behind its own pawns is locked on the back rank. A rook or queen on that rank — and there is nowhere to go.' },
  teachFmFork: { ru: 'Одна фигура нападает сразу на две. Ищи поле, откуда твоя фигура бьёт две ценные цели, — соперник спасёт только одну.', en: 'One piece attacks two at once. Find a square from which your piece hits two valuable targets — the opponent can save only one.' },
  teachFmPin: { ru: 'Фигура соперника стоит на линии перед более ценной — королём или ферзём. Нападай на неё: уйти она не может.', en: 'An enemy piece stands on a line in front of a more valuable one — the king or queen. Attack it: it cannot move away.' },
  teachFmSkewer: { ru: 'Ценная фигура стоит на линии впереди менее ценной. Бей по линии: ценная уйдёт, и откроется та, что за ней.', en: 'A valuable piece stands on a line in front of a less valuable one. Strike along the line: the valuable one steps aside and exposes the one behind.' },
  teachFmDiscoveredAttack: { ru: 'Твоя фигура закрывает линию дальнобойной. Уйди ею с угрозой — и откроется второе нападение.', en: 'Your piece blocks the line of a long-range piece. Move it away with a threat — and a second attack is revealed.' },
  teachFmDoubleCheck: { ru: 'Шах сразу двумя фигурами: закрыться или взять нельзя, королю остаётся только уйти.', en: 'Check by two pieces at once: it cannot be blocked or captured — the king can only move.' },
  teachFmTrappedPiece: { ru: 'Фигуре соперника некуда отступить. Нападай на неё — и она пропадёт.', en: 'An enemy piece has no safe retreat. Attack it — and it is lost.' },
  teachFmDeflection: { ru: 'Защитник держит важное поле или фигуру. Отвлеки его — заставь уйти, и защищённое упадёт.', en: 'A defender guards a key square or piece. Deflect it — force it away, and what it guarded falls.' },
  teachFmAttraction: { ru: 'Заставь фигуру соперника, чаще всего короля, встать на плохое поле — обычно жертвой, — а следующим ходом накажи.', en: 'Lure an enemy piece, most often the king, onto a bad square — usually with a sacrifice — and punish it on the next move.' },
  teachFmMateIn2: { ru: 'Мат в два хода: первый ход не оставляет защиты — часто это шах или жертва. После любого ответа мат следующим ходом.', en: 'Mate in two: the first move leaves no defence — often a check or a sacrifice. After any reply, mate follows next move.' },
  teachFmMove: { ru: 'Ход {n}: {move} — {theme}.', en: 'Move {n}: {move} — {theme}.' },
  teachFmReply: { ru: 'Соперник отвечает {move}.', en: 'The opponent replies {move}.' },
  teachFmMate: { ru: 'Итог: мат.', en: 'Result: checkmate.' },
  teachFmGain: { ru: 'Итог: выигрыш материала — {n} в пешках.', en: 'Result: material gained — {n} in pawns.' },
  teachFmEdge: { ru: 'Итог: решающее преимущество — материал ещё равен, но позиция соперника рушится.', en: 'Result: a decisive advantage — material is still level, but the opponent’s position collapses.' },
  // «Шахматный пасьянс» (шахматы, задача 66b3d2ac): каждый ход — взятие, остаётся одна фигура
  solitaireChess: { ru: 'Шахматный пасьянс', en: 'Chess Solitaire' },
  solitaireChessDesc: { ru: 'Каждый ход — взятие, и бить можно любую фигуру. Оставьте на доске одну и не упритесь в тупик. 24 ступени: от трёх фигур до десяти, внутри — от лёгких досок к коварным.', en: 'Every move is a capture, and any piece can take any other. Leave a single piece on the board without running into a dead end. 24 steps: from three pieces to ten, from easy boards to tricky ones.' },
  solRule: { ru: 'Каждый ход — взятие. Оставьте одну фигуру', en: 'Every move captures. Leave one piece' },
  solPieces: { ru: 'Фигур: {n}', en: 'Pieces: {n}' },
  solStuck: { ru: 'Тупик: брать больше нечего', en: 'Dead end: nothing left to capture' },
  solClean: { ru: 'С первой попытки и без подсказки: {n}', en: 'First try, no hint: {n}' },
  teachSolRule: { ru: 'Правило одно: каждый ход — взятие. Цвета нет, бить можно любую фигуру, пешка бьёт по диагонали вверх. Цель — оставить одну фигуру. Тупик — когда фигур больше одной, а брать нечего.', en: 'There is one rule: every move is a capture. There are no colours, any piece can take any other, a pawn captures diagonally upwards. The goal is to leave one piece. A dead end is more than one piece and nothing to capture.' },
  teachSolPlan: { ru: 'Решай с конца: последней останется фигура «{piece}» — она сделает больше всего взятий. Фигуру, до которой достаёт только один охотник, снимай, пока он жив.', en: 'Solve from the end: the last one standing will be the {piece} — it makes the most captures. Take a piece that only one hunter can reach while that hunter is still alive.' },
  teachSolOnlyCapture: { ru: 'Ход {n}: {move}. Других взятий на доске нет.', en: 'Move {n}: {move}. There is no other capture on the board.' },
  teachSolOnlySafe: { ru: 'Ход {n}: {move}. Взятия есть и другие, но только это не ведёт в тупик.', en: 'Move {n}: {move}. There are other captures, but only this one avoids a dead end.' },
  teachSolLoneTarget: { ru: 'Ход {n}: {move}. До цели достаёт только эта фигура — бери, пока охотник на доске.', en: 'Move {n}: {move}. Only this piece can reach that one — take it while the hunter is still on the board.' },
  teachSolSurvivor: { ru: 'Ход {n}: {move}. Берёт фигура, которая останется последней: копи взятия у неё.', en: 'Move {n}: {move}. The capture goes to the piece that will remain last: pile the captures on it.' },
  teachSolSafe: { ru: 'Ход {n}: {move}. После этого взятия решение ещё есть.', en: 'Move {n}: {move}. After this capture a solution still exists.' },
  teachSolLast: { ru: 'Ход {n}: {move}. На доске одна фигура — решено.', en: 'Move {n}: {move}. One piece is left — solved.' },
  knightsQueens: { ru: 'Конь и ферзи', en: 'Knights & Queens' },
  knightsQueensDesc: { ru: 'Две классические задачи на одной доске. «Восемь ферзей»: расставьте ферзей так, чтобы никто никого не бил. «Обход конём»: проведите коня по всем полям, на каждом — по разу. У каждого режима своя лестница из 24 ступеней: от малых досок к 8×8 с дырами, препятствиями и единственным решением.', en: 'Two classic puzzles on one board. Eight Queens: place the queens so that none attacks another. Knight’s Tour: lead the knight over every square, each exactly once. Each mode has its own 24-step ladder: from small boards up to 8×8 with holes, obstacles and a single solution.' },
  chessTypeKnightsQueens: { ru: 'Головоломка · ферзи и конь', en: 'Puzzle · queens and knight' },
  kqModeQueens: { ru: 'Восемь ферзей', en: 'Eight Queens' },
  kqModeTour: { ru: 'Обход конём', en: 'Knight’s Tour' },
  kqQueensAbout: { ru: 'Касание ставит ферзя, повторное — снимает. Тёмные ферзи заданы и не снимаются, на поля с крестом ставить нельзя.', en: 'Tap to place a queen, tap again to remove it. Dark queens are given and stay put; squares with a cross are off limits.' },
  kqTourAbout: { ru: 'Касание поля с точкой — прыжок конём. Пройденные поля пронумерованы. С флажком — закончите на флажке.', en: 'Tap a dotted square to jump the knight there. Visited squares are numbered. If there is a flag, finish on it.' },
  kqQueensRule: { ru: 'Поставьте {n} ферзей — никто никого не бьёт', en: 'Place {n} queens — none may attack another' },
  kqTourRule: { ru: 'Обойдите конём все поля, каждое по разу', en: 'Visit every square with the knight, each once' },
  kqTourRuleEnd: { ru: 'Обойдите все поля и закончите на флажке', en: 'Visit every square and finish on the flag' },
  kqQueensCount: { ru: 'Ферзей: {k} из {n}', en: 'Queens: {k} of {n}' },
  kqTourCount: { ru: 'Полей: {k} из {n}', en: 'Squares: {k} of {n}' },
  kqQueensStuck: { ru: 'Ферзи бьют друг друга — переставьте', en: 'The queens attack each other — rearrange them' },
  kqTourStuck: { ru: 'Тупик: прыгать некуда', en: 'Dead end: nowhere to jump' },
  kqMistakeUnknown: { ru: 'Ошибку найти не удалось — попробуйте «Отменить»', en: 'Could not find the mistake — try Undo' },
  kqNoMistake: { ru: 'Ошибки нет: решение отсюда ещё есть', en: 'No mistake: a solution still exists from here' },
  teachKqQRule: { ru: 'Ферзь бьёт свой ряд, столбец и обе диагонали. Нужно {n} ферзей — значит, ровно по одному в каждом ряду и каждом столбце. Начинай с ряда, где меньше всего свободных полей: там меньше всего выбора.', en: 'A queen attacks its row, its column and both diagonals. You need {n} queens, so exactly one in every row and every column. Start with the row that has the fewest free squares: that is where you have the least choice.' },
  teachKqQOnly: { ru: 'Ряд {row}: свободное поле осталось одно — {cell}. Ставь.', en: 'Row {row}: only one free square is left — {cell}. Place it.' },
  teachKqQOnlySafe: { ru: 'Ряд {row}: свободных полей {k}, но только {cell} не ведёт в тупик — остальные отрезают последний ряд.', en: 'Row {row}: {k} free squares, but only {cell} avoids a dead end — the others cut off a later row.' },
  teachKqQSafe: { ru: 'Ряд {row}: из {k} свободных ставим на {cell} — решение отсюда ещё есть.', en: 'Row {row}: of {k} free squares we take {cell} — a solution still exists from here.' },
  teachKqQDone: { ru: 'Все ряды заняты, никто никого не бьёт — решено.', en: 'Every row is filled and no queen attacks another — solved.' },
  teachKqTRule: { ru: 'Конь ходит буквой «Г»: две клетки прямо и одну вбок. Обойти нужно {cells} полей. Главный приём — правило Варнсдорфа: прыгай туда, откуда потом меньше всего выходов. Края и углы — первыми, пока к ним есть вход.', en: 'The knight moves in an L: two squares straight and one to the side. You must visit {cells} squares. The key technique is Warnsdorff’s rule: jump where you will have the fewest exits afterwards. Edges and corners go first, while you can still reach them.' },
  teachKqTOnly: { ru: 'Прыжок {n}: {cell} — других прыжков нет.', en: 'Jump {n}: {cell} — there is no other jump.' },
  teachKqTForced: { ru: 'Прыжок {n}: {cell}. У этого поля остался один выход. Пропустишь — потом войдёшь в него только тупиком.', en: 'Jump {n}: {cell}. This square has only one exit left. Skip it now and later you can only enter it as a dead end.' },
  teachKqTWarnsdorff: { ru: 'Прыжок {n}: {cell} — оттуда меньше всего выходов ({k}). Правило Варнсдорфа: трудные поля — пока к ним есть путь.', en: 'Jump {n}: {cell} — it has the fewest exits ({k}). Warnsdorff’s rule: take the hard squares while there is still a way in.' },
  teachKqTSafe: { ru: 'Прыжок {n}: {cell} — обход отсюда ещё есть.', en: 'Jump {n}: {cell} — a tour still exists from here.' },
  teachKqTRest: { ru: 'Дальше — то же правило до конца: каждый раз туда, откуда меньше всего выходов.', en: 'From here on, the same rule to the end: each time, go where there are the fewest exits.' },
  teachKqTDone: { ru: 'Все поля пройдены — обход готов.', en: 'Every square is visited — the tour is complete.' },
  teachScholarsKing: { ru: 'Смотри на короля соперника: какие поля вокруг него заняты своими же фигурами и что уже бьёт рядом.', en: 'Look at the enemy king: which squares around it are blocked by its own pieces, and what already attacks nearby.' },
  teachScholarsMate: { ru: '{move} — мат: шах, от которого нет защиты. Королю некуда уйти, атакующую фигуру не взять, закрыться нечем.', en: '{move} is mate: a check with no defence. The king has nowhere to go, the attacker cannot be taken, nothing can block.' },
  teachScholarsThreatAsk: { ru: 'Грозит ли мат? Отдай в уме ход сопернику и проверь: есть ли у него мат в один ход?', en: 'Is mate threatened? Hand the move to your opponent in your head and check: do they have mate in one?' },
  teachScholarsThreatYes: { ru: 'Да: будь ход у соперника, {move} — и мат.', en: 'Yes: if it were their move, {move} would be mate.' },
  teachScholarsThreatNo: { ru: 'Нет: ни один ход соперника не ставит мат.', en: 'No: none of the opponent’s moves gives mate.' },
  teachScholarsDefendThreat: { ru: 'Сначала найди угрозу: соперник грозит матом {move}.', en: 'First find the threat: the opponent threatens mate with {move}.' },
  teachScholarsDefend: { ru: 'Защита {move}: после неё мата в один ход нет, и фигура не отдана зря.', en: 'Defence {move}: after it there is no mate in one, and no piece is given away.' },
  teachScholarsSacrifice: { ru: 'Жертва {move}: отдаём фигуру, чтобы вскрыть короля.', en: 'Sacrifice {move}: give up a piece to open the king.' },
  teachScholarsReply: { ru: 'Ответ соперника вынужден: {move}.', en: 'The opponent’s reply is forced: {move}.' },
  teachScholarsContinue: { ru: 'Дальше {move}: атака на короля продолжается без передышки.', en: 'Next {move}: the attack on the king goes on without a pause.' },
  chessBlindConfigDesc: { ru: 'Запомни позицию из реальной партии — фигуры замаскируются одинаковыми фишками. Держи в голове, какая фишка что, даже когда они ходят.', en: 'Memorize a position from a real game — the pieces get masked as identical tokens. Keep track of what each token is, even as they move.' },
  lspanConfigDesc: { ru: 'Слушай слова на изучаемом языке и повторяй их порядок по памяти. Слух + рабочая память.', en: 'Listen to words in your target language and recall them in order. Ear training + working memory.' },
  lspanLvlAuto: { ru: 'Ур. {n} — {s} слов на слух, растёт сам (больше слов → быстрее темп)', en: 'Lv {n} — {s} words by ear, grows with results (more words → faster pace)' },
  langToTrain: { ru: 'Какой язык учим', en: 'Language to train' },
  voiceMissing: { ru: 'Голос для этого языка не найден на устройстве — озвучка не сработает. Выбери другой язык.', en: 'No voice for this language found on the device — audio will not play. Pick another language.' },
  // ⚠️ Отдельно от voiceMissing нарочно: «нет голоса в системе» и «звук выключен»
  // лечатся по-разному, и одно сообщение на оба случая отправляет половину людей
  // ставить голос вместо того, чтобы тронуть тумблер.
  voiceSoundOff: { ru: 'Звук выключен, а это упражнение говорит. Включите звук в настройках.', en: 'Sound is off, and this exercise speaks. Turn sound on in settings.' },
  listeningPromptPlaying: { ru: 'Воспроизводится…', en: 'Playing audio…' },
  listeningPromptFailed: { ru: 'Задание не прозвучало. Нажмите на динамик, чтобы повторить.', en: 'The audio did not play. Tap the speaker to try again.' },
  clozeListenPhrase: { ru: "Прослушать фразу целиком", en: "Listen to the whole sentence" },
  srsAutoPronounce: { ru: "Произносить слова", en: "Speak words aloud" },
  srsAutoPronounceDesc: { ru: "Английский и испанский. В припоминании и печати — после ответа.", en: "English and Spanish. In recall and typing, words are spoken after you answer." },
  srsPronouncePrimary: { ru: "Только основной", en: "Primary language only" },
  srsPronounceBoth: { ru: "Оба языка", en: "Both languages" },
  voiceMissingLang: { ru: 'Голос для языка «{lang}» не найден на устройстве. Выбери другой язык.', en: 'No voice for “{lang}” found on this device. Pick another language.' },
  lspanListening: { ru: 'Слушай...', en: 'Listen...' },
  lspanWord: { ru: 'Слово', en: 'Word' },
  lspanMemorizeHint: { ru: 'Запоминай слова и их порядок — экран их не покажет', en: 'Memorize the words and their order — the screen will not show them' },
  lspanRecallTitle: { ru: 'Что ты услышал?', en: 'What did you hear?' },
  lspanRecallHint: { ru: 'Тапай услышанные слова В ТОМ ЖЕ ПОРЯДКЕ ({i}-е из {n})', en: 'Tap the words you heard IN THE SAME ORDER ({i} of {n})' },
  teachLspanOrder: { ru: 'Слова звучат по одному, на экране их нет. Нажмите услышанные в том же порядке: первое услышанное — первым.', en: 'The words are spoken one by one and never shown. Tap the ones you heard in the same order: the first word heard goes first.' },
  teachLspanOrderMiss: { ru: 'Верные слова не в том порядке — это ошибка, и раунд сразу кончается. За партию прощается одна ошибка.', en: 'The right words in the wrong order count as a mistake, and the round ends at once. One mistake per game is allowed.' },
  teachLspanSimilar: { ru: 'Позже рядом с услышанными встают похожие слова. Нажимайте услышанное, а не созвучное.', en: 'Later on, look-alike words appear next to the ones you heard. Tap the word you heard, not the one that sounds like it.' },
  pwEchoConfigDesc: { ru: 'Слушай выдуманное слово и выбери, как оно пишется. Тренирует фонологическую петлю — ключ к росту словаря.', en: 'Listen to a made-up word and pick its correct spelling. Trains the phonological loop — the key to vocabulary growth.' },
  pwEchoLvlAuto: { ru: 'Ур. {n} — растёт сам (длиннее слова → больше раундов)', en: 'Lv {n} — grows with results (longer words → more rounds)' },
  pwEchoUnsupportedNote: { ru: '中文 и हिन्दी пока не поддерживаются: для них нельзя честно собрать похожие варианты написания на слух.', en: '中文 and हिन्दी are not supported yet: sound-alike spelling options can’t be built fairly for those scripts.' },
  pwEchoPickSpelling: { ru: 'Выбери написание того, что услышал', en: 'Pick the spelling of what you heard' },
  replaySound: { ru: 'Ещё раз', en: 'Play again' },   // повтор ОЗВУЧКИ (playAgain уже занят перезапуском игры)
  phPairsConfigDesc: { ru: 'Слушай слово и выбери, что прозвучало — ship или sheep? Тренировка фонематического слуха.', en: 'Listen to the word and pick what you heard — ship or sheep? Trains phonemic hearing.' },
  phPairsLvlAuto: { ru: 'Ур. {n} — растёт сам: больше проб → все пары → без подсказок', en: 'Lv {n} — grows with results: more trials → all pairs → no visual hints' },
  phonemePairsShort: { ru: 'Фонемы: пары', en: 'Phoneme pairs' },
  phPairsPickHint: { ru: 'Что прозвучало? Выбери слово.', en: 'What did you hear? Pick the word.' },
  phPairsPlayed: { ru: 'Прозвучало: {w}', en: 'Played: {w}' },

  /**
   * СЕМЬ ИГР ИЗ ЛАБОРАТОРИИ, 19.08.2026. Ключи нужны КАРТОЧКЕ каталога и СПРАВКЕ «?»,
   * а не самим экранам: партию каждая из семи рисует своим словарём модуля
   * (`src/games/<игра>/core/i18n.ts`, ru+en). Исключение — «Одна линия»: её гейт
   * требует перевести шапку и подпись на `t()`, как только ключи заведены.
   *
   * ⚠️ Заводить ключ здесь — значит завести его И в десяти локалях
   * (`src/contexts/translations/*.ts`), иначе `i18n-coverage` роняет прогон.
   */
  pause: { ru: 'Глаза и дыхание', en: 'Eyes & breathing' },
  pauseDesc: { ru: 'Плюс лицо, осанка, расслабление и подвижность — короткая телесная пауза без оценок', en: 'Plus face, posture, relaxation and mobility — a short body pause with no scoring' },
  pauseIntroDesc: { ru: 'Выберите обстановку, минуты и что делать — приложение проведёт по шагам. Здесь ничего не измеряется и не оценивается: это отдых, а не проба.', en: 'Choose the setting, the minutes and what to practise — the app guides you step by step. Nothing here is measured or scored: this is rest, not a test.' },
  dotsConnect: { ru: 'Соедини точки', en: 'Dots Connect' },
  dotsConnectDesc: { ru: 'Соединяйте одинаковые точки непересекающимися путями и заполните всю сетку', en: 'Connect matching dots with non-crossing paths and fill the whole grid' },
  dotsConnectIntroDesc: {
    ru: 'Проведи пальцем от точки к её паре того же цвета — за пальцем потянется путь. Пути разных пар не пересекаются, и в конце на поле не должно остаться пустых клеток. Тренирует пространственное планирование.',
    en: 'Drag your finger from a dot to its partner of the same colour — a path follows your finger. Paths of different pairs never cross, and by the end no cell may stay empty. Trains spatial planning.',
  },

  oneLine: { ru: 'Одна линия', en: 'One Line' },
  oneLineDesc: { ru: 'Проведите одну непрерывную линию по всем рёбрам, не проходя ни одно дважды', en: 'Draw one continuous line across every edge without using any edge twice' },
  oneLineIntroDesc: {
    ru: 'Нажимайте вершины по очереди — линия пройдёт по ребру между ними. Проведите одну непрерывную линию по каждому ребру графа ровно один раз. В вершины можно возвращаться, а вот пройденное ребро использовать второй раз нельзя. Место, где линии пересеклись на экране, вершиной не является — повернуть там не получится. Тренирует планирование маршрута: почти каждый ход законен сам по себе, но заводит в тупик, из которого остаток рёбер уже не собрать. С уровнями растёт не скорость, а сам граф: больше вершин, треугольники-развилки, запутаннее раскладка, а подсказка допустимого старта исчезает после третьего уровня.',
    en: 'Tap the vertices one after another — the line runs along the edge between them. Draw one continuous line across every edge of the graph exactly once. You may revisit vertices, but an edge you have already used is spent. A place where two lines cross on screen is not a vertex — you cannot turn there. Trains route planning: nearly every move is legal on its own, yet many lead to a dead end from which the remaining edges cannot be collected. Levels grow the graph rather than the speed: more vertices, triangle branches, more tangled layouts, and the hint that marks a legal start disappears after level three.',
  },

  // ⚠️ facesNamesDesc короткое НАМЕРЕННО: оно стоит подписью на карточке каталога,
  // где длинный текст обрезается. Развёрнутое — в facesNamesIntroDesc.
  facesNames: { ru: 'Лица и имена', en: 'Faces & Names' },
  facesNamesDesc: { ru: 'Свяжи лицо с именем и фактом', en: 'Link a face to a name and a fact' },
  facesNamesIntroDesc: {
    ru: 'Запомни каждого человека: лицо, имя и факт о нём. Потом реши короткий пример. После него выбери лицо, которое видел, и вспомни имя; на уровнях выше — ещё и факт.\n\nАссоциативная память: запомните процедурный портрет, точное имя и факт о человеке, а потом восстановите каждую часть отдельно. Это тот самый бытовой провал «лицо помню, а как зовут — нет»: узнать лицо и достать привязанное к нему слово — разные способности, и вторая проседает первой.',
    en: 'Remember each person: the face, the name and a fact about them. Then solve a short sum. After that, pick the face you saw and recall the name; on higher levels, the fact too.\n\nAssociative memory: remember a procedural portrait, an exact name, and a fact about the person, then recall each part separately. This is the everyday failure “I know the face but not the name”: recognising a face and retrieving the word attached to it are different abilities, and the second one goes first.',
  },

  objectTracker: { ru: 'Трекер объектов', en: 'Object Tracker' },
  objectTrackerDesc: { ru: 'Следите за отмеченными объектами в движущейся группе и найдите их после остановки', en: 'Track marked objects in a moving group and identify them after motion stops' },
  objectTrackerIntroDesc: {
    ru: 'Тренирует динамическое внимание: запомните цели, удерживайте их в поле внимания во время движения и выберите после остановки.',
    en: 'Trains dynamic attention: memorize the targets, keep track of them during motion, and select them after they stop.',
  },

  navigator: { ru: 'Навигатор', en: 'Navigator' },
  navigatorDesc: { ru: 'Запоминайте маршруты, последовательности поворотов и направление к старту', en: 'Remember routes, turn sequences, and the direction back to the start' },
  navigatorIntroDesc: {
    ru: 'Сначала изучите маршрут на карте, затем повторите его кнопками направлений под полем — можно клавишами или движением пальца по полю. В других режимах вспомните повороты по порядку или укажите направление к старту. Тренирует пространственную память.',
    en: 'First study the route on the map, then repeat it with the direction buttons below the board — keys or a swipe across the board work too. In other modes, recall the turns in order or point to where the start is. Trains spatial memory.',
  },

  rhythmPitch: { ru: 'Ритм и высота', en: 'Rhythm & Pitch' },
  /*
   * 🎓 РАЗБОР «РИТМА И ВЫСОТЫ» (30.09.2026): в ритме держать темп, в высоте следить за линией. Тексты
   * стоят на замере генератора уровней 1–3 (ровный ряд без акцентов; «выше/ниже» из двух нот).
   */
  teachRpRhythmIntro: { ru: 'Держите ТЕМП, а не счёт: удары идут ровно, как шаги. Повторяйте рисунок в том же темпе.', en: 'Hold the TEMPO, not the count: the beats come evenly, like steps. Repeat the pattern at the same pace.' },
  teachRpListen: { ru: 'Послушайте ряд. Ударов в нём: {n}.', en: 'Listen to the row. Beats in it: {n}.' },
  teachRpEven: { ru: 'Промежутки между ударами одинаковые — стучите так же ровно, не спеша и не отставая.', en: 'The gaps between the beats are equal — tap just as evenly, neither rushing nor dragging.' },
  teachRpTap: { ru: 'Первый удар — сразу, дальше — в том же темпе. Послушайте ещё раз и отстучите про себя.', en: 'First beat right away, then keep the same pace. Listen once more and tap along in your head.' },
  teachRpRhythmDone: { ru: 'Так и играйте: поймали темп — держите его, а не пересчитывайте удары.', en: 'Play it the same way: catch the tempo and hold it instead of counting beats.' },
  teachRpPitchIntro: { ru: 'Сравнивайте каждую ноту с предыдущей: выше она или ниже. Держите в голове линию, а не сами ноты.', en: 'Compare each note with the one before: higher or lower? Keep the line in your head, not the notes themselves.' },
  teachRpListenTones: { ru: 'Послушайте ноты подряд. Их здесь: {n}.', en: 'Listen to the notes in a row. There are {n} here.' },
  teachRpHigher: { ru: 'Вторая нота выше первой — линия идёт вверх.', en: 'The second note is higher than the first — the line goes up.' },
  teachRpLower: { ru: 'Вторая нота ниже первой — линия идёт вниз.', en: 'The second note is lower than the first — the line goes down.' },
  teachRpPitchDone: { ru: 'Так и отвечайте: слушайте, куда пошла линия от первой ноты — вверх или вниз.', en: 'Answer the same way: listen to where the line goes from the first note — up or down.' },
  rhythmPitchDesc: { ru: 'Повторяйте ритмы и запоминайте последовательности высот — на слух, без микрофона', en: 'Echo rhythms and remember pitch sequences — by ear, no microphone' },
  rhythmPitchIntroDesc: {
    ru: 'Сначала короткая калибровка: четыре сигнала, по которым игра узнаёт задержку вашего устройства и громкость. Дальше уровни чередуются: в «эхе ритма» нужно повторить услышанный рисунок ударов в том же времени, в «пути высоты» — определить, выше или ниже второй звук, а затем восстановить последовательность из низких, средних и высоких тонов. Слов в задании нет вовсе, поэтому язык не влияет на сложность. Тренирует слуховую рабочую память и чувство времени. Нужен звук: наушники или колонка.',
    en: 'A short calibration comes first: four pulses let the game learn your device latency and volume. Then levels alternate: Rhythm Echo asks you to repeat the beat pattern you heard at the same timing, Pitch Path asks whether the second tone was higher or lower and later to rebuild a sequence of low, mid and high tones. There are no words at all, so language does not change the difficulty. Trains auditory working memory and a sense of timing. Sound is required: headphones or a speaker.',
  },

  memoryPalace: { ru: 'Дворец памяти', en: 'Memory Palace' },
  memoryPalaceDesc: { ru: 'Разложите предметы по маршруту и вспомните их вперёд и в обратном порядке', en: 'Place items along a route and recall them forward and in reverse' },
  memoryPalaceIntroDesc: {
    ru: 'Тренирует метод мест: изучите маршрут, свяжите каждый предмет с местом и восстановите их по местам в обе стороны.',
    en: 'Trains the method of loci: study a route, tie each item to a place, and recall them by location in both directions.',
  },

  // ── ЦЕЛЬ ДНЯ (карточка на главном экране) ──────────────────────────────────
  // Своими словами человека, а не наши цитаты: замысел — в шапке
  // src/services/dailyGoal.ts, показ — src/components/DailyGoalCard.tsx.
  // ⚠️ dayGoalTodayLine намеренно БЕЗ прошедшего времени («сегодня ты хотел»):
  // по-русски оно склоняется по роду, а приложение семейное — Валя прочитала бы
  // мужской род о себе. Именительный оборот работает у всех.
  dayGoalTitle: { ru: 'Зачем сегодня', en: 'Why today' },
  dayGoalAsk: { ru: 'Ради чего сегодня?', en: 'What is today for?' },
  dayGoalAskHint: { ru: 'Одна строка своими словами — зачем тебе сегодняшняя тренировка. Её видишь только ты.', en: 'One line in your own words: what today’s training is for. Only you see it.' },
  dayGoalPlaceholder: { ru: 'Своими словами', en: 'In your own words' },
  dayGoalSave: { ru: 'Запомнить', en: 'Keep it' },
  dayGoalExamplesTitle: { ru: 'Так это может звучать:', en: 'It can sound like this:' },
  dayGoalExample1: { ru: 'не путать имена на встрече', en: 'not mixing up names at the meeting' },
  dayGoalExample2: { ru: 'держать счёт в уме на кассе', en: 'doing the sums in my head at the till' },
  dayGoalExample3: { ru: 'не терять мысль на середине фразы', en: 'not losing the thread mid-sentence' },
  dayGoalTodayLine: { ru: 'Твоя цель на сегодня:', en: 'Your goal for today:' },
  dayGoalRounds: { ru: 'Партий к ней сегодня: {n}', en: 'Rounds toward it today: {n}' },
  dayGoalRoundsNone: { ru: 'Партий сегодня пока нет', en: 'No rounds yet today' },
  dayGoalReview: { ru: 'Как вышло?', en: 'How did it go?' },
  dayGoalYes: { ru: 'Получилось', en: 'Did it' },
  dayGoalNo: { ru: 'Не сегодня', en: 'Not today' },
  dayGoalDoneNote: { ru: 'Отмечено. Завтра спросим снова.', en: 'Noted. We’ll ask again tomorrow.' },
  dayGoalMissedNote: { ru: 'Бывает. Цель никуда не делась — завтра тоже день.', en: 'That happens. The goal is still there — tomorrow is a day too.' },
  // ⚠️ Награда показывается ПОСЛЕ ответа и только у достигнутой цели: суммы на кнопках
  // исхода нет намеренно (запрет 4 в шапке DailyGoalCard.tsx). У «не сегодня» разговора
  // о деньгах нет вовсе — упоминание упущенного и было бы штрафом за честность.
  dayGoalRewardNote: { ru: '+{n} ⭐ за достигнутую цель', en: '+{n} ⭐ for the goal you reached' },
  dayGoalRewardNeedsRound: { ru: 'Очки за цель начисляют в день, когда были партии.', en: 'Goal points come on a day with rounds played.' },
  dayGoalCloseA11y: { ru: 'Убрать карточку цели на сегодня', en: 'Hide the goal card for today' },

  /**
   * ДОСКА ВСТАЛА — И СТРОКА НАЗЫВАЕТ ТОЛЬКО ТО, ЧТО ДЕЙСТВИТЕЛЬНО ВОЗМОЖНО.
   *
   * 🔴 `mahjongNoPairs` (выше) звал в две кнопки сразу и оставался единственным
   * текстом на все случаи. На 15+ уровне перетасовка одна, отмен три, а лента
   * отмены обнуляется самой перетасовкой — то есть обе названные кнопки могли
   * быть погашены. Замер 05.09.2026 (200 партий на уровень, случайный разбор):
   * без единого выхода заканчиваются 2 % партий на 20 уровне, 12 % на 25-м,
   * 26 % на 40-м. Какой из четырёх текстов показать, решает `mahjongStuckKey`
   * (`src/games/mahjong/stuck.ts`) — тем же кодом, что и набор кнопок.
   */
  mahjongStuckShuffle: {
    ru: 'Доступных пар нет — доска встала. Перемешай.',
    en: 'No pairs available — the board is stuck. Shuffle.',
  },
  mahjongStuckUndo: {
    ru: 'Доступных пар нет — доска встала. Отмени ход.',
    en: 'No pairs available — the board is stuck. Undo a move.',
  },
  mahjongStuckRestart: {
    ru: 'Доступных пар нет, перемешать и отменить нечем. Уровень придётся начать заново.',
    en: 'No pairs left, nothing to shuffle or undo. This level has to be restarted.',
  },
  mahjongRestartLevel: { ru: 'Начать уровень заново', en: 'Restart the level' },
  // «Поиск» и «Счёт» — подписи нативных экранов: спринт, быстрый счёт, состав числа (задача 4b6f863e, 02.10.2026)
  sprintReadyHint: { ru: '{n} секунд на счёт — считай как можно больше', en: '{n} seconds — solve as many as you can' },
  sprintResultWin: { ru: 'Уровень взят: верных {correct}, очков {score}, лучшая серия {streak}', en: 'Level cleared: {correct} correct, {score} points, best streak {streak}' },
  sprintResultFail: { ru: 'Верных {correct} — нужно {need}', en: '{correct} correct — you need {need}' },
  qcIntro: { ru: 'Точки вспыхнут на мгновение — назови, сколько их', en: 'The dots flash for an instant — say how many there were' },
  qcHold: { ru: 'Держи число в уме', en: 'Keep the number in mind' },
  qcResultWin: { ru: 'Уровень взят: {p}% верных', en: 'Level cleared: {p}% correct' },
  qcResultFail: { ru: 'Верных {p}% — нужно {need}%', en: '{p}% correct — you need {need}%' },
  qcWas: { ru: 'было {n}', en: 'there were {n}' },
  qcOwnColorHint: { ru: 'Считай только точки такого цвета:', en: 'Count only dots of this color:' },
  nbResultWin: { ru: 'Уровень взят: верно {hits}, ошибок {errors}', en: 'Level cleared: {hits} correct, {errors} errors' },
  nbResultFail: { ru: 'Ошибок {errors} — можно не больше {max}', en: '{errors} errors — at most {max} allowed' },
  nbPickChips: { ru: 'выбери фишки', en: 'pick the chips' },
  nbCollected: { ru: 'собрано: {sum}', en: 'total: {sum}' },
  // «Поиск» и «Счёт» — подписи нативных экранов: маджонг, OSpan, трекер объектов (задача 4b6f863e, 02.10.2026)
  mjShufflesLeft: { ru: 'Перетасовки', en: 'Shuffles' },
  mjCleared: { ru: 'Доска разобрана, ошибок {errors}', en: 'Board cleared, {errors} errors' },
  mjTimeUp: { ru: 'Время вышло: на доску было {limit}', en: 'Time’s up: the board allowed {limit}' },
  mjTileA11y: { ru: 'плитка {face}', en: 'tile {face}' },
  mjTileFreeA11y: { ru: 'плитка {face}, свободна', en: 'tile {face}, free' },
  mjTileHidden: { ru: 'скрыта', en: 'hidden' },
  ospanExample: { ru: 'например {x}', en: 'e.g. {x}' },
  ospanResultWin: { ru: 'Уровень взят: все буквы по порядку ({n})', en: 'Level cleared: all {n} letters in order' },
  ospanResultFail: { ru: 'Промахов {n} — уровень берётся только за чистое вспоминание', en: '{n} slips — a level counts only with a perfect recall' },
  ospanRecallPrompt: { ru: 'Назови буквы по порядку — их {n}', en: 'Name the letters in order — there are {n}' },
  ospanYouSaid: { ru: 'ты назвал: {x}', en: 'you entered: {x}' },
  trkPreview: { ru: 'Запомни отмеченные шарики — их {n}', en: 'Remember the marked balls: {n}' },
  trkMoving: { ru: 'Следи за ними взглядом', en: 'Follow them with your eyes' },
  trkSelect: { ru: 'Отметь те, за которыми следил', en: 'Mark the ones you followed' },
  trkResultWin: { ru: 'Верно {hits} из {total}, лишних {extra}', en: '{hits} of {total} correct, {extra} extra' },
  trkResultFail: { ru: 'Верно {hits} из {total}, лишних {extra} — уровень не взят', en: '{hits} of {total} correct, {extra} extra — level not cleared' },
  trkTargets: { ru: 'Целей', en: 'Targets' },
  trkGentle: { ru: 'Щадящий режим', en: 'Gentle mode' },
  trkBallA11y: { ru: 'шарик {n}', en: 'ball {n}' },
  trkA11yTarget: { ru: 'цель', en: 'target' },
  trkA11yChosen: { ru: 'выбран', en: 'selected' },
  trkA11yWasTarget: { ru: 'была целью', en: 'was a target' },
  // «Поиск» и «Счёт» — подписи нативных экранов: математическая шкала, таблица Шульте (задача 4b6f863e, 02.10.2026)
  schulteGridSize: { ru: 'Поле {n}×{n}', en: 'Grid {n}×{n}' },
  schulteResultWin: { ru: 'Таблица собрана за {t}, ошибок {errors}', en: 'Table done in {t}, {errors} errors' },
  schulteResultFail: { ru: 'Ошибок {errors} — больше {max}, уровень не засчитан', en: '{errors} errors — more than {max}, level not counted' },
  schulteResultTimeUp: { ru: 'Время вышло: на таблицу было {limit}', en: 'Time’s up: the table allowed {limit}' },
  schulteRuleNumFwd: { ru: 'Ищи числа по порядку', en: 'Find the numbers in order' },
  schulteRuleNumBack: { ru: 'Ищи числа в обратном порядке', en: 'Find the numbers in reverse order' },
  schulteRuleNumCenter: { ru: 'Ищи числа от центра наружу', en: 'Find the numbers from the center outward' },
  schulteRuleLetFwd: { ru: 'Ищи буквы по порядку', en: 'Find the letters in order' },
  schulteRuleLetBack: { ru: 'Ищи буквы в обратном порядке', en: 'Find the letters in reverse order' },
  schulteRuleLetCenter: { ru: 'Ищи буквы от центра наружу', en: 'Find the letters from the center outward' },
  schulteRuleMixFwd: { ru: 'Ищи число и букву по очереди, по порядку', en: 'Find a number, then a letter, in turn, in order' },
  schulteRuleMixBack: { ru: 'Ищи число и букву по очереди, в обратном порядке', en: 'Find a number, then a letter, in turn, in reverse order' },
  schulteRuleMixCenter: { ru: 'Ищи число и букву по очереди, от центра наружу', en: 'Find a number, then a letter, in turn, from the center outward' },
  schulteSurpriseStart: { ru: 'С чего начинать — скажем после показа поля', en: 'Where to start — we’ll tell you once the grid is shown' },
  schulteCollected: { ru: 'Таблица собрана', en: 'Table complete' },
  schulteFind: { ru: 'Ищи: {x}', en: 'Find: {x}' },
  sliderPromptSigned: { ru: 'Верх — плюс, низ — минус. Какова площадь со знаком?', en: 'Above is plus, below is minus. What is the signed area?' },
  sliderPromptArea: { ru: 'Какова площадь под графиком?', en: 'What is the area under the graph?' },
  sliderPromptWhere: { ru: 'Где примерно находится результат?', en: 'Where is the result, roughly?' },
  sliderTrialValue: { ru: 'проба', en: 'practice' },
  hudAccuracy: { ru: 'Точность', en: 'Accuracy' },
  sliderOutside: { ru: 'За пределами 10%', en: 'Off by 10%+' },
  sliderNudgeLeft: { ru: 'Точнее влево', en: 'Nudge left' },
  sliderNudgeRight: { ru: 'Точнее вправо', en: 'Nudge right' },
  sliderResultWin: { ru: 'Уровень взят: точность {p}%', en: 'Level cleared: {p}% accuracy' },
  sliderResultFail: { ru: 'Точность {p}% — нужно {need}%', en: '{p}% accuracy — you need {need}%' },
  sliderFeedback: { ru: 'Точный ответ {a} · ваша оценка {e} · ошибка {p}% ширины шкалы', en: 'Exact answer {a} · your estimate {e} · error {p}% of the scale width' },
  sliderStartGame: { ru: 'Начать партию', en: 'Start the game' },
  sliderNextQuestion: { ru: 'Следующее задание', en: 'Next question' },
  sliderReleaseHint: { ru: 'Отпусти — засчитаю через {n} с', en: 'Let go — it counts in {n} s' },
  sliderPlaceHint: { ru: 'Поставь маркер туда, где ответ', en: 'Put the marker where the answer is' },
  sliderAutoConfirmHint: { ru: 'Автоподтверждение через {n} с после движения', en: 'Auto-confirm {n} s after last move' },
  sliderConfirm: { ru: 'Подтвердить', en: 'Confirm' },
  sliderDragOrTap: { ru: 'Потяни или нажми на шкалу', en: 'Drag or tap the ruler' },
  sliderError: { ru: 'Ошибка', en: 'Error' },
  sliderExactAnswer: { ru: 'Точный ответ', en: 'Exact answer' },
  sliderYourAnswer: { ru: 'Твой ответ', en: 'Your answer' },
  sliderTrainingNote: { ru: 'Тренировка — эта попытка не сохраняется', en: 'Practice — this try isn’t saved' },
  sliderMarkerA11y: { ru: 'маркер, оценка {x}', en: 'marker, estimate {x}' },
  // «Счёт» — подписи нативного экрана «Паттерны» (задача 4b6f863e, 02.10.2026)
  patResultWin: { ru: 'Уровень взят: {p}% верных, звёзд {stars}', en: 'Level cleared: {p}% correct, {stars} stars' },
  languageTrailLoadError: { ru: "Не удалось открыть тропу.", en: "Could not open the trail." },
  languageTrailMarket: { ru: "Рынок", en: "Market" },
  languageTrailResume: { ru: "Продолжить", en: "Continue" },
  languageTrailSaveError: { ru: "Не удалось сохранить ход. Попробуйте ещё раз.", en: "Progress could not be saved. Try again." },
  languageTrailSortHint: { ru: "Выбери категорию слова.", en: "Sort the word into a category." },
  languageTrailTranslation: { ru: "Подсказка: перевод", en: "Translation clue" },
  // >>> SCREEN_STRINGS
};

/** Standalone-резолвер для кода вне React-дерева: сервисы (reminders, cosmetics)
 *  и AppErrorBoundary (стоит СНАРУЖИ провайдеров — хук недоступен).
 *  Та же цепочка фолбэков, что у t(): инлайн → overlay → EN → RU → key.
 *  Неизвестный lang безопасно падает на EN. */
export function translateFor(lang: string, key: string): string {
  const L = lang as Language;
  const beta = betaCaption(lang, key);
  if (beta) return beta;
  const translation = translations[key];
  if (translation) {
    return translation[L] ?? OVERLAYS[L]?.[key] ?? translation.en ?? translation.ru ?? key;
  }
  return OVERLAYS[L]?.[key] ?? key;
}

interface LanguageContextType {
  language: Language;
  /** AsyncStorage/URL language has been resolved; autostart games must wait for this. */
  ready: boolean;
  setLanguage: (lang: Language) => void;
  t: (key: string) => string;
}

const LanguageContext = createContext<LanguageContextType | undefined>(undefined);

export function LanguageProvider({ children }: { children: React.ReactNode }) {
  const [language, setLanguageState] = useState<Language>('en'); // база — English
  const [ready, setReady] = useState(false);

  useEffect(() => {
    loadLanguage();
  }, []);

  const loadLanguage = async () => {
    try {
      // ?lang=<code> (embed-контракт с promo-сайтом): страница передаёт язык
      // статьи, iframe открывается на нём. Приоритет над стораджем, но БЕЗ
      // записи — выбор пользователя в основном /play не перетираем.
      if (typeof window !== 'undefined') {
        try {
          const urlLang = new URLSearchParams(window.location.search).get('lang');
          if (urlLang && LANG_CODES.includes(urlLang)) {
            setLanguageState(urlLang as Language);
            return;
          }
        } catch {}
      }
      const savedLang = await AsyncStorage.getItem('language');
      if (savedLang && LANG_CODES.includes(savedLang)) {
        setLanguageState(savedLang as Language);
      } else {
        // v1.22.0: нет сохранённого → определяем язык системы (база — EN).
        const sys = (typeof navigator !== 'undefined' && navigator.language
          ? navigator.language : 'en').slice(0, 2).toLowerCase();
        setLanguageState((LANG_CODES.includes(sys) ? sys : 'en') as Language);
      }
    } catch (error) {
      console.error('Error loading language:', error);
    } finally {
      setReady(true);
    }
  };

  const setLanguage = async (lang: Language) => {
    setLanguageState(lang);
    try {
      await AsyncStorage.setItem('language', lang);
    } catch (error) {
      console.error('Error saving language:', error);
    }
  };

  const t = (key: string): string => translateFor(language, key);

  return (
    <LanguageContext.Provider value={{ language, ready, setLanguage, t }}>
      {children}
    </LanguageContext.Provider>
  );
}

export function useLanguage() {
  const context = useContext(LanguageContext);
  if (context === undefined) {
    throw new Error('useLanguage must be used within a LanguageProvider');
  }
  return context;
}
