/**
 * Onboarding for first-time users.
 * Sets psygames_onboarded=true on completion.
 * v1.107.0: динамическое число игр (не хардкод), слайд «Вызов дня», запрос
 * уведомлений (натив), финал ведёт к действию — первая зарядка или вызов дня.
 */

import React, { useEffect, useMemo, useRef, useState } from 'react';
import { ActivityIndicator, Image, ScrollView, View, Text, StyleSheet, TouchableOpacity, useWindowDimensions, Platform } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { useLocalSearchParams, useRouter, Redirect } from 'expo-router';
import { isWebDemo } from '@/src/services/buildTarget';
import { Ionicons } from '@expo/vector-icons';
import { LinearGradient } from 'expo-linear-gradient';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { useTheme } from '@/src/contexts/ThemeContext';
import { useLanguage } from '@/src/contexts/LanguageContext';
import { isRTLLang } from '@/src/services/rtl';
import { useProfile } from '@/src/contexts/ProfileContext';
import { useWarmup } from '@/src/contexts/WarmupContext';
import { PUBLIC_GAME_COUNT, SELECTABLE_PROFILES } from '@/src/constants/profiles';
import { getTodayChallenge, challengeToParams, setPendingChallenge } from '@/src/services/daily-challenge';
import { requestReminderPermission, applyReminders, saveReminderSettings, DEFAULT_REMINDERS } from '@/src/services/reminders';
import { gameThumb } from '@/src/constants/gameThumbs';
import { a11yDecor } from '@/src/services/a11y';
import { getOnboardingGames, hasPickedOnboarding, markOnboardingPicked } from '@/src/services/onboarding';
import { pickGames, type PickerAnswers } from '@/src/services/gamePicker';
import { assetUri, postScreenModel, registerScreenActions } from '@/src/services/hostScreens';

// Играбельные игры = всё, кроме карточек-хабов (внутри них скрытые подигры).
// Список хабов выводится из каталога: раньше он был выписан здесь поимённо и при
// появлении третьего хаба обещал бы на одно упражнение больше, чем есть.
/**
 * ⚠️ ЧИСЛО БЕРЁТСЯ ИЗ ОДНОГО ИСТОЧНИКА, А НЕ СЧИТАЕТСЯ ЗАНОВО. Правило жило в трёх
 * местах разом — здесь, в профилях и в гейте витрины, — и 22.08.2026 разошлось:
 * профили перестали считать песочницу, а экран и гейт продолжали. Покупатель
 * увидел бы одно число в магазине и другое при запуске.
 */
const GAME_COUNT = PUBLIC_GAME_COUNT;

interface Slide {
  emoji: string;
  gradient: [string, string];
  titleKey: string;   // ключи словаря LanguageContext (onbSlide*Title/Body) — рендер через t()
  bodyKey: string;    // {n} в onbSlideWelcomeBody подставляется .replace() при рендере
  kind?: 'notifications' | 'final';
}

/** Три вопроса подбора: ось ответа + ключи текста вопроса и трёх вариантов. */
/** Три вопроса подбора. Выгружается и в модель Dart (`flutter-onboarding-asset-fresh`). */
export const QUIZ: { axis: keyof PickerAnswers; qKey: string; opts: [string, string, string] }[] = [
  { axis: 'mood', qKey: 'onbQuizMood', opts: ['onbQuizMood0', 'onbQuizMood1', 'onbQuizMood2'] },
  { axis: 'time', qKey: 'onbQuizTime', opts: ['onbQuizTime0', 'onbQuizTime1', 'onbQuizTime2'] },
  { axis: 'taste', qKey: 'onbQuizTaste', opts: ['label_words', 'onbQuizTaste1', 'onbQuizTaste2'] },
];

/** Слайды обучения. Слайд уведомлений — только вне веба (`Platform.OS`). */
export const SLIDES: Slide[] = [
  { emoji: '🧠', gradient: ['#7c3aed', '#ec4899'], titleKey: 'onbSlideWelcomeTitle', bodyKey: 'onbSlideWelcomeBody' },
  { emoji: '⚡', gradient: ['#fbbf24', '#f59e0b'], titleKey: 'onbSlideWarmupTitle', bodyKey: 'onbSlideWarmupBody' },
  { emoji: '🎲', gradient: ['#ef4444', '#f97316'], titleKey: 'onbSlideChallengeTitle', bodyKey: 'onbSlideChallengeBody' },
  { emoji: '🎯', gradient: ['#7c3aed', '#ec4899'], titleKey: 'onbSlideAssessTitle', bodyKey: 'onbSlideAssessBody' },
  { emoji: '👤', gradient: ['#22c55e', '#0d9488'], titleKey: 'onbSlideProfilesTitle', bodyKey: 'onbSlideProfilesBody' },
  { emoji: '☁️', gradient: ['#3b82f6', '#1e40af'], titleKey: 'onbSlideDataTitle', bodyKey: 'onbSlideDataBody' },
  // Уведомления — только натив (на web/desktop expo-notifications = no-op)
  ...(Platform.OS !== 'web' ? [{
    emoji: '🔔',
    gradient: ['#8b5cf6', '#6366f1'] as [string, string],
    titleKey: 'onbSlideRemindTitle',
    bodyKey: 'onbSlideRemindBody',
    kind: 'notifications' as const,
  }] : []),
  { emoji: '🚀', gradient: ['#ef4444', '#f97316'], titleKey: 'onbSlideGoTitle', bodyKey: 'onbSlideGoBody', kind: 'final' as const },
];

export default function OnboardingScreen() {
  // Web-demo: экран недоступен — только демо-лендинг и игры. Гейт статичен (build-time
  // флаг) и живёт ОБЁРТКОЙ: ранний return до хуков ломал правило rules-of-hooks для
  // всего файла — шестнадцать ошибок висели в долге храповика с самого появления гейта.
  if (isWebDemo()) return <Redirect href="/" />;
  return <OnboardingInner />;
}

function OnboardingInner() {
  const router = useRouter();
  const { colors } = useTheme();
  const { t, language } = useLanguage();
  const { profile } = useProfile();
  const params = useLocalSearchParams<{ tutorial?: string | string[] }>();
  const warmup = useWarmup();
  const { width } = useWindowDimensions();
  const [step, setStep] = useState(0);
  const [busy, setBusy] = useState(false);
  const tutorialMode = Array.isArray(params.tutorial)
    ? params.tutorial.includes('1')
    : params.tutorial === '1';
  const [pickerReady, setPickerReady] = useState(tutorialMode);
  const pickerGames = useMemo(() => getOnboardingGames(), []);
  /**
   * ТЕСТ-ПОДБОР (идея Валентины 1cd2d132, одобрено Денисом 28.08): три вопроса —
   * настроение / время / склонность — и три игры «под себя» вместо слепого выбора
   * из каталога. Ответы копятся частично; скоринг — чистый сервис gamePicker
   * (гоняется тестом по всем 27 сочетаниям), экран только рисует.
   */
  const [quiz, setQuiz] = useState<Partial<PickerAnswers>>({});
  const quizDone = quiz.mood !== undefined && quiz.time !== undefined && quiz.taste !== undefined;
  const recommended = useMemo(
    () => (quizDone ? pickGames(quiz as PickerAnswers) : null),
    [quiz, quizDone],
  );
  const recProfile = recommended ? SELECTABLE_PROFILES.find((p) => p.id === recommended.profileId) : null;

  useEffect(() => {
    if (tutorialMode) { setPickerReady(true); return; }
    let active = true;
    hasPickedOnboarding(profile.id)
      .then((picked) => {
        if (!active) return;
        if (picked) router.replace('/' as any);
        else setPickerReady(true);
      })
      .catch(() => { if (active) setPickerReady(true); });
    return () => { active = false; };
  }, [profile.id, router, tutorialMode]);

  const slide = SLIDES[step];
  const isLast = step === SLIDES.length - 1;
  const containerW = Math.min(width - 32, 480);
  const todayChallenge = useMemo(() => getTodayChallenge(), []);
  const canWarmup = !!profile?.warmup_enabled;

  const markOnboarded = async () => {
    try { await AsyncStorage.setItem('psygames_onboarded', 'true'); } catch {}
  };

  const finish = async () => {
    await markOnboarded();
    router.replace('/' as any);
  };

  // Финальная CTA: профиль с зарядкой → первая зарядка; FREE → ГЛАВНАЯ (каталог игр).
  // v1.124.0: FREE больше НЕ кидается сразу в Вызов дня — репорт «неудачно для знакомства,
  // лучше сразу дать осмотреться». Вызов дня остаётся доступен карточкой на главной.
  const startAction = async () => {
    if (busy) return;
    setBusy(true);
    await markOnboarded();
    if (canWarmup) {
      router.replace('/' as any);
      warmup.startWarmup(5);
    } else {
      router.replace('/' as any);
    }
  };

  const enableReminders = async () => {
    if (busy) return;
    setBusy(true);
    try {
      const granted = await requestReminderPermission();
      if (granted) {
        const s = { ...DEFAULT_REMINDERS, morning: true };
        await saveReminderSettings(s);
        await applyReminders(s, language);
      }
    } catch {}
    setBusy(false);
    setStep((s) => s + 1);
  };

  const next = () => {
    if (isLast) finish();
    else setStep((s) => s + 1);
  };

  const skip = () => finish();

  const chooseGame = async (game: (typeof pickerGames)[number]) => {
    if (busy) return;
    setBusy(true);
    try { await markOnboardingPicked(profile.id); } catch {}
    router.replace({
      pathname: game.route as any,
      params: { auto: '1', diff: 'easy' },
    } as any);
  };

  const skipPicker = async () => {
    if (busy) return;
    setBusy(true);
    try { await markOnboardingPicked(profile.id); } catch {}
    router.replace('/' as any);
  };

  /** Одна карточка игры — и для ручного выбора, и для результатов подбора. */
  const renderGameCard = (game: (typeof pickerGames)[number]) => {
    const thumb = gameThumb(game.id);
    return (
      <TouchableOpacity
        key={game.id}
        accessibilityRole="button"
        accessibilityLabel={`${t(game.nameKey)}. ${t(game.skillKey)}`}
        activeOpacity={0.84}
        disabled={busy}
        onPress={() => chooseGame(game)}
        style={styles.pickerCard}
      >
        <LinearGradient colors={game.gradient as [string, string]} style={styles.pickerGradient}>
          {thumb && <Image {...a11yDecor} source={thumb} resizeMode="cover" style={styles.pickerThumb} />}
          <View style={styles.pickerShade} pointerEvents="none" />
          <View style={styles.pickerIcon}>
            <Ionicons name={game.icon as any} size={25} color="#fff" />
          </View>
          <View style={styles.pickerCopy}>
            <Text style={styles.pickerGameName} numberOfLines={1}>{t(game.nameKey)}</Text>
            <Text style={styles.pickerSkill} numberOfLines={1}>{t(game.skillKey)}</Text>
            <Text style={styles.pickerDesc} numberOfLines={2}>{t(game.descKey)}</Text>
          </View>
          <Ionicons name={isRTLLang(language) ? 'chevron-back' : 'chevron-forward'} size={25} color="#fff" />
        </LinearGradient>
      </TouchableOpacity>
    );
  };

  const isNotif = slide.kind === 'notifications';
  const isFinal = slide.kind === 'final';
  const mainLabel = isNotif
    ? t('onbEnableReminders')
    : isFinal
      ? (canWarmup ? t('onbStartFirstWarmup') : t('onbPlayDailyChallenge'))
      : t('onbNext');
  const onMainPress = isNotif ? enableReminders : isFinal ? startAction : next;
  const onSecondary = isNotif ? next : finish;

  /**
   * 🔴 ПОД ОБОЛОЧКОЙ ЗНАКОМСТВО РИСУЕТ FLUTTER (задача a8aa91e0, `services/hostScreens.ts`).
   * Подбор (три вопроса → три игры, `pickGames`), список игр знакомства, слайды обучения, отметки
   * «знакомство пройдено» и переходы остаются здесь; модель — готовые тексты, цвета и картинки.
   */
  const card = (game: (typeof pickerGames)[number]) => ({
    id: game.id, name: t(game.nameKey), skill: t(game.skillKey), desc: t(game.descKey),
    a11y: `${t(game.nameKey)}. ${t(game.skillKey)}`, gradient: game.gradient, icon: game.icon,
    thumb: assetUri(gameThumb(game.id)),
  });
  const onboardingModel = !tutorialMode
    ? (!pickerReady ? { v: 1, mode: 'loading', primary: colors.primary } : {
      v: 1, mode: 'picker', busy,
      exit: t('skip'),
      heading: { emoji: '🎮', title: t('onbPickGameTitle'), body: t('onbPickGameBody') },
      quiz: {
        title: `🎯 ${t('onbQuizTitle')}`,
        questions: QUIZ.map(({ axis, qKey, opts }) => ({
          axis, q: t(qKey), opts: opts.map((optKey, i) => ({ label: t(optKey), on: quiz[axis] === i })),
        })),
        yours: recommended ? {
          title: t('onbQuizYours'),
          cards: recommended.games.map(card),
          profile: recProfile ? t('onbQuizProfile').replace('{p}', `${recProfile.emoji} ${recProfile.display_name}`) : null,
        } : null,
      },
      or: t('onbQuizOr'),
      cards: pickerGames.map(card),
      hint: t('onbPickGameHint'),
    })
    : {
      v: 1, mode: 'tutorial', busy, rtl: isRTLLang(language),
      counter: `${step + 1} / ${SLIDES.length}`,
      skip: !isLast ? t('skip') : null,
      slide: {
        emoji: slide.emoji, gradient: slide.gradient, title: t(slide.titleKey),
        body: t(slide.bodyKey).replace('{n}', String(GAME_COUNT)),
        finalHint: isFinal ? (canWarmup ? t('onbWarmupReady') : `🎲 ${t('today')}: ${t(todayChallenge.game.nameKey)}`) : null,
      },
      dots: { count: SLIDES.length, active: step },
      main: { label: mainLabel, icon: isFinal ? 'play' : (isRTLLang(language) ? 'arrow-back' : 'arrow-forward') },
      secondary: (isNotif || isFinal) ? (isNotif ? t('notNow') : t('justLookAround')) : null,
    };
  // Шлём, только когда модель изменилась (строка — простой и честный ключ).
  const onboardingKey = JSON.stringify(onboardingModel);
  useEffect(() => { postScreenModel('/onboarding', JSON.parse(onboardingKey)); }, [onboardingKey]);
  // Свежие обработчики для действий оболочки (пересоздаются рендером; действия регистрируются один раз).
  const onbActs = useRef({ chooseGame, skipPicker, onMainPress, onSecondary, skip, pickerGames, recommended });
  useEffect(() => { onbActs.current = { chooseGame, skipPicker, onMainPress, onSecondary, skip, pickerGames, recommended }; });
  useEffect(() => registerScreenActions('/onboarding', {
    quiz: (axis: string, i: number) => setQuiz((q) => ({ ...q, [axis]: i as 0 | 1 | 2 })),
    choose: (id: string) => {
      const a = onbActs.current;
      const all = [...a.pickerGames, ...(a.recommended?.games ?? [])];
      const g = all.find((x) => x.id === id);
      if (g) void a.chooseGame(g);
    },
    skipPicker: () => { void onbActs.current.skipPicker(); },
    main: () => { void onbActs.current.onMainPress(); },
    secondary: () => { void onbActs.current.onSecondary(); },
    skip: () => { void onbActs.current.skip(); },
  }), []);

  if (!tutorialMode) {
    if (!pickerReady) {
      return (
        <SafeAreaView style={[styles.container, { backgroundColor: colors.background, justifyContent: 'center' }]}>
          <ActivityIndicator size="large" color={colors.primary} />
        </SafeAreaView>
      );
    }

    return (
      <SafeAreaView style={[styles.pickerContainer, { backgroundColor: colors.background }]}>
        {/*
          🔴 ВЫХОД ЗАКРЕПЛЁН СВЕРХУ, А НЕ ЛЕЖИТ В КОНЦЕ ПРОКРУТКИ.
          Отчёт Дениса 03.09.2026 со скриншотом: «и как отсюда выйти на шаг назад?
          Это архитектурная ошибка во всех упражнениях». Он прав: «Пропустить» на
          этом экране было ОДНО и стояло под всем списком игр — с середины экрана
          выхода не видно вовсе, и человек заперт на первом же экране приложения.
          Тот же дефект я чинил сегодня в «Повороте фигур»: единственный выход
          внизу прокрутки — это отсутствие выхода.
        */}
        <View style={[styles.pickerTopBar, { borderBottomColor: colors.border }]}>
          <TouchableOpacity
            accessibilityRole="button"
            accessibilityLabel={t('skip')}
            testID="onb-exit"
            disabled={busy}
            onPress={skipPicker}
            style={styles.pickerTopExit}
          >
            <Ionicons name="arrow-back" size={20} color={colors.text} />
            <Text style={[styles.pickerTopExitText, { color: colors.text }]}>{t('skip')}</Text>
          </TouchableOpacity>
        </View>
        <ScrollView
          contentContainerStyle={[styles.pickerScroll, { width: containerW }]}
          showsVerticalScrollIndicator={false}
        >
          <View style={styles.pickerHeading}>
            <Text style={styles.pickerEmoji}>🎮</Text>
            <Text style={[styles.pickerTitle, { color: colors.text }]}>{t('onbPickGameTitle')}</Text>
            <Text style={[styles.pickerBody, { color: colors.textSecondary }]}>{t('onbPickGameBody')}</Text>
          </View>

          {/* Тест-подбор: три вопроса → три игры «под себя». Ручной выбор ниже никуда
              не делся — подбор помогает, а не запирает. */}
          <View style={[styles.quizBox, { borderColor: colors.border, backgroundColor: colors.surface }]} testID="onb-quiz">
            <Text style={[styles.quizTitle, { color: colors.text }]}>🎯 {t('onbQuizTitle')}</Text>
            {QUIZ.map(({ axis, qKey, opts }) => (
              <View key={axis}>
                <Text style={[styles.quizQ, { color: colors.textSecondary }]}>{t(qKey)}</Text>
                <View style={styles.quizPills}>
                  {opts.map((optKey, i) => {
                    const on = quiz[axis] === i;
                    return (
                      <TouchableOpacity
                        key={optKey}
                        accessibilityRole="button"
                        accessibilityState={{ selected: on }}
                        testID={`onb-quiz-${axis}-${i}`}
                        disabled={busy}
                        onPress={() => setQuiz((q) => ({ ...q, [axis]: i as 0 | 1 | 2 }))}
                        style={[styles.quizPill, {
                          backgroundColor: on ? '#7c3aed' : colors.background,
                          borderColor: on ? '#7c3aed' : colors.border,
                        }]}
                      >
                        <Text style={[styles.quizPillText, { color: on ? '#fff' : colors.text }]}>{t(optKey)}</Text>
                      </TouchableOpacity>
                    );
                  })}
                </View>
              </View>
            ))}
            {recommended && (
              <>
                <Text style={[styles.quizYours, { color: colors.text }]}>{t('onbQuizYours')}</Text>
                <View style={styles.pickerCards}>{recommended.games.map(renderGameCard)}</View>
                {recProfile && (
                  <Text style={[styles.quizProfile, { color: colors.textSecondary }]}>
                    {t('onbQuizProfile').replace('{p}', `${recProfile.emoji} ${recProfile.display_name}`)}
                  </Text>
                )}
              </>
            )}
          </View>

          <Text style={[styles.quizOr, { color: colors.textSecondary }]}>{t('onbQuizOr')}</Text>
          <View style={styles.pickerCards}>{pickerGames.map(renderGameCard)}</View>

          <Text style={[styles.pickerHint, { color: colors.textSecondary }]}>{t('onbPickGameHint')}</Text>
        </ScrollView>
        {/*
          🔴 «ПРОПУСТИТЬ» ПРИБИТО К НИЗУ ЭКРАНА, А НЕ К КОНЦУ СПИСКА (отчёт 8f6557d8, 09.09.2026:
          «кнопка Skip тут должна быть закреплена снизу экрана»). Раньше кнопка стояла
          последней внутри прокрутки — её видел только тот, кто долистал двадцать карточек.
          Верхний выход (стрелка) остаётся: он же — норма для всех экранов; нижняя кнопка —
          второй, крупный выход у большого пальца. Вне ScrollView, поэтому виден всегда.
          🔴 ШИРИНА — КОЛОНКИ КАРТОЧЕК, А НЕ СЛОВА (07.10.2026, эмулятор, 2.56.15 EN). Экран выравнивает
          детей по центру, и полоса со своей кнопкой сжималась до подписи: «Skip» уже 48 по высоте —
          вертикальная капсула вместо крупной кнопки. Полоса — во всю ширину, кнопка — как карточки.
        */}
        <View style={[styles.pickerFooter, { borderTopColor: colors.border, backgroundColor: colors.background }]}>
          <TouchableOpacity
            accessibilityRole="button"
            accessibilityLabel={t('skip')}
            testID="onb-skip-footer"
            disabled={busy}
            onPress={skipPicker}
            style={[styles.pickerSkip, { width: containerW, borderColor: colors.border, backgroundColor: colors.surface }]}
          >
            <Text style={[styles.pickerSkipText, { color: colors.text }]}>{t('skip')}</Text>
          </TouchableOpacity>
        </View>
      </SafeAreaView>
    );
  }

  return (
    <SafeAreaView style={[styles.container, { backgroundColor: colors.background }]}>
      <View style={[styles.header, { width: containerW }]}>
        <Text style={[styles.stepCounter, { color: colors.textSecondary }]}>
          {step + 1} / {SLIDES.length}
        </Text>
        {!isLast && (
          <TouchableOpacity
            accessibilityRole="button" onPress={skip}>
            <Text style={[styles.skipBtn, { color: colors.textSecondary }]}>{t('skip')}</Text>
          </TouchableOpacity>
        )}
      </View>

      <LinearGradient colors={slide.gradient} start={{x:0,y:0}} end={{x:1,y:1}}
        style={[styles.slideCard, { width: containerW }]}>
        <Text style={styles.emoji}>{slide.emoji}</Text>
        <Text style={styles.title}>{t(slide.titleKey)}</Text>
        <Text style={styles.body}>{t(slide.bodyKey).replace('{n}', String(GAME_COUNT))}</Text>
        {isFinal && (
          <Text style={styles.finalHint}>
            {canWarmup
              ? t('onbWarmupReady')
              : `🎲 ${t('today')}: ${t(todayChallenge.game.nameKey)}`}
          </Text>
        )}
      </LinearGradient>

      {/* Dots */}
      <View style={styles.dotsRow}>
        {SLIDES.map((_, i) => (
          <View key={i} style={[styles.dot, {
            backgroundColor: i === step ? '#fbbf24' : colors.border,
            width: i === step ? 24 : 8,
          }]} />
        ))}
      </View>

      <View style={{ width: containerW, marginBottom: 16 }}>
        <TouchableOpacity
          accessibilityRole="button" style={styles.nextBtn} onPress={onMainPress} disabled={busy}>
          <LinearGradient colors={slide.gradient} style={styles.nextBtnGrad}>
            <Text style={styles.nextBtnText}>{mainLabel}</Text>
            <Ionicons name={isFinal ? 'play' : (isRTLLang(language) ? 'arrow-back' : 'arrow-forward')} size={18} color="#FFF" />
          </LinearGradient>
        </TouchableOpacity>
        {(isNotif || isFinal) && (
          <TouchableOpacity
            accessibilityRole="button" onPress={isNotif ? next : finish} disabled={busy} style={styles.secondaryBtn}>
            <Text style={[styles.secondaryText, { color: colors.textSecondary }]}>
              {isNotif ? t('notNow') : t('justLookAround')}
            </Text>
          </TouchableOpacity>
        )}
      </View>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, alignItems: 'center', justifyContent: 'space-between', padding: 16 },
  pickerContainer: { flex: 1, alignItems: 'center' },
  pickerScroll: { alignSelf: 'center', paddingTop: 24, paddingBottom: 32, gap: 18 },
  pickerHeading: { alignItems: 'center', paddingHorizontal: 12, gap: 8 },
  pickerEmoji: { fontSize: 42 },
  pickerTitle: { fontSize: 27, lineHeight: 32, fontWeight: '900', textAlign: 'center' },
  pickerBody: { fontSize: 15, lineHeight: 21, textAlign: 'center', maxWidth: 390 },
  pickerCards: { gap: 11 },
  pickerCard: { height: 118, borderRadius: 19, overflow: 'hidden' },
  pickerGradient: { flex: 1, flexDirection: 'row', alignItems: 'center', paddingHorizontal: 16, gap: 12, position: 'relative', overflow: 'hidden' },
  pickerThumb: { position: 'absolute', top: 0, right: 0, bottom: 0, left: 0, width: '100%', height: '100%', opacity: 0.24 },
  pickerShade: { position: 'absolute', top: 0, right: 0, bottom: 0, left: 0, backgroundColor: 'rgba(10,16,36,0.24)' },
  pickerIcon: { width: 48, height: 48, borderRadius: 15, alignItems: 'center', justifyContent: 'center', backgroundColor: 'rgba(255,255,255,0.22)', borderWidth: 1, borderColor: 'rgba(255,255,255,0.4)' },
  pickerCopy: { flex: 1, minWidth: 0, gap: 3 },
  pickerGameName: { color: '#fff', fontSize: 18, fontWeight: '900' },
  pickerSkill: { color: 'rgba(255,255,255,0.92)', fontSize: 12, fontWeight: '800' },
  pickerDesc: { color: 'rgba(255,255,255,0.86)', fontSize: 12, lineHeight: 16 },
  pickerHint: { fontSize: 12, lineHeight: 17, textAlign: 'center', paddingHorizontal: 20 },
  // Тест-подбор: рамка своя, чтобы блок читался одним предметом, а не примесью к списку.
  quizBox: { borderWidth: 1, borderRadius: 19, padding: 14, gap: 8 },
  quizTitle: { fontSize: 17, fontWeight: '900', textAlign: 'center', marginBottom: 2 },
  quizQ: { fontSize: 13, fontWeight: '700', marginBottom: 6 },
  quizPills: { flexDirection: 'row', flexWrap: 'wrap', gap: 7, marginBottom: 6 },
  // Порог 44 маршрутного прохода tap-target-audit; выше не тянем — пилюль девять.
  quizPill: { minHeight: 44, borderRadius: 12, borderWidth: 1, paddingHorizontal: 13, alignItems: 'center', justifyContent: 'center' },
  quizPillText: { fontSize: 13.5, fontWeight: '700' },
  quizYours: { fontSize: 15, fontWeight: '900', textAlign: 'center', marginTop: 6 },
  quizProfile: { fontSize: 12.5, textAlign: 'center' },
  quizOr: { fontSize: 12.5, fontWeight: '700', textAlign: 'center', textTransform: 'uppercase', letterSpacing: 0.5 },
  pickerSkip: { minHeight: 48, borderRadius: 14, borderWidth: 1, alignItems: 'center', justifyContent: 'center' },
  pickerFooter: { alignSelf: 'stretch', alignItems: 'center', paddingHorizontal: 16, paddingTop: 8, paddingBottom: 12, borderTopWidth: StyleSheet.hairlineWidth },
  pickerSkipText: { fontSize: 15, fontWeight: '800' },
  header: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', paddingTop: 12 },
  stepCounter: { fontSize: 13, fontWeight: '700' },
  skipBtn: { fontSize: 14, fontWeight: '600' },
  /** Закреплённая полоса выхода: она не прокручивается и потому не может пропасть. */
  pickerTopBar: { flexDirection: 'row', alignItems: 'center', paddingHorizontal: 10, paddingVertical: 6, borderBottomWidth: StyleSheet.hairlineWidth },
  pickerTopExit: { flexDirection: 'row', alignItems: 'center', gap: 6, minHeight: 48, minWidth: 48, paddingHorizontal: 8 },
  pickerTopExitText: { fontSize: 15, fontWeight: '600' },
  slideCard: { padding: 32, borderRadius: 24, alignItems: 'center', gap: 16, marginTop: 24 },
  emoji: { fontSize: 80 },
  title: { color: '#FFF', fontSize: 26, fontWeight: '900', textAlign: 'center', letterSpacing: 1 },
  body: { color: 'rgba(255,255,255,0.95)', fontSize: 15, lineHeight: 22, textAlign: 'center' },
  finalHint: { color: 'rgba(255,255,255,0.9)', fontSize: 13, fontWeight: '700', textAlign: 'center' },
  dotsRow: { flexDirection: 'row', gap: 6, marginVertical: 24 },
  dot: { height: 8, borderRadius: 4 },
  nextBtn: { minHeight: 48, justifyContent: 'center', borderRadius: 16, overflow: 'hidden' },
  nextBtnGrad: { flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 8, paddingVertical: 18 },
  nextBtnText: { color: '#FFF', fontSize: 16, fontWeight: '900', letterSpacing: 2 },
  secondaryBtn: { alignItems: 'center', paddingVertical: 12 },
  secondaryText: { fontSize: 14, fontWeight: '600' },
});
