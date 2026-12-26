/**
 * FeedbackWidget — плавающая кнопка «сообщить» для тестировщиков.
 *
 * Зачем: закрытый тест Google Play (12 тестировщиков). Человек открыл игру,
 * не понял что делать → жмёт кнопку → пишет «непонятно, добавьте справку» →
 * фидбек + скриншот падают в Supabase (app_feedback + бакет feedback-shots).
 *
 * Гейт: FEEDBACK_ENABLED в src/services/appFeedback.ts — выключить перед
 * публичным релизом (или оставить только для тест-канала).
 *
 * Позиция: слева снизу — «?»-справка (GameHelpOverlay) висит справа сверху,
 * не конфликтуем.
 *
 * ВАЖНО: скриншот снимается ДО открытия шторки, иначе в кадр попадёт сама
 * шторка, а не экран, на который жалуется тестировщик.
 */
import { текстОтправки } from '@/src/services/liveFieldText';
import { textOn } from '@/src/services/onGradientText';
import { pushCrumb } from '@/src/services/crumbs';
import { параметрыЭкранаДляОтзыва, publishFeedbackGameState } from '@/src/services/feedbackGameState';
import { feedbackSource, sourceOfRoute } from '@/src/services/feedbackSource';
import { hostDrawsScreen, postScreenModel, registerScreenActions } from '@/src/services/hostScreens';
import React from 'react';
import {
  View, Text, StyleSheet, TouchableOpacity, Modal, TextInput,
  ActivityIndicator, ScrollView, DeviceEventEmitter, PanResponder,
} from 'react-native';
import {
  FAB_SIZE, FAB_BOTTOM, FAB_SPOT_KEY, FAB_COLOR, readSpot, toSpot, spotToPixels, isDrag, type FabSpot,
} from '@/src/services/fabPosition';
import { useScreenSize } from '@/src/hooks/useScreenWidth';

import { DEVCHAT_VISIBLE_EVENT } from '@/src/services/pet';
import { FEEDBACK_OPEN_EVENT } from '@/src/services/appFeedback';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useGlobalSearchParams, usePathname } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';
import { useTheme } from '@/src/contexts/ThemeContext';
import { useLanguage } from '@/src/contexts/LanguageContext';
import { useProfile } from '@/src/contexts/ProfileContext';
import {
  FEEDBACK_ENABLED, getDevChatVisible, captureScreenshot, shotFromHost, sendFeedback,
  type FeedbackKind, type SendResult,
} from '@/src/services/appFeedback';
import { isRTLLang } from '@/src/services/rtl';
import { a11yModal } from '@/src/services/a11y';
import { dialogStatusLabel, readMyDialog, type DialogSnapshot } from '@/src/services/feedbackDialog';
import { staleWebViewMajor, canRecord, startRecording, shouldWarnSilent, SILENCE_PEAK, type Recorder, type VoiceNote } from '@/src/services/voiceNote';
import { holdGame } from '@/src/services/gamePause';
import { нужноПереспросить } from '@/src/services/feedbackTooShort';

/**
 * Где человек оставил кнопку отзыва. Доля экрана, не пиксели — см. fabPosition.
 *
 * ⚠️ Константа стояла ПОСРЕДИ списка импортов, из-за чего все шестнадцать
 * следующих `import` считались «в теле модуля» и давали по предупреждению каждый.
 * Правило `import/first` право: импорт после кода читается как условный, хотя
 * он таким не бывает.
 */

const KINDS: { key: FeedbackKind; emoji: string; labelKey: string }[] = [
  { key: 'confusion', emoji: '🤷', labelKey: 'fbKindConfusion' },
  { key: 'bug',       emoji: '🐞', labelKey: 'fbKindBug' },
  { key: 'idea',      emoji: '💡', labelKey: 'fbKindIdea' },
];

/**
 * 🔴 ФОРМУ ОТЗЫВА РИСУЕТ ОБОЛОЧКА, А ДУМАЕТ ПО-ПРЕЖНЕМУ ЭТОТ ВИДЖЕТ (задача c092cd47, 07.10.2026).
 *
 * Окно `#feedback` (не адрес — как `#switcher`): форма живёт в ОСНОВНОЙ странице, той, что всегда
 * смонтирована под оболочкой, а не во втором экземпляре на `/feedback`. Второй экземпляр приносил
 * свои беды (замер на эмуляторе, e780e5b0): «Что нового» всплывало поверх формы, сообщение Главной
 * закрывало игру вместе с формой, клавиатура считалась дважды. Здесь остаются отправка, очередь,
 * запись голоса, развилки «немая запись» и «обрывок», правила приватности; оболочка рисует модель
 * (`flutter/lib/shell/feedback_screen.dart`) и возвращает нажатия действиями.
 * Снимок нативного экрана снимает оболочка (страница под ним устарела) и отдаёт адресом — `open`.
 */
const HOST_FEEDBACK = '#feedback';
const HOST_ACTIONS = ['open', 'close', 'tab', 'replyVisible', 'kind', 'text', 'repeat', 'record', 'drop', 'play', 'attach', 'send', 'sendSilent', 'sendShort', 'clearError'] as const;
type FeedbackSrc = { screen: string; params: Record<string, string> };

/** Игра отзыва по экрану: `/games/<id>` → id; не игра — undefined. */
function feedbackGameId(screen: string): string | undefined {
  return screen.startsWith('/games/') ? screen.replace('/games/', '').replace(/\/+$/, '') || undefined : undefined;
}

export default function FeedbackWidget() {
  const insets = useSafeAreaInsets();
  const { colors } = useTheme();
  const { t, language } = useLanguage();
  const { profile } = useProfile();
  const pathname = usePathname() || '';
  /**
   * Параметры ОТКРЫТОГО экрана (режим, зарядка, трудность) — в отчёт (задача 75348e44).
   * ⚠️ Именно `useGlobalSearchParams`: виджет смонтирован в корневом слое, и
   * `useLocalSearchParams` отдал бы параметры корня, где их нет никогда.
   */
  const параметрыЭкрана = useGlobalSearchParams();
  const source = feedbackSource(pathname, параметрыЭкрана.sourceRoute);
  /** Оболочка рисует форму сама (см. `HOST_FEEDBACK`). */
  const hosted = hostDrawsScreen(HOST_FEEDBACK);
  /** Экран, с которого оболочка открыла форму (нативная вкладка или игра); null — открыта здесь. */
  const [hostSource, setHostSource] = React.useState<FeedbackSrc | null>(null);
  const [hostMetadata, setHostMetadata] = React.useState<Record<string, unknown> | null>(null);
  const src = hostSource ?? source;
  // Крошка навигации: каждый экран — шаг траектории репорта (steps, §3.1).
  React.useEffect(() => { if (pathname) pushCrumb(`screen ${pathname}`); }, [pathname]);
  // RTL: кнопка зеркалится к правому краю (а «?»-справка уходит влево) — не конфликтуем
  const rtl = isRTLLang(language);

  const [open, setOpen] = React.useState(false);
  /**
   * ДИАЛОГ С РАЗРАБОТЧИКОМ (репорт NZT-48 «а где окно диалогов?», расшифровка
   * Дениса 28.08): вкладка-лента «мои сообщения ⇄ ответы», как в мессенджере.
   * Ответы — dev_reply (просто ответ) и fix_note с версией (ответ-починка).
   */
  const [tab, setTab] = React.useState<'form' | 'dialog'>('form');
  const [dialogSnapshot, setDialogSnapshot] = React.useState<DialogSnapshot | null>(null);
  const [dialogRefresh, setDialogRefresh] = React.useState(0);
  const [requestedReply, setRequestedReply] = React.useState<string | null>(null);
  const dialog = dialogSnapshot?.kind === 'ready' ? dialogSnapshot.bubbles : null;
  const focusedReply = dialogSnapshot?.kind === 'ready'
    ? (requestedReply ?? dialogSnapshot.unread[0]?.bubble ?? null) : null;
  React.useEffect(() => {
    if (!open || (!hosted && tab !== 'dialog')) {
      setDialogSnapshot(null);
      return;
    }
    let alive = true;
    void readMyDialog().then((data) => {
      if (alive) setDialogSnapshot(data);
    });
    return () => { alive = false; };
  }, [open, tab, hosted, dialogRefresh]);

  /**
   * ПЕРЕТАСКИВАНИЕ КНОПКИ. Просьба тестировщика 17.07.2026: «Кнопку чата для
   * отправки репорта можно сделать перемещаемой: нажимаем держим таким. Позиция
   * запомнилась». Кнопка висит на КАЖДОМ экране и у каждого закрывает своё:
   * жалоба пришла из игры, где она легла на поле.
   *
   * ⚠️ ПОКА НЕ ПЕРЕТАСКИВАЛИ — НИЧЕГО НЕ МЕНЯЕТСЯ. `spot === null` оставляет
   * ровно прежние стили (левый нижний угол, отступ от системной панели). Так
   * правка не может сдвинуть кнопку тем, кто её не трогал.
   */
  const [spot, setSpot] = React.useState<FabSpot | null>(null);
  const [drag, setDrag] = React.useState<{ dx: number; dy: number } | null>(null);
  /**
   * ⚠️ РАЗМЕР ЭКРАНА — ТОЛЬКО ЧЕРЕЗ ОБЩИЙ ХУК. Своя подписка на `Dimensions`
   * здесь уже стояла и уже сломалась: на первом кадре размер нулевой, доля
   * умножалась на ноль, и после перезагрузки перетащенная кнопка оказывалась
   * в левом верхнем углу (проверено живьём 21.08.2026: 344×360 → 6×6).
   */
  const win = useScreenSize();
  React.useEffect(() => {
    AsyncStorage.getItem(FAB_SPOT_KEY).then((raw) => setSpot(readSpot(raw))).catch(() => {});
  }, []);

  /** Где кнопка сейчас — с учётом пальца, который её ведёт. */
  const placed = spot ? spotToPixels(spot, win, insets) : null;
  const live = placed && drag
    ? { left: placed.left + drag.dx, top: placed.top + drag.dy }
    : placed;

  /**
   * ⚠️ ПОРОГ, А НЕ УДЕРЖАНИЕ ПО ТАЙМЕРУ. Обычный тап обязан открывать окно
   * отзыва; забирать жест по таймеру значит делать открытие лотереей «успел
   * отпустить». Пока палец не сдвинулся на порог, жест целиком остаётся у
   * кнопки, и `onPress` срабатывает как раньше.
   */
  const spotRef = React.useRef<FabSpot | null>(null);
  spotRef.current = spot;
  const baseRef = React.useRef<{ left: number; top: number } | null>(null);
  const winRef = React.useRef(win);
  winRef.current = win;
  const insetsRef = React.useRef(insets);
  insetsRef.current = insets;

  const pan = React.useRef(
    PanResponder.create({
      onStartShouldSetPanResponder: () => false,
      /**
       * 🔴 ПЕРЕХВАТ, А НЕ ОБЫЧНЫЙ ЗАПРОС. Жест начинается на самой кнопке, и
       * ответчиком становится она — обычный `onMoveShouldSetPanResponder` у
       * родителя в этом случае не спрашивают вовсе. Проверено живьём: с ним
       * кнопка не двигалась ни на пиксель, а перетаскивание засчитывалось как
       * тап и открывало окно отзыва. Перехват на фазе всплытия вниз забирает
       * жест у кнопки, но ТОЛЬКО после порога — тап по-прежнему её.
       */
      onMoveShouldSetPanResponderCapture: (_e, g) => isDrag(g.dx, g.dy),
      onPanResponderGrant: () => {
        const w = winRef.current;
        const i = insetsRef.current;
        baseRef.current = spotRef.current
          ? spotToPixels(spotRef.current, w, i)
          // Первый перенос: отсчитываем от того места, где кнопка висела по умолчанию.
          : { left: 14, top: w.h - i.bottom - FAB_BOTTOM - FAB_SIZE };
      },
      onPanResponderMove: (_e, g) => setDrag({ dx: g.dx, dy: g.dy }),
      onPanResponderRelease: (_e, g) => {
        const b = baseRef.current;
        setDrag(null);
        if (!b) return;
        const next = toSpot(b.left + g.dx, b.top + g.dy, winRef.current);
        setSpot(next);
        AsyncStorage.setItem(FAB_SPOT_KEY, JSON.stringify(next)).catch(() => {});
      },
      onPanResponderTerminate: () => setDrag(null),
    }),
  ).current;

  /**
   * 🔴 ПОКА ОТКРЫТ ОТЗЫВ — ИГРА ЗАМИРАЕТ. Репорт 18.08.2026: «пока я писала
   * отзыв, игра моя закончилась… несправедливость». Репорт не должен стоить
   * человеку партии: это единственный канал, по которому мы узнаём о проблемах.
   *
   * ЕДИНСТВЕННЫЙ ИСТОЧНИК ПАУЗЫ. Рядом жили ещё четыре ручных `emit` булева
   * эвента — открыли «да», три закрытия «нет». Пятый выход (свайп, системный
   * «назад») никто бы не вспомнил, и игра осталась бы замороженной. Эффект по
   * `open` снимает паузу сам: и на закрытии, и на размонтировании виджета.
   */
  React.useEffect(() => {
    if (!open) return;
    const release = holdGame();
    return release;
  }, [open]);
  const [kind, setKind] = React.useState<FeedbackKind>('confusion');
  const [text, setText] = React.useState('');
  const [reproduction, setReproduction] = React.useState('');
  const [reproductionSeq, setReproductionSeq] = React.useState(0);
  const [shot, setShot] = React.useState<Blob | null>(null);
  // v1.166 (идея Дениса «нажал и записал: нихуя не понимаю что делать»):
  // голосовая заметка РЯДОМ с текстом. Валя диктует всё голосом, и до нас
  // доезжает распознавание её телефона — «глубоко запечатательное дыхание»
  // вместо «диафрагмальное». Оригинал звука снимает этот слой потерь.
  const [rec, setRec] = React.useState<Recorder | null>(null);
  /**
   * 🔴 ЖИВОЙ УРОВЕНЬ, А НЕ ТОЛЬКО СЕКУНДЫ.
   *
   * До этого во время записи было видно ровно одно — бегущее время. Немая запись
   * выглядела ТОЧНО ТАК ЖЕ, как говорящая: те же цифры, тот же красный кружок.
   * Замер по боевой базе 20.08.2026: с одного устройства 13 голосовых из 16 —
   * цифровая тишина (235 байт/с против 6300–15000 у нормальной речи), и человек
   * узнавал об этом никогда. Полоска уровня отвечает на единственный вопрос,
   * который у него есть: «меня слышно?»
   *
   * `peak` — максимум за всю запись, а не мгновенный: подпись не должна мигать
   * «слышим / не слышим» в паузах между словами.
   */
  const [lvl, setLvl] = React.useState({ sec: 0, level: 0, peak: 0 });
  const [note, setNote] = React.useState<VoiceNote | null>(null);
  const [micDenied, setMicDenied] = React.useState(false);
  /** Запись получилась, но звука в ней нет — микрофон не отдал сэмплы. */
  const [micSilent, setMicSilent] = React.useState(false);
  /** Человек увидел предупреждение о немой записи и решил отправить как есть. */
  const [silentAck, setSilentAck] = React.useState(false);
  /**
   * ⚠️ ЗДЕСЬ, А НЕ РЯДОМ С РАЗВИЛКОЙ. Ниже по файлу стоит ранний возврат
   * `if (!FEEDBACK_ENABLED || hidden) return null`, и хук после него нарушил бы
   * порядок хуков между отрисовками — это стережёт отдельный гейт, он и поймал.
   * Согласие «отправить обрывок как есть»; сама развилка считается после возврата.
   *
   * 🔴 ХРАНИМ ТЕКСТ, А НЕ «ДА». Здесь стояло булево, и оно пережило свою отправку:
   * сбрасывался `silentAck` (в трёх местах), а этот флаг — НИ В ОДНОМ. Один раз
   * согласился «отправить как есть» — и до конца жизни виджета каждый следующий
   * обрывок уезжал МОЛЧА, без развилки. Тестировщик пишет отчёты подряд, не
   * закрывая приложение, поэтому «до конца жизни виджета» — это весь вечер.
   *
   * Со строкой согласие само перестаёт действовать, как только текст стал другим,
   * и его не нужно нигде гасить руками — забыть сброс больше не на чем.
   */
  const [shortAckFor, setShortAckFor] = React.useState<string | null>(null);
  /**
   * Поле ввода — чтобы «Дописать» в развилке возвращало курсор в текст.
   * ⚠️ Хук объявлен ЗДЕСЬ по той же причине, что и соседний: ниже стоит ранний
   * возврат, и хук после него сломал бы порядок хуков (гейт `feedback-widget-hooks`).
   */
  const inputRef = React.useRef<TextInput>(null);
  /** Запись остановилась сама, упершись в потолок длины. */
  const [ceilingHit, setCeilingHit] = React.useState(false);

  /** Проигрывание записи перед отправкой — единственная честная проверка, что голос попал. */
  const [playing, setPlaying] = React.useState(false);
  const audioRef = React.useRef<HTMLAudioElement | null>(null);
  React.useEffect(() => () => {
    // URL блоба живёт до отзыва: не отзовём — утечёт память на каждой перезаписи.
    try { audioRef.current?.pause(); } catch { /* уже мёртв */ }
    if (audioRef.current?.src) URL.revokeObjectURL(audioRef.current.src);
  }, []);

  const playNote = () => {
    if (!note) return;
    if (audioRef.current && playing) { try { audioRef.current.pause(); } catch { /* */ } setPlaying(false); return; }
    try {
      if (audioRef.current?.src) URL.revokeObjectURL(audioRef.current.src);
      const a = audioRef.current ?? new Audio();
      a.src = URL.createObjectURL(note.blob);
      a.onended = () => setPlaying(false);
      a.onerror = () => setPlaying(false);
      audioRef.current = a;
      a.play().then(() => setPlaying(true)).catch(() => setPlaying(false));
    } catch { setPlaying(false); }
  };

  /**
   * Забрать запись и оценить её. Отдельно от кнопки, потому что остановить может
   * не только человек: запись упирается в потолок длины и глохнет сама, и тогда
   * заметку надо подобрать ровно так же, иначе интерфейс останется «записывающим»
   * при мёртвом рекордере — ровно то, что случилось с заметкой на 648 секунд.
   */
  const recRef = React.useRef<Recorder | null>(null);
  const finishRecording = async () => {
    const r = recRef.current;
    if (!r) return;
    recRef.current = null;
    const v = await r.stop();
    setRec(null); setLvl({ sec: 0, level: 0, peak: 0 });
    if (v) setNote(v);
    // Немая запись — не молчим об этом. Две Валины заметки уехали полностью
    // немыми (замер: −91 дБ, цифровая тишина), и по интерфейсу это выглядело
    // как успешная отправка. Лучше сказать сразу, чем принять три минуты в пустоту.
    //
    // ⚠️ ТОЛЬКО ЕСЛИ УРОВЕНЬ ВООБЩЕ ЗАМЕРЯЛСЯ. `measured: false` означает, что
    // анализатор не отработал ни разу (нет AudioContext, или он не проснулся), и
    // тогда peak = 0 — это «не знаем», а не «тишина». Обвинить исправный микрофон
    // хуже, чем промолчать: человек полезет в настройки разрешений на пустом месте.
    //
    // ⚠️ ВТОРОЙ, НЕЗАВИСИМЫЙ ПОВОД — САМА ДОРОЖКА. Пик это вывод из сэмплов, а
    // `muted` — прямой ответ устройства «звук не отдаю». Он не требует ни
    // анализатора, ни проснувшегося AudioContext, поэтому работает там, где
    // замер невозможен, и именно он ловит случай «микрофон отобрали посреди
    // записи»: на старте было тихо-нормально, а в файле половина пустоты.
    setMicSilent(shouldWarnSilent(v));
  };

  const toggleRecord = async () => {
    if (recRef.current) { await finishRecording(); return; }
    setMicDenied(false); setMicSilent(false); setSilentAck(false); setCeilingHit(false);
    try {
      setNote(null);
      const r = await startRecording(
        (sec, level) => setLvl((p) => ({ sec, level, peak: Math.max(p.peak, level) })),
        () => { setCeilingHit(true); void finishRecording(); },
      );
      recRef.current = r;
      setRec(r);
    } catch {
      // Отказ в микрофоне — не ошибка: человек просто пишет текстом.
      setMicDenied(true);
    }
  };

  /** Убрать запись (крестик или выбор «напишу текстом») — вместе со всеми её ярлыками. */
  const dropNote = () => { setNote(null); setMicSilent(false); setSilentAck(false); setCeilingHit(false); };
  const [attachShot, setAttachShot] = React.useState(true);
  const [sending, setSending] = React.useState(false);
  /**
   * 🔴 ЗАСОВ ОТПРАВКИ — REF, А НЕ СОСТОЯНИЕ. `sending` живёт в состоянии, и до
   * перерисовки он для второго нажатия всё ещё `false`: два тапа подряд читают
   * одно и то же значение и уезжают ДВУМЯ отчётами. Замер по боевой базе: две
   * пары «тот же текст, то же устройство» с разницей 0,47 и 0,32 секунды — за
   * треть секунды человек второй отчёт не пишет, это дрогнувший палец. У
   * голосовых это к тому же вторая заливка того же файла.
   *
   * Ref меняется в тот же миг, поэтому засов закрыт уже для второго вызова.
   */
  const sendingRef = React.useRef(false);
  const [sent, setSent] = React.useState(false);
  // Что именно уехало — показываем на экране «спасибо». Без этого голосовой
  // репорт уходил вслепую: значок 🙏 выглядел одинаково и когда запись дошла,
  // и когда потерялась (репорт Rulon, v1.170).
  const [outcome, setOutcome] = React.useState<SendResult | null>(null);
  // html2canvas снимает 1-3 сек. Без индикации тестировщик решит, что кнопка
  // не сработала, и натыкает ещё (проверено вживую) → спиннер + защита от дабл-тапа.
  const [capturing, setCapturing] = React.useState(false);
  // Уровень запущенной игры для контекста репорта. Приближение: читаем сам
  // ключ прогресса usePersistentLevel (`psygames_<gameId>_level_<profileId>`),
  // а не живое состояние экрана — обычно совпадает. null = не игра/нет прогресса.
  const [level, setLevel] = React.useState<number | null>(null);
  // v1.125.0: пользователь может скрыть кнопку галочкой в настройках («кнопка мешается
  // в игре»). Перечитываем при навигации; v1.148 — плюс живое событие из настроек
  // (репорт Rulon: тумблер «не работал», пока не уйдёшь с экрана).
  const [hidden, setHidden] = React.useState(false);
  /** Номер последней правки поля оболочки — эхом в модели, как у «Друзей»: старая модель не затрёт набранное. */
  const [textSeq, setTextSeq] = React.useState(0);
  /** Отказ отправки под оболочкой: `alert` в её WebView не показывается — говорим моделью. */
  const [sendError, setSendError] = React.useState<string | null>(null);
  /** Действия и модель окна — свежие на каждую отрисовку; заводятся ниже раннего возврата. */
  const hostActsRef = React.useRef<Partial<Record<(typeof HOST_ACTIONS)[number], (...a: unknown[]) => void>>>({});
  const hostModelRef = React.useRef<object | null>(null);
  const hostPostedRef = React.useRef('');
  React.useEffect(() => registerScreenActions(HOST_FEEDBACK, Object.fromEntries(HOST_ACTIONS.map((name) => [
    name, (...a: unknown[]) => { hostActsRef.current[name]?.(...a); },
  ]))), []);
  React.useEffect(() => {
    const m = hostModelRef.current;
    if (!m) return;
    const key = JSON.stringify(m);
    if (key === hostPostedRef.current) return;
    hostPostedRef.current = key;
    postScreenModel(HOST_FEEDBACK, m);
  });
  React.useEffect(() => {
    getDevChatVisible().then((on) => setHidden(!on)).catch(() => {});
  }, [pathname]);
  React.useEffect(() => {
    const sub = DeviceEventEmitter.addListener(DEVCHAT_VISIBLE_EVENT, (on: boolean) => setHidden(!on));
    return () => sub.remove();
  }, []);

  /**
   * 🔴 Подписка на «открой виджет» ДОЛЖНА стоять ДО возврата ниже.
   *
   * Раньше она была под ним, и это роняло ВСЁ ПРИЛОЖЕНИЕ, стоило человеку выключить
   * кнопку отзыва в настройках: пока кнопка видна, хуков больше; скрыли — на два
   * меньше, число не сходится, и React валит экран «Rendered fewer hooks than
   * expected». Не только виджет — весь экран, на любом маршруте.
   *
   * Замер 12.08.2026: чистый браузер, единственное действие — psygames_devchat_on=0.
   * Главная падает сразу. Нашлось при съёмке скриншотов для магазина, когда кнопку
   * потребовалось убрать из кадра.
   *
   * Через ref, а не прямым захватом openSheet: подписка живёт одна на всё время жизни
   * виджета, а openSheet читает текущий экран, игру и уровень. Захвати мы его напрямую
   * с пустыми зависимостями — репорт уезжал бы с данными первого рендера, то есть
   * с чужой игрой и чужим уровнем.
   */
  const openSheetRef = React.useRef<() => void>(() => {});
  React.useEffect(() => {
    const sub = DeviceEventEmitter.addListener(FEEDBACK_OPEN_EVENT, () => { openSheetRef.current(); });
    return () => sub.remove();
  }, []);

  React.useEffect(() => {
    if (pathname === '/feedback') openSheetRef.current();
  }, [pathname]);

  if (!FEEDBACK_ENABLED) return null;

  const gameId = feedbackGameId(src.screen);

  /**
   * @param from экран, с которого открыла оболочка; null — открыта здесь (кнопка, окно правил).
   * @param shotUrl снимок нативного экрана от оболочки — страница под ним устарела.
   */
  const openSheet = async (
    from: FeedbackSrc | null = null,
    shotUrl: string | null = null,
    metadata: Record<string, unknown> | null = null,
    reply: string | null = null,
  ) => {
    if (capturing) return;                 // защита от дабл-тапа во время съёмки
    setCapturing(true);
    // This WebView cannot capture the native board behind it. Do not attach a
    // blank form screenshot as evidence of the game.
    const s = from ? (shotUrl ? await shotFromHost(shotUrl) : null)
      : pathname === '/feedback' ? null : await captureScreenshot();
    setCapturing(false);
    setShot(s);
    setHostSource(from);
    setHostMetadata(metadata);
    setSendError(null);
    const gid = feedbackGameId((from ?? source).screen);
    // Читаем сохранённый уровень запущенной игры по тому же ключу, что и
    // usePersistentLevel — чтобы в репорт попало «на каком уровне застряли».
    let lvl: number | null = null;
    if (gid) {
      try {
        const raw = await AsyncStorage.getItem(`psygames_${gid}_level_${profile.id}`);
        const n = parseInt(raw ?? '', 10);
        if (Number.isFinite(n)) lvl = n;
      } catch {}
    }
    setLevel(lvl);
    setKind('confusion');
    // Текст НЕ чистим при открытии — только после успешной отправки.
    // «Начал писать — решил посмотреть экран — вернулся, а поле пустое»: репорт
    // с v1.121. Человек закрывает окно именно чтобы свериться с тем, на что
    // жалуется, и терять из-за этого написанное — ровно то поведение, из-за
    // которого перестают писать вообще.
    setAttachShot(true);
    setSent(false);
    setRequestedReply(reply);
    if (!hosted && reply !== null) setTab('dialog');
    setOpen(true);   // пауза наступает от эффекта по `open`, см. выше
  };

  /**
   * Открытие снаружи: из окна правил, которое накрывает плавающую кнопку собой.
   *
   * Через ref, а не прямым захватом openSheet: подписка живёт одна на всё время
   * жизни виджета, а openSheet читает текущий экран, игру и уровень. Захвати мы
   * его напрямую с пустыми зависимостями — репорт уезжал бы с данными первого
   * рендера, то есть с чужой игрой и чужим уровнем.
   */
  openSheetRef.current = openSheet;

  /**
   * Показать выбор вместо кнопки «Отправить»: запись есть, звука в ней нет, и
   * человек ещё не сказал, что делать. Не «заблокировать отправку» — именно
   * развилка, потому что порог отличает тишину от звука, но не голос от шума,
   * а говорить могли шёпотом.
   */
  const askSilent = !!note && micSilent && !silentAck;
  /**
   * Текст похож на обрывок диктовки — разбор и порог в `feedbackTooShort`.
   * Согласие засчитывается ТОЛЬКО тому тексту, на который его дали: исправил
   * строку — вопрос возвращается, потому что это уже другое сообщение.
   */
  const askShort = !askSilent && нужноПереспросить(text, !!note, shortAckFor);

  // Окно под оболочкой: нажатия её формы — сюда, всё решает та же логика, что у разметки ниже.
  hostActsRef.current = {
    open: (route, shotUrl, gameState, metadata, reply) => {
      // Живое состояние партии из шапки нативной игры (уровень, счётчики) — в `game_state` отчёта
      // (задача 75348e44). Без игры приходит null: прежний снимок не должен уехать в чужой отзыв.
      publishFeedbackGameState(gameState && typeof gameState === 'object' && !Array.isArray(gameState) ? { ...(gameState as Record<string, unknown>), source: 'native-shell' } : null);
      void openSheet(
        typeof route === 'string' && route ? sourceOfRoute(route) : null,
        typeof shotUrl === 'string' && shotUrl ? shotUrl : null,
        metadata && typeof metadata === 'object' && !Array.isArray(metadata)
          ? { ...(metadata as Record<string, unknown>) }
          : null,
        typeof reply === 'string' ? reply : null,
      );
    },
    close: () => setOpen(false),
    tab: (id) => { if (id === 'form' || id === 'dialog') { setRequestedReply(null); setTab(id); } },
    replyVisible: (key) => {
      if (open && (hosted || tab === 'dialog') && dialogSnapshot?.kind === 'ready'
        && typeof key === 'string' && key === focusedReply) void dialogSnapshot.seen(key);
    },
    kind: (k) => { const f = KINDS.find((x) => x.key === k); if (f) setKind(f.key); },
    text: (v, seq) => {
      if (typeof v !== 'string') return;
      setText(v);
      if (typeof seq === 'number') setTextSeq(seq);
    },
    repeat: (v, seq) => {
      if (typeof v !== 'string') return;
      setReproduction(v);
      if (typeof seq === 'number') setReproductionSeq(seq);
    },
    record: () => { void toggleRecord(); },
    drop: () => dropNote(),
    play: () => playNote(),
    attach: () => setAttachShot((v) => !v),
    // 🔴 Оболочка шлёт с «Отправить» ТЕКСТ СВОЕГО ПОЛЯ (задача 8a54415a): на iPhone до веба доходила
    // только первая правка, и в базу уходило «I» — 7 из 7 однословных отзывов, все с iOS.
    // Источник истины — поле оболочки В МОМЕНТ нажатия, а не самый длинный из прошлых текстов:
    // иначе после сокращения сообщения ушёл бы старый длинный (замечание Кодекса 04.11).
    send: (v) => { void submit(false, false, v); },
    sendSilent: (v) => { setSilentAck(true); void submit(true, false, v); },
    sendShort: (v) => { setShortAckFor((typeof v === 'string' ? v : text).trim()); void submit(false, true, v); },
    clearError: () => setSendError(null),
  };
  hostModelRef.current = hosted ? feedbackModel({
    open, capturing, dialogSnapshot, focusedReply, sent, outcome,
    who: t('profileName_' + profile.id), gameId, level, kind, text, textSeq,
    reproduction, reproductionSeq,
    canRec: canRecord(), rec, lvl, note, micDenied, micSilent, askSilent, askShort, ceilingHit, playing,
    shot: !!shot, attachShot, sending, sendError, t, colors,
  }) : null;


  /**
   * @param ackSilent человек увидел «мы вас не слышим» и выбрал отправить как есть.
   *
   * ⚠️ ЯВНЫМ АРГУМЕНТОМ, А НЕ ЧТЕНИЕМ `silentAck`. Кнопка согласия ставит флаг и
   * тут же зовёт отправку — состояние к этому моменту ещё не перерисовалось, и
   * чтение `silentAck` вернуло бы старое `false`. Отправка молча не произошла бы.
   */
  /** Правило и его замер — в `services/liveFieldText.ts`. */
  // Оболочка передала текст своего поля — он и уходит (даже пустой: человек стёр). Нет аргумента
  // (старая оболочка, обычный веб) — прежнее правило: живое поле против отставшего состояния.
  const живойТекст = (изОболочки?: unknown): string =>
    typeof изОболочки === 'string' ? изОболочки : текстОтправки(text, (inputRef.current as any)?.value);

  const submit = async (ackSilent = false, ackShort = false, изОболочки?: unknown) => {
    // Голосом БЕЗ текста — полноценный репорт: ради этого запись и делали.
    // Раньше здесь стояло `if (!text.trim())`, а кнопка при этом была активна,
    // если есть запись, — человек жал «Отправить», не происходило ничего, и он
    // решал, что отзывы не уходят (репорт Rulon, v1.170). Условие должно
    // совпадать с условием доступности кнопки, иначе кнопка врёт.
    // Живое поле спрашивается ОДИН раз и здесь: дальше по функции текст один.
    const текст = живойТекст(изОболочки);
    if ((!текст.trim() && !note) || sendingRef.current) return;
    /**
     * 🔴 НЕМУЮ ЗАПИСЬ НЕ ОТПРАВЛЯЕМ МОЛЧА.
     *
     * Мы ЗНАЕМ в момент отправки, что микрофон не отдал звук — уровень замерен и
     * лежит в `audio_peak`. Раньше это знание уходило в базу, а человеку не
     * доставалось: он жал «отправить», видел «спасибо» и уходил уверенный, что
     * рассказал. Ровно против этого и заводился обратный контур.
     *
     * Запрета тут нет и быть не может: человек мог говорить шёпотом или в шумном
     * месте, а порог различает тишину и звук, но не голос и шум. Поэтому —
     * предупреждение и ВЫБОР, а решает он.
     */
    if (note && micSilent && !silentAck && !ackSilent) return;
    // Обрывок диктовки — тем же правилом: спрашиваем, а не отправляем молча.
    // ⚠️ ПЕРЕСПРОС ТОЖЕ ПО ЖИВОМУ ТЕКСТУ. Иначе человек, у которого состояние
    // отстало, видел бы «сообщение слишком короткое» на полностью набранной
    // фразе — и это ровно тот случай, ради которого живой текст и заведён.
    if (нужноПереспросить(текст, !!note, shortAckFor) && !ackShort) return;
    sendingRef.current = true;
    setSending(true);
    setSendError(null);
    const res = await sendFeedback({
      kind,
      // Пустое сообщение читается в выгрузке как «потерялось»; ставим явную
      // пометку, чтобы было видно: смысл в записи, расшифровать её.
      message: текст.trim() || '[голосом, без текста]',
      screen: src.screen,
      gameId,
      shot: attachShot ? shot : null,
      // ⚠️ peak ОБЯЗАТЕЛЕН. Здесь собирали объект из трёх полей и роняли четвёртое,
      // поэтому `audio_peak` в контексте репорта был null у ВСЕХ 26 голосовых: замер,
      // ради которого в v1.190 заводили AnalyserNode, до базы не доезжал ни разу.
      // Уровень со стороны сервера считает ffmpeg, но это уже посмертно — а нужен
      // ответ на вопрос «телефон отдал звук или нет» в момент отправки.
      // ⚠️ filePeak И silentAck — тоже обязательны, и по той же причине. `filePeak`
      // это пик по САМОМУ файлу (единственный замер, работающий на нативном пути),
      // `silentAck` отвечает на вопрос «человека предупредили или заслон молчал» —
      // без него 34 немых `.m4a` в базе неотличимы от «предупредили, отправил как есть».
      audio: note ? { blob: note.blob, seconds: note.seconds, mime: note.mime, peak: note.peak, filePeak: note.filePeak, measured: note.measured, track: note.track, source: note.source, access: note.access, micGate: note.micGate, silentAck: micSilent && (silentAck || ackSilent) } : null,
      // profile/level — чтобы в репорте было видно, под каким профилем и на
      // каком уровне игры это словили (не гадать по скриншоту).
      context: {
        language, theme: colors.background,
        profile: profile.id, profileName: profile.display_name,
        level,
        route_params: параметрыЭкранаДляОтзыва(hostSource ? hostSource.params : pathname === '/feedback' ? source.params : параметрыЭкрана),
        ...(reproduction.trim() ? { reproduction: reproduction.trim().slice(0, 4000) } : {}),
        ...(hostMetadata ?? {}),
      },
    });
    sendingRef.current = false;
    setSending(false);
    // Очередь — тоже успех для человека: написанное сохранено и уйдёт само.
    // Ошибкой считаем только случай, когда не сохранили вообще ничего.
    if (res.ok || res.queued) {
      setOutcome(res);
      setSent(true);
      setText('');   // единственное место, где черновик стирается — после доставки
      setReproduction('');
      setNote(null); setMicSilent(false); setSilentAck(false); setCeilingHit(false);
      /**
       * 🔴 СОГЛАСИЕ УМИРАЕТ ВМЕСТЕ СО СВОИМ СООБЩЕНИЕМ. Без этой строки повтор
       * того же обрывка («I» лежит в базе пять раз) прошёл бы вторым и дальше
       * уже без вопроса: текст совпал бы с тем, на который согласие давали.
       */
      setShortAckFor(null);
      /**
       * Дольше 1.3 с: тут теперь есть что прочитать, а не один значок.
       * Закрыть можно и раньше — крестик остаётся на месте.
       *
       * ⚠️ ПЛОХУЮ НОВОСТЬ ЧИТАЮТ ДОЛЬШЕ ХОРОШЕЙ. «Спасибо» узнаётся по значку за
       * долю секунды, а «запись не загрузилась — дошёл только текст» надо прочесть
       * и понять, что делать дальше. Отдавать на это те же 3.2 секунды — почти то
       * же самое, что не сказать: человек увидит, что шторка мигнула, и не успеет.
       */
      if (hosted) {
        // Галочку снимка не снимаем: человек пишет второе сообщение о том же экране, а оно уходило
        // уже без снимка («какого хуя скриншот выключен по умолчанию», 26.12.2026).
        setDialogRefresh((v) => v + 1);
      } else {
        setTimeout(() => { setOpen(false); setShot(null); }, res.audioLost ? 9000 : 3200);
      }
    } else {
      setText((t) => t);   // оставляем текст, чтобы не потерять написанное
      if (hosted) setSendError(t('feedbackSendFailed'));
      else alert(t('feedbackSendFailed'));
    }
  };

  return (
    <>
      {!hidden && pathname !== '/feedback' && <View
        {...pan.panHandlers}
        style={[
          styles.fab,
          live
            ? { left: live.left, top: live.top }
            : [rtl ? { right: 14 } : { left: 14 }, { bottom: insets.bottom + FAB_BOTTOM }],
        ]}
      >
      <TouchableOpacity
        testID="feedback-fab"
        accessibilityRole="button"
        onPress={() => { void openSheet(); }}
        activeOpacity={0.85}
        accessibilityLabel={t('feedbackFabLabel')}
        style={[styles.fabInner, { backgroundColor: FAB_COLOR }, drag ? { opacity: 1 } : null]}
      >
        {capturing
          ? <ActivityIndicator size="small" color={textOn(FAB_COLOR)} />
          : <Ionicons name="bug-outline" size={19} color={textOn(FAB_COLOR)} />}
        <Text testID="feedback-fab-label" numberOfLines={1} adjustsFontSizeToFit
          maxFontSizeMultiplier={2} style={[styles.fabLabel, { color: textOn(FAB_COLOR) }]}>
          bugFX
        </Text>
      </TouchableOpacity>
      </View>}

      {!hosted && <Modal visible={open} animationType="slide" transparent onRequestClose={() => setOpen(false)}>
        <View {...a11yModal} style={styles.backdrop}>
          <View style={[styles.sheet, { backgroundColor: colors.surface }]}>
            <ScrollView style={styles.sheetScroll} contentContainerStyle={{ padding: 20 }} keyboardShouldPersistTaps="handled">
              <View style={styles.header}>
                <Text style={[styles.title, { color: colors.text }]}>
                  {t('feedbackTitle')}
                </Text>
                <TouchableOpacity accessibilityRole="button" accessibilityLabel={t('close')}
                  onPress={() => setOpen(false)} style={{ padding: 4 }}>
                  <Ionicons name="close-circle" size={28} color={colors.textSecondary} />
                </TouchableOpacity>
              </View>

              {/* Две вкладки: написать / диалог. Диалог — то самое «окно диалогов». */}
              <View style={styles.tabRow}>
                {([['form', 'feedbackTabWrite'], ['dialog', 'feedbackTabDialog']] as const).map(([id, key]) => (
                  <TouchableOpacity
                    key={id}
                    accessibilityRole="button"
                    accessibilityState={{ selected: tab === id }}
                    testID={`fb-tab-${id}`}
                    onPress={() => setTab(id)}
                    style={[styles.tabBtn, {
                      backgroundColor: tab === id ? colors.primary : 'transparent',
                      borderColor: tab === id ? colors.primary : colors.border,
                    }]}
                  >
                    <Text style={{ fontSize: 13, fontWeight: '700', color: tab === id ? '#fff' : colors.text }}>{t(key)}</Text>
                  </TouchableOpacity>
                ))}
              </View>

              {tab === 'dialog' && (
                <View style={styles.dialogWrap} testID="fb-dialog">
                  {dialogSnapshot === null && <Text style={{ color: colors.textSecondary, textAlign: 'center', padding: 16 }}>…</Text>}
                  {(dialogSnapshot?.kind === 'unavailable' || dialogSnapshot?.kind === 'offline') && (
                    <Text style={{ color: colors.textSecondary, textAlign: 'center', padding: 16, lineHeight: 20 }}>
                      {t(dialogSnapshot.kind === 'offline' ? 'dialogOffline' : 'dialogUnavailable')}
                    </Text>
                  )}
                  {dialog !== null && dialog.length === 0 && (
                    <Text style={{ color: colors.textSecondary, textAlign: 'center', padding: 16, lineHeight: 20 }}>{t('dialogEmpty')}</Text>
                  )}
                  {dialog !== null && dialog.map((b) => (
                    <View key={b.key} style={[styles.bubble, b.who === 'me'
                      ? { alignSelf: 'flex-end', backgroundColor: colors.primary }
                      : { alignSelf: 'flex-start', backgroundColor: colors.background, borderWidth: 1, borderColor: colors.border }]}
                    >
                      {b.fixedIn && (
                        <Text style={[styles.bubbleBadge, { color: b.who === 'me' ? 'rgba(255,255,255,0.85)' : colors.primary }]}>
                          ✅ {t('dialogFixedIn').replace('{v}', b.fixedIn)}
                        </Text>
                      )}
                      <Text style={{ fontSize: 13.5, lineHeight: 19, color: b.who === 'me' ? '#fff' : colors.text }}>
                        {b.text || `🎤 ${t('dialogVoiceNote')}`}
                      </Text>
                      <Text style={[styles.bubbleAt, { color: b.who === 'me' ? 'rgba(255,255,255,0.7)' : colors.textSecondary }]}>
                        {(b.at || '').slice(0, 16).replace('T', ' ')}
                        {b.who === 'me' && dialogStatusLabel(t, b.status) ? ` · ${dialogStatusLabel(t, b.status)}` : ''}
                      </Text>
                    </View>
                  ))}
                  <TouchableOpacity accessibilityRole="button" onPress={() => setTab('form')}
                    style={[styles.dialogWriteBtn, { borderColor: colors.primary }]}>
                    <Ionicons name="create-outline" size={16} color={colors.primary} />
                    <Text style={{ fontSize: 13.5, fontWeight: '700', color: colors.primary }}>{t('feedbackTabWrite')}</Text>
                  </TouchableOpacity>
                </View>
              )}

              {tab === 'form' && (<>

              {sent ? (
                <View style={styles.thanks}>
                  <Text style={{ fontSize: 44 }}>{outcome?.audioLost ? '⚠️' : '🙏'}</Text>
                  <Text style={[styles.title, { color: colors.text, textAlign: 'center' }]}>
                    {outcome?.queued ? t('feedbackQueued') : t('feedbackThanks')}
                  </Text>
                  {/* Судьба записи — отдельной строкой и словами. «Спасибо» само
                      по себе не отличает «голос у нас» от «голос потерялся». */}
                  {outcome?.audioSent && (
                    <Text style={[styles.outcomeLine, { color: colors.textSecondary }]}>
                      🎤 {t('feedbackAudioSent')}
                    </Text>
                  )}
                  {outcome?.audioLost && (
                    <Text style={[styles.outcomeLine, { color: '#e0574a' }]}>
                      {t('feedbackAudioLost')}
                    </Text>
                  )}
                  {outcome?.shotSent && (
                    <Text style={[styles.outcomeLine, { color: colors.textSecondary }]}>
                      📷 {t('feedbackShotSent')}
                    </Text>
                  )}
                  {outcome?.shotLost && (
                    <Text style={[styles.outcomeLine, { color: '#e0574a' }]}>
                      {t('feedbackShotLost')}
                    </Text>
                  )}
                </View>
              ) : (
                <>
                  {/* Контекст репорта: профиль · игра · уровень — тестировщику
                      видно, что уедет вместе с текстом (и это же летит в context). */}
                  <Text numberOfLines={1} style={[styles.ctx, { color: colors.textSecondary }]}>
                    {/* Имя профиля — подписью на языке человека (на EN было «NZT-48 (полный)»);
                        в отчёт по-прежнему уходит исходное `display_name` (`profileName`). */}
                    {[
                      `👤 ${t('profileName_' + profile.id)}`,
                      gameId ? `🎮 ${gameId}` : null,
                      gameId && level != null ? `${t('unitLevelShort')} ${level}` : null,
                    ].filter(Boolean).join('  ·  ')}
                  </Text>
                  <Text style={[styles.hint, { color: colors.textSecondary }]}>
                    {t('feedbackHint')}
                  </Text>

                  <View style={styles.kinds}>
                    {KINDS.map((k) => {
                      const on = kind === k.key;
                      return (
                        <TouchableOpacity
                          accessibilityRole="button"
                          key={k.key}
                          onPress={() => setKind(k.key)}
                          style={[
                            styles.kindBtn,
                            on ? { backgroundColor: '#ef4444', borderColor: '#ef4444' }
                               : { backgroundColor: colors.card, borderColor: colors.border },
                          ]}
                        >
                          <Text style={{ fontSize: 15 }}>{k.emoji}</Text>
                          {/* flexShrink+numberOfLines: при крупном шрифте подпись
                              усекается внутри трети-кнопки, а не ломает ряд */}
                          <Text numberOfLines={1} style={{ color: on ? textOn('#ef4444') : colors.text, fontWeight: '700', fontSize: 12, flexShrink: 1 }}>
                            {t(k.labelKey)}
                          </Text>
                        </TouchableOpacity>
                      );
                    })}
                  </View>

                  <TextInput
                    ref={inputRef}
                    value={text}
                    onChangeText={setText}
                    multiline
                    autoFocus
                    placeholder={t('feedbackPlaceholder')}
                    placeholderTextColor={colors.textSecondary}
                    style={[styles.input, { color: colors.text, borderColor: colors.border, backgroundColor: colors.card }]}
                  />

                  {kind === 'bug' && (
                    <TextInput
                      value={reproduction}
                      onChangeText={setReproduction}
                      multiline
                      placeholder={t('feedbackRepeatPlaceholder')}
                      placeholderTextColor={colors.textSecondary}
                      style={[styles.input, { color: colors.text, borderColor: colors.border, backgroundColor: colors.card }]}
                    />
                  )}

                  {canRecord() && (
                    <View style={{ gap: 6 }}>
                      <TouchableOpacity
                        accessibilityRole="button"
                        accessibilityLabel={rec ? t('voiceStop') : t('voiceRecord')}
                        onPress={toggleRecord}
                        style={[styles.shotRow, { borderColor: rec ? '#ef4444' : colors.border }]}
                      >
                        {/* 🔴 ЗЕЛЁНАЯ ГАЛОЧКА НА НЕМОЙ ЗАПИСИ — ЭТО ЛОЖЬ, И ИМЕННО ЕЁ
                            видели 34 отправителя `.m4a`: файл записан, галочка зелёная,
                            звука ноль. Значок обязан говорить то же, что и заслон. */}
                        <Ionicons
                          name={rec ? 'stop-circle' : note ? (micSilent ? 'alert-circle' : 'checkmark-circle') : 'mic-outline'}
                          size={20}
                          color={rec ? '#ef4444' : note ? (micSilent ? '#b45309' : '#22c55e') : colors.textSecondary}
                        />
                        <Text style={{ color: colors.text, fontSize: 13, flex: 1 }}>
                          {rec
                            ? `${t('voiceStop')} · ${Math.floor(lvl.sec / 60)}:${String(lvl.sec % 60).padStart(2, '0')}`
                            : note
                              ? `${t('voiceAttached')} · ${note.seconds} ${t('secShort')}`
                              : t('voiceRecord')}
                        </Text>
                        {note && !rec && (
                          <Ionicons
                            name="close-circle-outline" size={19} color={colors.textSecondary}
                            onPress={dropNote}
                          />
                        )}
                      </TouchableOpacity>

                      {/* 🔴 ЖИВОЙ УРОВЕНЬ — ПОКА ЧЕЛОВЕК ГОВОРИТ, А НЕ ПОСЛЕ.
                          Единственный вопрос, который у него есть в этот момент, —
                          «меня слышно?». Раньше ответа не было вообще: тишина и речь
                          выглядели одинаково (бегущие секунды), и 13 заметок из 16 с
                          одного устройства уехали немыми, а человек об этом не узнал.
                          Ширина с запасом ×140: обычная речь даёт пик 0.3–0.7, и без
                          усиления полоска еле шевелилась бы. */}
                      {rec && (!rec.native || rec.metered) && (
                        <View
                          accessibilityRole="progressbar"
                          accessibilityLabel={t('voiceLevelLabel')}
                          style={[styles.levelTrack, { backgroundColor: colors.card, borderColor: colors.border }]}
                        >
                          <View
                            style={[styles.levelFill, {
                              width: `${Math.max(2, Math.min(100, Math.round(lvl.level * 140)))}%`,
                              backgroundColor: lvl.peak >= SILENCE_PEAK ? '#22c55e' : '#b45309',
                            }]}
                          />
                        </View>
                      )}
                      {/* Подпись по ПИКУ за запись, а не по мгновенному уровню: иначе
                          она мигала бы «слышим / не слышим» в паузах между словами.
                          Про тишину говорим не сразу — первые секунды человек ещё
                          подносит телефон и молчит. */}
                      {/* Нативная запись за мостом: уровня физически нет — говорим
                          «идёт запись» вместо полоски, которая показала бы ложную тишину. */}
                      {rec?.native && !rec.metered && (
                        <Text style={{ color: colors.textSecondary, fontSize: 12, fontWeight: '700' }}>
                          {t('voiceRecordingNative')}
                        </Text>
                      )}
                      {rec && (!rec.native || rec.metered) && (lvl.peak >= SILENCE_PEAK || lvl.sec >= 3) && (
                        <Text style={{
                          color: lvl.peak >= SILENCE_PEAK ? '#22c55e' : '#b45309',
                          fontSize: 12, fontWeight: '700',
                        }}>
                          {lvl.peak >= SILENCE_PEAK ? t('voiceLevelHearing') : t('voiceLevelSilence')}
                        </Text>
                      )}
                      {/* Потолок длины: запись глохнет сама, и об этом надо сказать —
                          иначе человек продолжает говорить в мёртвый рекордер. Именно
                          так вышли заметки на 495, 540 и 648 секунд при потолке 180. */}
                      {ceilingHit && !rec && (
                        <Text style={{ color: '#b45309', fontSize: 12, fontWeight: '700' }}>
                          {t('voiceCeilingReached')}
                        </Text>
                      )}
                      {/* Прослушать ДО отправки. Пороги громкости отличают тишину от звука,
                          но не голос от шума: четыре заметки от 07.08 имели пик −1.2 дБ и не
                          содержали речи — щелчки и шорох рук. Человек говорил больше минуты
                          и получил «спасибо» за пустоту. Ухо решает это за секунду, никакой
                          порог не нужен. */}
                      {note && !rec && (
                        <TouchableOpacity
                          accessibilityRole="button"
                          accessibilityLabel={t('voicePlay')}
                          onPress={playNote}
                          style={[styles.shotRow, { borderColor: colors.border }]}
                        >
                          <Ionicons
                            name={playing ? 'pause-circle' : 'play-circle'}
                            size={20}
                            color={colors.textSecondary}
                          />
                          <Text style={{ color: colors.text, fontSize: 13, flex: 1 }}>{t('voicePlay')}</Text>
                        </TouchableOpacity>
                      )}
                      {micDenied && (
                        <Text style={{ color: colors.textSecondary, fontSize: 12 }}>{t('voiceDenied')}</Text>
                      )}
                      {micSilent && !micDenied && !askSilent && (
                        <Text style={{ color: '#b45309', fontSize: 12, fontWeight: '700' }}>
                          {staleWebViewMajor() !== null ? t('voiceStaleWebView').replace('{v}', String(staleWebViewMajor())) : t('voiceSilent')}
                        </Text>
                      )}
                      {note && !rec && !micSilent && (
                        <Text style={{ color: colors.textSecondary, fontSize: 12 }}>{t('voiceCheckHint')}</Text>
                      )}
                    </View>
                  )}

                  <TouchableOpacity
                    accessibilityRole="button"
                    accessibilityState={{ disabled: !shot, checked: attachShot }}
                    disabled={!shot}
                    onPress={() => setAttachShot((v) => !v)}
                    style={[styles.shotRow, { borderColor: colors.border }]}
                  >
                    <Ionicons
                      name={attachShot ? 'checkbox' : 'square-outline'}
                      size={20}
                      color={attachShot ? '#22c55e' : colors.textSecondary}
                    />
                    <Text style={{ color: colors.text, fontSize: 13, flex: 1 }}>
                      {shot ? t('feedbackAttachShot') : t('feedbackShotUnavailable')}
                    </Text>
                  </TouchableOpacity>

                </>
              )}
              </>)}
            </ScrollView>
            {/* 🔴 ОТПРАВКА — ПОД ПРОКРУТКОЙ, А НЕ ВНУТРИ НЕЁ (задача e780e5b0, 07.10.2026).
               Замер на emulator-5570, 2.56.12: форма в игре открывается вторым WebView, при
               открытой клавиатуре «Отправить» уходила под неё — виден был край кнопки, и
               тестировщик писал «окно падает вниз, нажать нельзя». Закреплённый низ листа
               всегда над клавиатурой: прокручивается только содержимое над ним. */}
            {tab === 'form' && !sent && (
              <View testID="feedback-send-area" style={[styles.footer, { borderTopColor: colors.border }]}>
                  {askSilent ? (
                    /* 🔴 РАЗВИЛКА ВМЕСТО «ОТПРАВИТЬ». Кнопка отправки здесь не просто
                       отключена — её нет: отключённая кнопка при живом намерении врёт
                       ровно так же, как молчаливая отправка (этим уже обжигались,
                       см. комментарий в submit). Человек видит, ПОЧЕМУ, и выбирает. */
                    <View style={[styles.silentBox, { borderColor: '#b45309', backgroundColor: colors.card }]}>
                      <Text style={[styles.silentTitle, { color: '#b45309' }]}>⚠️ {t('voiceSilentTitle')}</Text>
                      {/* Замер 28.08: все 45 немых записей — один OnePlus с WebView Chrome/90
                          при ВЫДАННОМ разрешении. Совет «проверьте разрешение» там ложный;
                          называем настоящую причину и настоящий шаг — обновить WebView. */}
                      <Text style={{ color: colors.text, fontSize: 12.5, lineHeight: 17 }}>
                        {staleWebViewMajor() !== null ? t('voiceStaleWebView').replace('{v}', String(staleWebViewMajor())) : t('voiceSilent')}
                      </Text>
                      <View style={styles.silentBtns}>
                        <TouchableOpacity
                          accessibilityRole="button"
                          onPress={dropNote}
                          style={[styles.silentBtn, { borderColor: colors.border, backgroundColor: colors.surface }]}
                        >
                          <Text numberOfLines={2} style={[styles.silentBtnText, { color: colors.text }]}>
                            {t('voiceWriteInstead')}
                          </Text>
                        </TouchableOpacity>
                        <TouchableOpacity
                          accessibilityRole="button"
                          onPress={() => { setSilentAck(true); void submit(true); }}
                          disabled={sending}
                          style={[styles.silentBtn, { borderColor: '#b45309', backgroundColor: '#b45309' }]}
                        >
                          {sending
                            ? <ActivityIndicator color="#fff" />
                            : <Text numberOfLines={2} style={[styles.silentBtnText, { color: '#fff' }]}>
                                {t('voiceSendAnyway')}
                              </Text>}
                        </TouchableOpacity>
                      </View>
                    </View>
                  ) : askShort ? (
                    /* 🔴 ВТОРАЯ РАЗВИЛКА ТОГО ЖЕ РОДА: текст похож на обрывок диктовки.
                       Кнопки «Отправить» здесь тоже нет — есть выбор, потому что порог
                       отличает обрывок от короткой мысли, но не наверняка. Разбор и
                       числа — в `feedbackTooShort`. */
                    <View style={[styles.silentBox, { borderColor: '#b45309', backgroundColor: colors.card }]}>
                      <Text style={[styles.silentTitle, { color: '#b45309' }]}>⚠️ {t('feedbackShortTitle')}</Text>
                      <Text style={{ color: colors.text, fontSize: 12.5, lineHeight: 17 }}>
                        {t('feedbackShortBody')}
                      </Text>
                      <View style={styles.silentBtns}>
                        <TouchableOpacity
                          accessibilityRole="button"
                          onPress={() => inputRef.current?.focus()}
                          style={[styles.silentBtn, { borderColor: colors.border, backgroundColor: colors.surface }]}
                        >
                          <Text numberOfLines={2} style={[styles.silentBtnText, { color: colors.text }]}>
                            {t('feedbackShortEdit')}
                          </Text>
                        </TouchableOpacity>
                        <TouchableOpacity
                          accessibilityRole="button"
                          onPress={() => { setShortAckFor(text.trim()); void submit(false, true); }}
                          disabled={sending}
                          style={[styles.silentBtn, { borderColor: '#b45309', backgroundColor: '#b45309' }]}
                        >
                          {sending
                            ? <ActivityIndicator color="#fff" />
                            : <Text numberOfLines={2} style={[styles.silentBtnText, { color: '#fff' }]}>
                                {t('voiceSendAnyway')}
                              </Text>}
                        </TouchableOpacity>
                      </View>
                    </View>
                  ) : (
                    <TouchableOpacity
                      accessibilityRole="button"
                      onPress={() => submit()}
                      disabled={(!text.trim() && !note) || sending}
                      style={[styles.send, { backgroundColor: (text.trim() || note) ? '#ef4444' : colors.border }]}
                    >
                      {sending
                        ? <ActivityIndicator color="#fff" />
                        : <Text style={styles.sendText}>{t('send')}</Text>}
                    </TouchableOpacity>
                  )}
              </View>
            )}
          </View>
        </View>
      </Modal>}
    </>
  );
}

const styles = StyleSheet.create({
  // Вкладки «написать/диалог» и лента-мессенджер (окно диалогов, NZT-48)
  tabRow: { flexDirection: 'row', gap: 8, marginBottom: 12 },
  tabBtn: { flex: 1, minHeight: 44, borderRadius: 11, borderWidth: 1, alignItems: 'center', justifyContent: 'center' },
  dialogWrap: { gap: 8, paddingBottom: 8 },
  bubble: { maxWidth: '86%', borderRadius: 14, paddingHorizontal: 12, paddingVertical: 8, gap: 3 },
  bubbleBadge: { fontSize: 11.5, fontWeight: '800' },
  bubbleAt: { fontSize: 10.5 },
  dialogWriteBtn: {
    flexDirection: 'row', gap: 6, alignSelf: 'center', alignItems: 'center', justifyContent: 'center',
    minHeight: 44, paddingHorizontal: 16, borderRadius: 11, borderWidth: 1, marginTop: 6,
  },
  // Слева (в RTL — справа, сторона задаётся в рендере) и ПОДНЯТА над нижними CTA
  // («Справка»/«Начать» на интро-экранах игр — проверено вживую: на bottom+16
  // кнопка налезала на «Справку»). «?»-оверлей висит с противоположной стороны
  // сверху — туда не лезем.
  /** Обёртка держит МЕСТО и жест переноса; вид — у `fabInner`. */
  fab: {
    position: 'absolute',
    width: 48,
    height: 48,
    zIndex: 100,
  },
  fabInner: {
    /**
     * ⚠️ 48 — общий минимум попадания пальцем. Кнопка висит на КАЖДОМ экране
     * приложения, и промах по ней означает не «не нажалось», а тап по тому, что
     * под ней: по игровому полю или по кнопке рядом. Замер 19.08.2026: было 42.
     */
    width: 48,
    height: 48,
    borderRadius: 21,
    opacity: 0.92,
    justifyContent: 'center',
    alignItems: 'center',
    shadowColor: '#000',
    shadowOpacity: 0.3,
    shadowRadius: 6,
    shadowOffset: { width: 0, height: 3 },
    elevation: 6,
  },
  // Подпись есть на каждом web-экране и не исчезает во время снимка.
  // 19 px жука + до 26 px текста помещаются в прежние 48 px, место/drag не меняются.
  fabLabel: { fontSize: 11, lineHeight: 13, fontWeight: '700', textAlign: 'center', maxWidth: 44 },
  backdrop: { flex: 1, backgroundColor: 'rgba(0,0,0,0.6)', justifyContent: 'flex-end' },
  sheet: { borderTopLeftRadius: 22, borderTopRightRadius: 22, maxHeight: '88%' },
  sheetScroll: { flexGrow: 0, flexShrink: 1 },
  footer: { paddingHorizontal: 20, paddingTop: 10, paddingBottom: 16, borderTopWidth: StyleSheet.hairlineWidth },
  header: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', marginBottom: 6 },
  title: { fontSize: 19, fontWeight: '800' },
  ctx: { fontSize: 12, fontWeight: '700', marginBottom: 4 },   // строка контекста: профиль · игра · уровень
  hint: { fontSize: 12, marginBottom: 12, lineHeight: 17 },
  kinds: { flexDirection: 'row', gap: 8, marginBottom: 12 },
  kindBtn: { minHeight: 48,
    flex: 1, minWidth: 0, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 5,
    paddingVertical: 10, borderRadius: 16, borderWidth: 1.5,
  },
  input: {
    borderWidth: 1, borderRadius: 12, padding: 12, fontSize: 15,
    minHeight: 110, textAlignVertical: 'top', marginBottom: 12,
  },
  shotRow: {
    flexDirection: 'row', alignItems: 'center', gap: 10,
    borderWidth: 1, borderRadius: 10, padding: 12, marginBottom: 14,
  },
  // Полоска живого уровня микрофона. Тонкая и во всю ширину — она отвечает на
  // «меня слышно?», а не претендует на место в вёрстке.
  levelTrack: {
    height: 10, borderRadius: 5, borderWidth: 1, overflow: 'hidden',
    marginBottom: 2, justifyContent: 'center',
  },
  levelFill: { height: '100%', borderRadius: 5 },
  silentBox: { borderWidth: 1.5, borderRadius: 12, padding: 12, gap: 8 },
  silentTitle: { fontSize: 14, fontWeight: '800' },
  silentBtns: { flexDirection: 'row', gap: 8, marginTop: 2 },
  // minHeight 48 — тот же минимум попадания пальцем, что и у плавающей кнопки.
  silentBtn: {
    flex: 1, minWidth: 0, minHeight: 48, borderWidth: 1.5, borderRadius: 12,
    alignItems: 'center', justifyContent: 'center', paddingHorizontal: 8, paddingVertical: 10,
  },
  silentBtnText: { fontWeight: '800', fontSize: 12.5, textAlign: 'center' },
  send: { paddingVertical: 15, borderRadius: 12, alignItems: 'center' },
  sendText: { color: '#fff', fontWeight: '800', fontSize: 16 },
  thanks: { alignItems: 'center', gap: 10, paddingVertical: 30 },
  outcomeLine: { fontSize: 13.5, fontWeight: '700', textAlign: 'center', paddingHorizontal: 16 },
});

/**
 * Модель окна отзыва для оболочки — ровно то, что рисует разметка `FeedbackWidget`: вкладки, лента
 * диалога, «спасибо» с судьбой записи, строка контекста, виды, поле, блок голоса (кнопка, полоска
 * уровня, подписи), снимок, низ листа (отправка или развилка). Строки — на языке человека; цвета —
 * свои (красный вида, жёлтый предупреждения) и `primary` темы; остальные цвета темы оболочка берёт у себя.
 */
function feedbackModel(a: {
  open: boolean; capturing: boolean; dialogSnapshot: DialogSnapshot | null; focusedReply: string | null; sent: boolean;
  outcome: SendResult | null; who: string; gameId?: string; level: number | null; kind: FeedbackKind; text: string;
  textSeq: number; reproduction: string; reproductionSeq: number;
  canRec: boolean; rec: Recorder | null; lvl: { sec: number; level: number; peak: number };
  note: VoiceNote | null; micDenied: boolean; micSilent: boolean; askSilent: boolean; askShort: boolean;
  ceilingHit: boolean; playing: boolean; shot: boolean; attachShot: boolean; sending: boolean;
  sendError: string | null; t: (k: string) => string; colors: { primary: string };
}) {
  const { t, rec, note, lvl } = a;
  const dialog = a.dialogSnapshot?.kind === 'ready' ? a.dialogSnapshot.bubbles : null;
  const stale = staleWebViewMajor();
  const silentText = stale !== null ? t('voiceStaleWebView').replace('{v}', String(stale)) : t('voiceSilent');
  const metered = !!rec && (!rec.native || !!rec.metered);
  const hearing = lvl.peak >= SILENCE_PEAK;
  return {
    v: 1,
    open: a.open,
    capturing: a.capturing,
    primary: a.colors.primary,
    messenger: true,
    title: 'BugFix',
    close: t('close'),
    details: t('bugFixReportDetails'),
    shotAttachedLabel: t('bugFixShotAttached'),
    newsLabel: t('whatsNewTitle'),
    dialog: {
      loading: a.dialogSnapshot === null,
      empty: a.dialogSnapshot?.kind === 'offline' ? t('dialogOffline')
        : a.dialogSnapshot?.kind === 'unavailable' ? t('bugFixRepliesUnavailable')
        : dialog?.length === 0 ? t('dialogEmpty') : null,
      focus: dialog?.some((b) => b.key === a.focusedReply) ? a.focusedReply : null,
      bubbles: (dialog ?? []).map((b) => ({
        key: b.key,
        me: b.who === 'me',
        sender: b.who === 'me' ? t('pairsDuelYou') : t('bugFixTeam'),
        timestamp: b.at,
        unread: a.dialogSnapshot?.kind === 'ready' && a.dialogSnapshot.unread.some((reply) => reply.bubble === b.key),
        fixed: b.fixedIn ? `✅ ${t('dialogFixedIn').replace('{v}', b.fixedIn)}` : null,
        text: b.text || `🎤 ${t('dialogVoiceNote')}`,
        at: (b.at || '').slice(0, 16).replace('T', ' '),
        state: b.who === 'me' ? dialogStatusLabel(t, b.status) : null,
      })),
      unreadLabel: t('bugFixUnreadReply'),
    },
    thanks: a.sent ? {
      icon: a.outcome?.audioLost ? '⚠️' : '🙏',
      title: a.outcome?.queued ? t('feedbackQueued') : t('feedbackThanks'),
      audioSent: a.outcome?.audioSent ? `🎤 ${t('feedbackAudioSent')}` : null,
      audioLost: a.outcome?.audioLost ? t('feedbackAudioLost') : null,
      shotSent: a.outcome?.shotSent ? `📷 ${t('feedbackShotSent')}` : null,
      shotLost: a.outcome?.shotLost ? t('feedbackShotLost') : null,
    } : null,
    form: {
      ctx: [
        `👤 ${a.who}`,
        a.gameId ? `🎮 ${a.gameId}` : null,
        a.gameId && a.level != null ? `${t('unitLevelShort')} ${a.level}` : null,
      ].filter(Boolean).join('  ·  '),
      hint: t('feedbackHint'),
      kinds: KINDS.map((k) => ({ key: k.key, emoji: k.emoji,
        label: t(k.key === 'confusion' ? 'bugFixQuestion' : k.key === 'bug' ? 'bugFixBug' : k.labelKey),
        on: a.kind === k.key })),
      kindOn: { bg: '#ef4444', fg: textOn('#ef4444') },
      text: a.text,
      textSeq: a.textSeq,
      placeholder: t('bugFixMessagePlaceholder'),
      repeat: a.kind === 'bug' ? {
        label: t('feedbackRepeatLabel'),
        placeholder: t('feedbackRepeatPlaceholder'),
        text: a.reproduction,
        textSeq: a.reproductionSeq,
        optional: true,
      } : null,
      voice: !a.canRec ? null : {
        button: {
          label: rec
            ? `${t('voiceStop')} · ${Math.floor(lvl.sec / 60)}:${String(lvl.sec % 60).padStart(2, '0')}`
            : note ? `${t('voiceAttached')} · ${note.seconds} ${t('secShort')}` : t('voiceRecord'),
          a11y: rec ? t('voiceStop') : t('voiceRecord'),
          icon: rec ? 'stop-circle' : note ? (a.micSilent ? 'alert-circle' : 'checkmark-circle') : 'mic-outline',
          iconColor: rec ? '#ef4444' : note ? (a.micSilent ? '#b45309' : '#22c55e') : null,
          border: rec ? '#ef4444' : null,
          drop: !!note && !rec,
        },
        level: metered ? {
          frac: Math.max(2, Math.min(100, Math.round(lvl.level * 140))) / 100,
          color: hearing ? '#22c55e' : '#b45309',
          a11y: t('voiceLevelLabel'),
        } : null,
        nativeRec: rec?.native && !rec.metered ? t('voiceRecordingNative') : null,
        levelText: metered && (hearing || lvl.sec >= 3)
          ? { text: hearing ? t('voiceLevelHearing') : t('voiceLevelSilence'), color: hearing ? '#22c55e' : '#b45309' }
          : null,
        ceiling: a.ceilingHit && !rec ? t('voiceCeilingReached') : null,
        play: note && !rec ? { label: t('voicePlay'), playing: a.playing } : null,
        denied: a.micDenied ? t('voiceDenied') : null,
        silent: a.micSilent && !a.micDenied && !a.askSilent ? silentText : null,
        check: note && !rec && !a.micSilent ? t('voiceCheckHint') : null,
      },
      shot: {
        label: t('feedbackAttachShot'),
        on: a.attachShot,
        available: a.shot,
        unavailable: a.shot ? null : t('feedbackShotUnavailable'),
      },
    },
    footer: a.askSilent ? {
      mode: 'choice',
      title: `⚠️ ${t('voiceSilentTitle')}`,
      body: silentText,
      keep: { label: t('voiceWriteInstead'), action: 'drop' },
      go: { label: t('voiceSendAnyway'), action: 'sendSilent' },
      sending: a.sending,
    } : a.askShort ? {
      mode: 'choice',
      title: `⚠️ ${t('feedbackShortTitle')}`,
      body: t('feedbackShortBody'),
      keep: { label: t('feedbackShortEdit'), action: 'focus' },
      go: { label: t('voiceSendAnyway'), action: 'sendShort' },
      sending: a.sending,
    } : {
      mode: 'send',
      label: t('send'),
      enabled: !!a.text.trim() || !!note,
      sending: a.sending,
    },
    error: a.sendError,
  };
}
